import { test } from 'node:test'
import assert from 'node:assert/strict'
import { mergeBests, syncBests, isOn, turnOn, turnOff } from '../web/sync.js'

const store = (o = {}) => ({
  o, get length() { return Object.keys(o).length }, key: i => Object.keys(o)[i],
  getItem: k => o[k] ?? null, setItem: (k, v) => { o[k] = String(v) }, removeItem: k => { delete o[k] },
})
// an account server that keeps whatever data it is sent
const account = user => {
  const sb = { user, writes: 0 }
  sb.auth = {
    getUser: async () => ({ data: { user: sb.user }, error: null }),
    updateUser: async ({ data }) => { sb.writes++; sb.user = { ...sb.user, user_metadata: data }; return { data: { user: sb.user }, error: null } },
  }
  return sb
}

test('mergeBests: the higher best wins and junk is dropped', () => {
  assert.deepEqual(mergeBests({ 'time:60': 82, 'quote:1': 70 }, { 'time:60': 90, 'words:25:5000:es': 60, 'time:15': 'fast', 'time:30': -1, nonsense: 9 }),
    { 'time:60': 90, 'quote:1': 70, 'words:25:5000:es': 60 })
  assert.deepEqual(mergeBests({}, undefined), {})
})

test('syncBests: both sides end the same, and other data in the account is kept', async () => {
  const s = store({ 'best:time:60': '82', bests: JSON.stringify({ v: 2, bests: { 'quote:1': 70 } }) })
  const sb = account({ id: 'a', user_metadata: { name: 'Sam', keyrate: { v: 2, bests: { 'time:60': 90 } } } })
  const both = { v: 2, bests: { 'time:60': 90, 'quote:1': 70 } }
  assert.equal((await syncBests(sb, s)).error, null)
  assert.deepEqual(JSON.parse(s.getItem('bests')), both)
  assert.deepEqual(sb.user.user_metadata, { name: 'Sam', keyrate: both })
  assert.equal((await syncBests(sb, s)).error, null)
  assert.equal(sb.writes, 1) // nothing new, nothing sent
})

test('syncBests: an account whose data cannot be seen is never written to', async () => {
  const sb = account({ id: 'a' })
  assert.ok((await syncBests(sb, store({ 'best:time:60': '82' }))).error)
  assert.equal(sb.writes, 0)
})

test('syncing is off until turned on, and only for that account', () => {
  const s = store()
  assert.equal(isOn(s, { id: 'a' }), false)
  assert.equal(isOn(s, undefined), false)
  turnOn(s, { id: 'a' })
  assert.equal(isOn(s, { id: 'a' }), true)
  assert.equal(isOn(s, { id: 'b' }), false)
  turnOff(s)
  assert.equal(isOn(s, { id: 'a' }), false)
})
