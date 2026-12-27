import test from 'node:test'
import assert from 'node:assert/strict'
import { createClient } from '../web/spark.js'

// a browser just back from Google or GitHub, with the session (or an error) in the URL fragment
async function comeBack(t, saved, fragment = 'access_token=a&refresh_token=r') {
  const m = new Map(Object.entries(saved))
  const storage = { getItem: k => m.get(k) ?? null, setItem: (k, v) => m.set(k, v), removeItem: k => m.delete(k) }
  let url = 'https://keyrate.jaybulb.com/account/#' + fragment
  const events = []
  const before = { location: globalThis.location, history: globalThis.history, fetch: globalThis.fetch }
  t.after(() => Object.assign(globalThis, before))
  globalThis.location = { href: url }
  globalThis.history = { replaceState: (_, __, u) => { url = String(u) } }
  globalThis.fetch = async () => Response.json({ email: 'sam@example.com' })
  createClient('https://api.example.com', null, { storage }).auth.onAuthStateChange(e => events.push(e))
  await new Promise(done => setTimeout(done, 20))
  return { url, events, session: JSON.parse(storage.getItem('sb-spark-auth-token')) }
}

test('a sign-in this browser asked for is saved, and the tokens leave the address', async t => {
  const { url, session } = await comeBack(t, { 'sb-spark-oauth': 'google' })
  assert.equal(url, 'https://keyrate.jaybulb.com/account/')
  assert.deepEqual(session, { access_token: 'a', refresh_token: 'r', user: { email: 'sam@example.com' } })
})

test('tokens in a link nobody asked for are dropped', async t => {
  const { url, session } = await comeBack(t, {})
  assert.equal(url, 'https://keyrate.jaybulb.com/account/')
  assert.equal(session, null)
})

test('a sign-in that failed or was cancelled is reported, not silent', async t => {
  const { url, events, session } = await comeBack(t, { 'sb-spark-oauth': 'github' }, 'error=access_denied')
  assert.equal(url, 'https://keyrate.jaybulb.com/account/')
  assert.deepEqual(events, ['SIGNED_OUT', 'OAUTH_FAILED'])
  assert.equal(session, null)
})

test('an error in a link nobody asked for is ignored', async t => {
  const { events } = await comeBack(t, {}, 'error=access_denied')
  assert.deepEqual(events, ['SIGNED_OUT'])
})
