// Offline: network first, so a deploy never mixes old and new files; the cache only answers when the network does not.
const V = 'keyrate-3'
const CORE = ['/', '/app/', '/session.js', '/score.js', '/words.js', '/lang.js', '/palette.css?v=6', '/fonts/fonts.css', '/icon.svg', '/vendor/tokens.css']
const keep = async (c, r, res) => { if (res.ok || res.type === 'opaque') await c.put(r, res) }
addEventListener('install', e => {
  skipWaiting()
  e.waitUntil(caches.open(V).then(c => Promise.all(CORE.map(u => fetch(u).then(res => keep(c, u, res)).catch(() => {})))))
})
addEventListener('activate', e => e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== V).map(k => caches.delete(k)))).then(() => clients.claim())))
addEventListener('fetch', e => {
  const r = e.request, u = new URL(r.url)
  if (r.method !== 'GET' || u.origin !== location.origin || u.pathname === '/board') return // the api, anything off this origin and the live leaderboards
  e.respondWith(fetch(r).then(res => { const copy = res.clone(); caches.open(V).then(c => keep(c, r, copy)); return res })
    .catch(() => caches.match(r).then(hit => hit || caches.match(r, { ignoreSearch: true })).then(hit => hit || Response.error())))
})
