import { Session } from '../web/session.js'

// Live races: who is matched with whom, and who won. No sockets or Workers here, so node can test it.
//
// A racer sends {"text": "..."}: everything typed so far, the same thing Session.setText() takes.
// The server sends, by "type":
//   room      you, words, racers   you were matched; sent again when someone joins or leaves
//   countdown ms                   two or more are in: the race starts in ms
//   waiting                        the countdown stopped because you are alone again
//   go
//   progress  id, correct, done    correct = words typed right so far
//   end       results              best first: id, wpm, accuracy, correct, finished, pasted
export const RACE_WORDS = 25, MAX_RACERS = 5, COUNTDOWN_MS = 5000, LIMIT_MS = 120000

const correct = s => s.typed.filter((w, i) => w === s.target[i]).length

export class Lobby {
  constructor({ words, now = Date.now, later = (f, ms) => setTimeout(f, ms), cancel = t => clearTimeout(t) }) {
    Object.assign(this, { words, now, later, cancel })
    this.rooms = new Set() // not started yet, oldest first
  }

  session() { return new Session({ kind: 'words', n: RACE_WORDS, words: this.words, quotes: [] }) }

  join(send, close = () => {}) {
    const room = [...this.rooms].find(r => r.racers.size < MAX_RACERS) ??
      { words: this.session().target, racers: new Map(), last: 0, timer: null, started: false, over: false }
    this.rooms.add(room)
    const id = ++room.last, session = this.session()
    session.target = [...room.words]
    room.racers.set(id, { session, send, close })
    this.roster(room)
    if (room.timer) send({ type: 'countdown', ms: room.startsAt - this.now() })
    else if (room.racers.size > 1) {
      room.startsAt = this.now() + COUNTDOWN_MS
      room.timer = this.later(() => this.go(room), COUNTDOWN_MS)
      this.tell(room, { type: 'countdown', ms: COUNTDOWN_MS })
    }
    return { message: data => this.type(room, id, data), leave: () => this.leave(room, id) }
  }

  tell(room, message) { for (const r of room.racers.values()) r.send(message) }

  roster(room) {
    for (const [you, r] of room.racers) r.send({ type: 'room', you, words: room.words, racers: [...room.racers.keys()] })
  }

  go(room) {
    room.started = true
    this.rooms.delete(room)
    // everyone's clock starts now, not at their first key
    for (const r of room.racers.values()) r.session.startMs = this.now()
    room.timer = this.later(() => this.end(room), LIMIT_MS)
    this.tell(room, { type: 'go' })
  }

  type(room, id, data) {
    const r = room.racers.get(id)
    if (!r || !room.started || room.over || r.session.done) return
    let text
    try { text = JSON.parse(data).text } catch { return }
    if (typeof text !== 'string' || !r.session.setText(text, this.now())) return
    this.tell(room, { type: 'progress', id, correct: correct(r.session), done: r.session.done })
    this.endIfAllDone(room)
  }

  leave(room, id) {
    if (!room.racers.delete(id) || room.over) return
    if (!room.racers.size) {
      this.cancel(room.timer)
      this.rooms.delete(room)
      return
    }
    this.roster(room)
    if (room.started) return this.endIfAllDone(room)
    if (room.racers.size < 2) {
      this.cancel(room.timer)
      room.timer = null
      this.tell(room, { type: 'waiting' })
    }
  }

  endIfAllDone(room) {
    if ([...room.racers.values()].every(r => r.session.done)) this.end(room)
  }

  // Finishing first is not enough: wrong words add no speed, so the order is finishers by wpm, then the rest by
  // words right. A run with a paste in it goes last.
  end(room) {
    room.over = true
    this.cancel(room.timer)
    const results = [...room.racers].map(([id, { session }]) => {
      const finished = session.done
      if (!finished) session.finish(this.now())
      const { wpm, accuracy } = session.result
      return { id, wpm, accuracy, correct: correct(session), finished, pasted: session.pasted }
    }).sort((a, b) => a.pasted - b.pasted || b.finished - a.finished || (a.finished ? 0 : b.correct - a.correct) || b.wpm - a.wpm)
    this.tell(room, { type: 'end', results })
    for (const r of room.racers.values()) r.close()
  }
}
