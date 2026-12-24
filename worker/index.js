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

// Leaderboards. GET /board?span=day|week&mode=time:60 reads one; POST /board { mode, wpm, acc } with a signed-in
// token puts your run on today's and this week's. Off until BOARDS = "on": the privacy policy has to cover it
// first (docs/LEADERBOARDS-PRIVACY-DRAFT.md). The score is the client's word, so only the impossible is refused.
export const MODES = ['time:15', 'time:30', 'time:60', 'words:25', 'words:50', 'quote:1']
export const MAX_WPM = PER_SEC * 12
export const TOP = 20
const DAY = 86400000

// The board a moment falls on. Days and weeks are UTC; a week starts on Monday.
export function period(span, now) {
  const d = new Date(now)
  let start = Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate())
  if (span === 'week') start -= (d.getUTCDay() + 6) % 7 * DAY
  return { name: `${span}:${new Date(start).toISOString().slice(0, 10)}`, ends: start + (span === 'week' ? 7 : 1) * DAY }
}

// One of these per mode and period: each account's best run, all deleted when the period ends.
export class Board {
  constructor(state) { this.state = state }

  async fetch(request) {
    const store = this.state.storage
    if (request.method === 'POST') {
      const { id, wpm, acc, ends } = await request.json()
      const old = await store.get(`u:${id}`)
      if (!old || wpm > old.wpm) {
        await store.put(`u:${id}`, { wpm, acc })
        await store.setAlarm(ends)
      }
      return new Response(null, { status: 204 })
    }
    const me = `u:${new URL(request.url).searchParams.get('id')}`
    const all = [...await store.list({ prefix: 'u:' })].sort(([, a], [, b]) => b.wpm - a.wpm || b.acc - a.acc)
    const rank = all.findIndex(([k]) => k === me) + 1
    // account ids stay in here: a reader only learns which row is theirs
    return Response.json({ top: all.slice(0, TOP).map(([k, s]) => ({ ...s, you: k === me })), rank: rank || null })
  }

  async alarm() { await this.state.storage.deleteAll() }
}

// Who the token belongs to, asked of the accounts server; null if nobody.
async function account(request) {
  const auth = request.headers.get('Authorization')
  if (!auth) return null
  const res = await fetch('https://api.jaybulb.com/auth/user', { headers: { Authorization: auth } })
  return res.ok ? (await res.json()).id ?? null : null
}

async function boards(request, env, url) {
  const post = request.method === 'POST'
  if (!post && request.method !== 'GET') return new Response('GET or POST', { status: 405 })
  let run = {}
  if (post) try { run = await request.json() ?? {} } catch {}
  const mode = post ? run.mode : url.searchParams.get('mode')
  if (!MODES.includes(mode)) return new Response('unknown mode', { status: 400 })
  const board = p => env.BOARD.get(env.BOARD.idFromName(`${p.name}:${mode}`))
  if (!post) {
    const span = url.searchParams.get('span') === 'week' ? 'week' : 'day'
    const p = period(span, Date.now())
    const res = await board(p).fetch(`https://board/?id=${encodeURIComponent(await account(request) ?? '')}`)
    return Response.json({ ...await res.json(), ends: p.ends })
  }
  const { wpm, acc } = run
  if (!Number.isInteger(wpm) || wpm < 1 || wpm > MAX_WPM || !Number.isInteger(acc) || acc < 0 || acc > 100)
    return new Response('not a score', { status: 400 })
  const id = await account(request)
  if (!id) return new Response('log in first', { status: 401 })
  for (const span of ['day', 'week']) {
    const p = period(span, Date.now())
    await board(p).fetch('https://board/', { method: 'POST', body: JSON.stringify({ id, wpm, acc, ends: p.ends }) })
  }
  return new Response(null, { status: 204 })
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url)
    if (url.pathname === '/board' && env.BOARDS === 'on') return boards(request, env, url)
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
