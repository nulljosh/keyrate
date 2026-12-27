// Bests in your account, opt-in. They sit in the account's own data under `keyrate`, in the v2 format score.js reads,
// so deleting the account deletes them. Only the best per mode goes up: no runs, no missed keys, nothing typed.
// Switched off until the privacy policy covers it: see docs/SYNC-PRIVACY-DRAFT.md.
import { readBests } from './score.js'

// false hides the switch on the account page and stops the test page from uploading
export const SYNC_ON = false

// Opt-in is per browser and per account: `sync` holds the id of the account that turned it on.
const who = user => String(user?.id || user?.email || '')
export const isOn = (store, user) => !!who(user) && store.getItem('sync') === who(user)
export const turnOn = (store, user) => store.setItem('sync', who(user))
export const turnOff = store => store.removeItem('sync')

// Both lists together, the higher best wins. Anything that is not a mode key with a real number is dropped.
export function mergeBests(a, b) {
  const out = {}
  for (const list of [a, b]) for (const [k, v] of Object.entries(list || {})) {
    if (/^[a-z]+:\d+(:\w+)*$/.test(k) && Number.isFinite(v) && v > (out[k] || 0)) out[k] = v
  }
  return out
}
const adds = (from, to) => Object.keys(from).some(k => from[k] !== to?.[k])

// Brings this browser and the account to the same bests. Returns { error }, null when it worked.
export async function syncBests(sb, store) {
  const { data: { user }, error } = await sb.auth.getUser()
  if (error) return { error }
  // the account is shared with the other Jaybulb apps: without seeing what they saved, a write could wipe it
  if (!user || !('user_metadata' in user)) return { error: new Error('Syncing is not available right now') }
  const saved = user.user_metadata?.keyrate?.bests, here = readBests(store), bests = mergeBests(here, saved)
  if (adds(bests, here)) store.setItem('bests', JSON.stringify({ v: 2, bests }))
  if (!adds(bests, saved)) return { error: null }
  const r = await sb.auth.updateUser({ data: { ...user.user_metadata, keyrate: { v: 2, bests } } })
  if (r.error) return { error: r.error }
  return { error: adds(bests, r.data.user?.user_metadata?.keyrate?.bests) ? new Error('Your bests were not saved') : null }
}
