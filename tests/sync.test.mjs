import { test } from 'node:test'
import assert from 'node:assert/strict'
import { localBests, mergeBests, isSyncing, turnOn, turnOff, syncBests } from '../web/sync.js'

const browser = (o = {}) => {
  const m = new Map(Object.entries(o).map(([k, v]) => [k, String(v)]))
  return { get length() { return m.size }, key: i => [...m.keys()][i] ?? null, getItem: k => m.get(k) ?? null, setItem: (k, v) => m.set(k, String(v)), removeItem: k => m.delete(k) }
}
// an account server that replaces the saved details with what it is sent, the harsher of the two ways it could work
const server = (user_metadata = {}, id = 'u1') => {
  const s = { user: { id, user_metadata }, writes: 0, down: false }
  const error = () => Object.assign(new Error('down'), { status: 0 })
  s.getUser = async () => s.down ? { data: { user: null }, error: error() } : { data: { user: s.user }, error: null }
  s.updateUser = async ({ data }) => {
    if (s.down) return { data: null, error: error() }
    s.writes++; s.user = { ...s.user, user_metadata: JSON.parse(JSON.stringify(data)) }
    return { data: { user: s.user }, error: null }
  }
  return s
}

test('only bests are picked up, and the higher one wins', () => {
  assert.deepEqual(localBests(browser({ 'best:time:60': 80, 'best:words:25:200:es': 50, 'best:quote:1': 'x', runs: '[80]', prefs: '{}' })), { 'best:time:60': 80, 'best:words:25:200:es': 50 })
  assert.deepEqual(mergeBests({ 'best:time:60': 80, 'best:time:15': 90 }, { 'best:time:60': 85, 'best:time:15': 70, prefs: 1 }), { 'best:time:60': 85, 'best:time:15': 90 })
})

test('nothing is sent until sync is turned on', async () => {
  const s = server(), b = browser({ 'best:time:60': 80 })
  await syncBests(s, b)
  assert.equal(s.writes, 0)
})

test('two browsers end up with the same bests, and other apps keep their details', async () => {
  const s = server({ name: 'A', other: { x: 1 } }), a = browser({ 'best:time:60': 80 }), b = browser({ 'best:time:60': 70, 'best:quote:1': 60 })
  assert.equal((await turnOn(s, a)).error, null)
  assert.equal((await turnOn(s, b)).error, null)
  await syncBests(s, a)
  assert.deepEqual(localBests(a), { 'best:time:60': 80, 'best:quote:1': 60 })
  assert.deepEqual(localBests(b), localBests(a))
  assert.deepEqual(s.user.user_metadata, { name: 'A', other: { x: 1 }, keyrate: { v: 2, on: true, bests: localBests(a) } })
  const before = s.writes; await syncBests(s, a)
  assert.equal(s.writes, before, 'nothing new, nothing sent')
})

test('turning it off clears the account, keeps the device, and stops the other browser', async () => {
  const s = server(), a = browser({ 'best:time:60': 80 }), b = browser({ 'best:time:60': 70 })
  await turnOn(s, a); await turnOn(s, b); await turnOff(s, a)
  assert.deepEqual(s.user.user_metadata.keyrate, { v: 2, on: false })
  await syncBests(s, b)
  assert.equal(s.user.user_metadata.keyrate.bests, undefined)
  assert.equal(isSyncing(b, s.user), false)
  assert.equal(a.getItem('best:time:60'), '80')
})

test('a second person on the same browser does not inherit sync', async () => {
  const a = browser({ 'best:time:60': 80 })
  await turnOn(server(), a)
  const other = server({}, 'u2')
  await syncBests(other, a)
  assert.equal(other.writes, 0)
})

test('a server that is down, unreadable or newer is left alone', async () => {
  for (const s of [Object.assign(server(), { down: true }), server(null), server({ keyrate: { v: 3 } })]) {
    const a = browser({ 'best:time:60': 80 })
    assert.ok((await turnOn(s, a)).error)
    assert.equal(s.writes, 0)
    assert.equal(isSyncing(a, s.user), false)
    assert.equal(a.getItem('best:time:60'), '80')
  }
})
