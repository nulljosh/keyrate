// Bests saved to the account, only for people who turn it on at /account/. Only best speeds go up, never runs or text.
// On this device nothing changes: one `best:...` entry per mode. On the account they sit together, format 2:
//   user_metadata.keyrate = { v: 2, on: true, bests: { 'best:time:60': 84 } }
// The account is shared with the other Jaybulb apps, so everything else in user_metadata is sent back untouched.
import { createClient } from './spark.js'

export const ON = false // hidden until privacy.html says bests can be uploaded and it has been tried against the live api
const V = 2, FLAG = 'sync' // FLAG holds the id of the account this browser syncs with, so a second person logging in does not inherit it
const KEY = /^best:(time|words|quote|drill):\d+(:\d+)?(:[a-z]{2})?$/

const clean = o => Object.fromEntries(Object.entries(o ?? {}).filter(([k, v]) => KEY.test(k) && Number.isFinite(v) && v > 0))
export const localBests = store => clean(Object.fromEntries(Array.from({ length: store.length }, (_, i) => store.key(i)).map(k => [k, +store.getItem(k)])))
export function mergeBests(a, b) { // the higher speed wins for every mode
  const out = clean(a)
  for (const [k, v] of Object.entries(clean(b))) out[k] = Math.max(out[k] ?? 0, v)
  return out
}
export const isSyncing = (store, user) => !!user?.id && store.getItem(FLAG) === String(user.id)

const unavailable = () => ({ error: new Error('syncing is not available right now') })
async function account(auth) {
  const { data: { user }, error } = await auth.getUser()
  if (error) return { error }
  const meta = user.user_metadata
  // details we cannot read, or a newer format than ours: leave them alone rather than write over them
  if (!user.id || !meta || typeof meta !== 'object' || meta.keyrate?.v > V) return unavailable()
  return { user, meta, saved: meta.keyrate, error: null }
}
async function write(auth, meta, keyrate) {
  const { data, error } = await auth.updateUser({ data: { ...meta, keyrate } })
  if (error) return { error }
  return data.user?.user_metadata?.keyrate?.on === keyrate.on ? { error: null } : unavailable()
}
async function exchange(auth, store, { meta, saved }) {
  const bests = mergeBests(localBests(store), saved?.bests), had = clean(saved?.bests)
  if (!saved?.on || Object.keys(bests).some(k => bests[k] !== had[k])) {
    const { error } = await write(auth, meta, { v: V, on: true, bests })
    if (error) return { error }
  }
  // read again: a run may have finished while the request was out
  for (const [k, v] of Object.entries(mergeBests(localBests(store), bests))) store.setItem(k, v)
  return { error: null }
}

export async function turnOn(auth, store) {
  const a = await account(auth); if (a.error) return a
  const r = await exchange(auth, store, a)
  if (!r.error) store.setItem(FLAG, a.user.id)
  return r
}
// Takes the bests off the account. This device keeps its own; other browsers see `on: false` and stop too.
export async function turnOff(auth, store) {
  const a = await account(auth); if (a.error) return a
  const r = await write(auth, a.meta, { v: V, on: false })
  if (!r.error) store.removeItem(FLAG)
  return r
}
export async function syncBests(auth, store) {
  if (!store.getItem(FLAG)) return { error: null }
  const a = await account(auth); if (a.error) return a
  if (!isSyncing(store, a.user)) return { error: null }
  if (!a.saved?.on) { store.removeItem(FLAG); return { error: null } }
  return exchange(auth, store, a)
}
export const syncNow = async () => { if (ON) await syncBests(createClient('https://api.jaybulb.com').auth, localStorage) }
