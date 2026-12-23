import test from 'node:test'
import assert from 'node:assert/strict'
import { Lobby, MAX_RACERS, RACE_WORDS, COUNTDOWN_MS, LIMIT_MS } from '../server/race.js'

// a lobby on a clock the test moves by hand
function setup() {
  let now = 1000, timers = []
  const lobby = new Lobby({
    words: ['cat', 'dog', 'sun'],
    now: () => now,
    later: (f, ms) => { const t = { f, at: now + ms }; timers.push(t); return t },
    cancel: t => { timers = timers.filter(x => x !== t) },
  })
  const wait = ms => {
    now += ms
    const due = timers.filter(t => t.at <= now)
    timers = timers.filter(t => t.at > now)
    due.forEach(t => t.f())
  }
  const join = () => {
    const got = [], me = { got, closed: false }
    Object.assign(me, lobby.join(m => got.push(m), () => { me.closed = true }))
    me.last = type => got.findLast(m => m.type === type)
    me.words = me.last('room').words
    me.type = text => me.message(JSON.stringify({ text }))
    return me
  }
  return { join, wait }
}

test('two racers are matched, counted down and given the same words', () => {
  const { join, wait } = setup()
  const a = join()
  assert.equal(a.last('countdown'), undefined)
  const b = join()
  assert.equal(a.words.length, RACE_WORDS)
  assert.deepEqual(a.words, b.words)
  assert.deepEqual(a.last('room').racers, [1, 2])
  a.type(a.words[0] + ' ') // too early
  assert.equal(a.last('progress'), undefined)
  wait(COUNTDOWN_MS)
  assert.ok(a.last('go') && b.last('go'))
  a.type(a.words[0] + ' ')
  assert.deepEqual(b.last('progress'), { type: 'progress', id: 1, correct: 1, done: false })
})

test('a full or started room takes nobody else', () => {
  const { join, wait } = setup()
  const first = Array.from({ length: MAX_RACERS }, join)
  const next = join()
  assert.deepEqual(next.last('room').racers, [1])
  assert.equal(first[0].last('room').racers.length, MAX_RACERS)
  join()
  wait(COUNTDOWN_MS)
  assert.deepEqual(join().last('room').racers, [1])
})

test('leaving before the start stops the countdown and frees the place', () => {
  const { join, wait } = setup()
  const a = join(), b = join()
  b.leave()
  assert.ok(a.last('waiting'))
  wait(COUNTDOWN_MS)
  assert.equal(a.last('go'), undefined)
  join()
  assert.deepEqual(a.last('room').racers, [1, 3])
})

test('wrong words do not win, however fast', () => {
  const { join, wait } = setup()
  const a = join(), b = join()
  wait(COUNTDOWN_MS)
  wait(1000)
  let junk = ''
  for (let i = 0; i < RACE_WORDS; i++) b.type(junk += 'x ')
  let text = ''
  wait(20000)
  for (const w of a.words) a.type(text += w + ' ')
  const { results } = a.last('end')
  assert.deepEqual(results.map(r => r.id), [1, 2])
  assert.equal(results[0].correct, RACE_WORDS)
  assert.ok(a.closed && b.closed)
})

test('the time limit ends a race, and a paste goes last', () => {
  const { join, wait } = setup()
  const a = join(), b = join()
  wait(COUNTDOWN_MS)
  a.type(a.words.join(' '))
  b.message('not json')
  b.type(b.words[0] + ' ')
  assert.equal(a.last('end'), undefined)
  wait(LIMIT_MS)
  const { results } = b.last('end')
  assert.deepEqual(results.map(r => [r.id, r.finished, r.pasted]), [[2, false, false], [1, true, true]])
})

test('the last one still typing leaving ends the race', () => {
  const { join, wait } = setup()
  const a = join(), b = join()
  wait(COUNTDOWN_MS)
  let text = ''
  for (const w of a.words) { wait(500); a.type(text += w + ' ') }
  b.leave()
  assert.deepEqual(a.last('end').results.map(r => r.id), [1])
})
