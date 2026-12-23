import { Lobby } from './race.js'
import { WORDS } from '../web/words.js'

// The site is static files. Only /race reaches code: a WebSocket into the one object that matches racers and runs
// their races (the rules and messages are in race.js).
export default {
  fetch(request, env) {
    const url = new URL(request.url)
    if (url.pathname !== '/race') return env.ASSETS.fetch(request) // keeps the 404 page
    if (request.headers.get('Upgrade') !== 'websocket') return new Response('Expected a WebSocket', { status: 426 })
    const origin = request.headers.get('Origin') // browsers send it; another site's page may not race from here
    if (origin && origin !== url.origin) return new Response('Forbidden', { status: 403 })
    return env.RACES.get(env.RACES.idFromName('lobby')).fetch(request)
  },
}

// ponytail: one object holds every room, in memory. Give each room its own object when one cannot keep up.
export class Races {
  constructor() { this.lobby = new Lobby({ words: WORDS }) }

  fetch() {
    const [client, server] = Object.values(new WebSocketPair())
    server.accept()
    const close = () => { try { server.close(1000) } catch {} }
    const racer = this.lobby.join(m => { try { server.send(JSON.stringify(m)) } catch {} }, close)
    // 25 words and their overflow fit well under this
    server.addEventListener('message', e => { if (typeof e.data === 'string' && e.data.length < 1000) racer.message(e.data) })
    for (const type of ['close', 'error']) server.addEventListener(type, () => { racer.leave(); close() })
    return new Response(null, { status: 101, webSocket: client })
  }
}
