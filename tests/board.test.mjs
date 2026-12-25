import { test } from 'node:test'
import assert from 'node:assert/strict'
import worker, { Board, MAX_WPM, period } from '../worker/index.js'
import { bestToday } from '../web/score.js'

const storage = () => {
  const saved = new Map()
  return {
    saved,
    get: async k => saved.get(k),
    put: async (k, v) => saved.set(k, v),
    list: async () => new Map(saved),
    setAlarm: async ms => { saved.alarm = ms },
    deleteAll: async () => saved.clear(),
  }
}
// the Worker with its boards in memory, and an accounts server where the token is the account id
const site = t => {
  const boards = new Map()
  const env = {
    BOARDS: 'on',
    ASSETS: { fetch: async () => new Response('page') },
    BOARD: {
      idFromName: name => name,
      get: name => {
        if (!boards.has(name)) boards.set(name, new Board({ storage: storage() }))
        return { fetch: (url, init) => boards.get(name).fetch(new Request(url, init)) }
      },
    },
  }
  t.mock.method(globalThis, 'fetch', async (url, { headers }) => Response.json({ id: headers.Authorization.slice(7) }))
  const as = id => (id ? { Authorization: `Bearer ${id}` } : {})
  return {
    env, boards,
    post: (id, run) => worker.fetch(new Request('https://x/board', { method: 'POST', headers: as(id), body: JSON.stringify(run) }), env),
    read: async (query, id) => (await worker.fetch(new Request(`https://x/board?${query}`, { headers: as(id) }), env)).json(),
  }
}

test('days and weeks are UTC, and a week starts on Monday', () => {
  const sunday = Date.UTC(2026, 11, 27, 23, 59)
  assert.deepEqual(period('day', sunday), { name: 'day:2026-12-27', ends: Date.UTC(2026, 11, 28) })
  assert.deepEqual(period('week', sunday), { name: 'week:2026-12-21', ends: Date.UTC(2026, 11, 28) })
  assert.equal(period('week', Date.UTC(2026, 11, 28)).name, 'week:2026-12-28')
})

test('each account keeps its best run, per mode, daily and weekly', async t => {
  const { post, read, boards } = site(t)
  assert.equal((await post('ann', { mode: 'time:60', wpm: 70, acc: 97 })).status, 204)
  await post('bob', { mode: 'time:60', wpm: 90, acc: 95 })
  await post('ann', { mode: 'time:60', wpm: 50, acc: 100 })
  for (const span of ['day', 'week']) {
    const b = await read(`span=${span}&mode=time:60`, 'ann')
    assert.deepEqual(b.top, [{ wpm: 90, acc: 95, you: false }, { wpm: 70, acc: 97, you: true }])
    assert.equal(b.rank, 2)
  }
  assert.deepEqual((await read('mode=time:15')).top, [])
  const one = [...boards.values()][0]
  await one.alarm()
  assert.equal(one.state.storage.saved.size, 0)
})

test('nothing is stored without a log in or for an impossible score', async t => {
  const { post, boards } = site(t)
  assert.equal((await post('', { mode: 'time:60', wpm: 70, acc: 97 })).status, 401)
  for (const run of [{ mode: 'custom:1', wpm: 70, acc: 97 }, { mode: 'time:60', wpm: MAX_WPM + 1, acc: 97 }, { mode: 'time:60', wpm: '70', acc: 97 }, { mode: 'time:60', wpm: 70, acc: 101 }, null])
    assert.equal((await post('ann', run)).status, 400)
  assert.equal(boards.size, 0)
})

test('the run offered is the fastest one today, in that mode, that can set a best', () => {
  const now = Date.UTC(2026, 11, 24, 12), today = Date.UTC(2026, 11, 24)
  const run = { t: today, key: 'time:60', wpm: 70, acc: 97 }
  const others = [{ ...run, wpm: 60 }, { ...run, t: today - 1, wpm: 99 }, { ...run, key: 'time:60:5000', wpm: 99 }, { ...run, key: undefined, wpm: 99 }]
  assert.equal(bestToday([...others, run], 'time:60', now), run)
  assert.equal(bestToday(others, 'time:15', now), null)
})

test('boards are off unless switched on', async t => {
  const { env } = site(t)
  delete env.BOARDS
  assert.equal(await (await worker.fetch(new Request('https://x/board?mode=time:60'), env)).text(), 'page')
})
