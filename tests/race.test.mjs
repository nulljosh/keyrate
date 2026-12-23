import { test } from 'node:test'
import assert from 'node:assert/strict'
import worker, { Lobby, Race, SEATS, COUNTDOWN } from '../worker/index.js'

const socket = () => {
  const on = {}
  return {
    got: [],
    addEventListener(type, f) { on[type] = f },
    send(m) { this.got.push(JSON.parse(m)) },
    close() {},
    say(data) { on.message({ data: JSON.stringify(data) }) },
    drop() { on.close() },
    get last() { return this.got.at(-1) },
  }
}
// a room with a clock the test moves; leaving everyone clears the room's time limit
const room = t => {
  const race = new Race(), clock = { ms: 1000 }
  race.now = () => clock.ms
  t.after(() => clearTimeout(race.timer))
  return { race, clock }
}

test('the countdown starts with a second player and stops if one leaves', t => {
  const { race } = room(t), a = socket(), b = socket()
  race.join(a); assert.equal(a.last.startsIn, null)
  race.join(b); assert.equal(a.last.startsIn, COUNTDOWN)
  assert.equal(a.last.text, b.last.text)
  b.drop()
  assert.equal(a.last.startsIn, null)
  assert.equal(a.last.players.length, 1)
})

test('places go by who finishes first, on the server clock', t => {
  const { race, clock } = room(t), a = socket(), b = socket(), n = race.text.length
  race.join(a); race.join(b)
  a.say({ chars: 1 }); assert.equal(a.last.players[0].chars, 0) // not started
  clock.ms += COUNTDOWN + 60000
  b.say({ chars: n })
  clock.ms += 1000
  a.say({ chars: n })
  const [pa, pb] = a.last.players
  assert.equal(pb.place, 1); assert.equal(pa.place, 2)
  assert.equal(pb.wpm, Math.round(n / 5))
})

test('a count nobody could type is ignored', t => {
  const { race, clock } = room(t), a = socket()
  race.join(a); race.join(socket())
  clock.ms += COUNTDOWN
  for (const chars of [race.text.length, -1, 1.5, '3', race.text.length + 1]) a.say({ chars })
  assert.equal(a.last.players[0].chars, 0)
})

test('a full or started race is closed', async t => {
  const full = room(t)
  for (let i = 0; i < SEATS; i++) full.race.join(socket())
  assert.equal((await full.race.fetch()).status, 409)
  const { race, clock } = room(t)
  race.join(socket()); race.join(socket())
  assert.equal(race.open, true)
  clock.ms += COUNTDOWN
  assert.equal((await race.fetch()).status, 409)
})

test('the lobby keeps one room open until it turns someone away', async () => {
  const saved = new Map()
  const lobby = new Lobby({ storage: { get: async k => saved.get(k), put: async (k, v) => saved.set(k, v) } })
  const next = async (full = '') => (await lobby.fetch({ url: `https://lobby/?full=${full}` })).text()
  const first = await next()
  assert.equal(await next(), first)
  const second = await next(first)
  assert.notEqual(second, first)
  assert.equal(await next(first), second) // a late refusal from the old room does not replace the new one
})

test('everything but the race socket is the static site', async () => {
  const env = { ASSETS: { fetch: async () => new Response('page') } }
  assert.equal(await (await worker.fetch(new Request('https://x/app/'), env)).text(), 'page')
  assert.equal((await worker.fetch(new Request('https://x/race/ws'), env)).status, 426)
})
