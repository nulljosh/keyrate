// Live races. GET /race/ws (a WebSocket) puts you in the open room; everything else is the static site.
// Only a count of correct characters comes in: nothing typed, no name, and nothing about a race is stored.
//
// Server sends: { type: 'race', you, text, startsIn, players: [{ id, chars, place, wpm }] }
//   startsIn is null while waiting for a second player, then the milliseconds left, 0 once it is on.
// Client sends: { chars }, how far into the text it has typed correctly.
import { QUOTES } from '../web/words.js'

export const SEATS = 5
export const COUNTDOWN = 5000
export const LIMIT = 180000 // a race left open this long after the start is closed
// Faster than anyone types (25 characters a second is 300 wpm), so a count past it is not typing.
const PER_SEC = 25, SLACK = 10

// Matchmaking: one of these for everyone. It only remembers which room is filling.
export class Lobby {
  constructor(state) { this.state = state }

  // `full` is a room that just turned someone away. Only that one is replaced, so two people who were both
  // turned away land in the same new room.
  async fetch(request) {
    const full = new URL(request.url).searchParams.get('full')
    let room = await this.state.storage.get('room')
    if (!room || room === full) await this.state.storage.put('room', room = crypto.randomUUID())
    return new Response(room)
  }
}

// One room, one race. The clock is the server's: it starts, places and scores everyone.
export class Race {
  constructor() {
    this.players = new Map() // socket -> player
    this.text = QUOTES[Math.floor(Math.random() * QUOTES.length)]
    this.startsAt = 0
    this.joined = 0
    this.finished = 0
    this.now = () => Date.now()
  }

  get started() { return this.startsAt > 0 && this.now() >= this.startsAt }
  get open() { return !this.started && this.players.size < SEATS }

  async fetch() {
    if (!this.open) return new Response('race closed', { status: 409 })
    const [client, server] = Object.values(new WebSocketPair())
    server.accept()
    this.join(server)
    return new Response(null, { status: 101, webSocket: client })
  }

  join(ws) {
    this.players.set(ws, { id: ++this.joined, chars: 0, place: 0, wpm: 0 })
    if (this.players.size === 2 && !this.startsAt) {
      this.startsAt = this.now() + COUNTDOWN
      this.timer = setTimeout(() => { for (const s of this.players.keys()) s.close(1000, 'time') }, COUNTDOWN + LIMIT)
    }
    ws.addEventListener('message', e => this.progress(ws, e.data))
    ws.addEventListener('close', () => this.leave(ws))
    ws.addEventListener('error', () => this.leave(ws))
    this.send()
  }

  progress(ws, data) {
    const p = this.players.get(ws)
    if (!p || p.place || !this.started) return
    let chars
    try { ({ chars } = JSON.parse(data)) } catch { return }
    const ms = this.now() - this.startsAt
    if (!Number.isInteger(chars) || chars <= p.chars || chars > this.text.length || chars > ms / 1000 * PER_SEC + SLACK) return
    p.chars = chars
    p.wpm = Math.round(chars / 5 / (Math.max(ms, 1000) / 60000))
    if (chars === this.text.length) p.place = ++this.finished
    this.send()
  }

  leave(ws) {
    if (!this.players.delete(ws)) return
    try { ws.close(1000) } catch {} // already closed
    // one left before the start: wait for another player again
    if (!this.started && this.players.size < 2) { this.startsAt = 0; clearTimeout(this.timer) }
    if (!this.players.size) clearTimeout(this.timer)
    this.send()
  }

  send() {
    const startsIn = this.startsAt ? Math.max(0, this.startsAt - this.now()) : null
    const players = [...this.players.values()]
    for (const [ws, p] of this.players) {
      try { ws.send(JSON.stringify({ type: 'race', you: p.id, text: this.text, startsIn, players })) } catch {} // its close event follows
    }
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url)
    if (url.pathname !== '/race/ws') return env.ASSETS.fetch(request)
    if (request.headers.get('Upgrade') !== 'websocket') return new Response('expected a websocket', { status: 426 })
    const lobby = env.LOBBY.get(env.LOBBY.idFromName('lobby'))
    let full = ''
    for (let tries = 0; tries < 3; tries++) {
      full = await (await lobby.fetch(`https://lobby/?full=${full}`)).text()
      const res = await env.RACE.get(env.RACE.idFromName(full)).fetch(request)
      if (res.status !== 409) return res
    }
    return new Response('no open race, try again', { status: 503 })
  },
}
