import { test } from 'node:test'
import assert from 'node:assert/strict'
import { WORDS } from '../web/words.js'
import { MORE } from '../web/words/en5k.js'
import { LANGS, UI, fill } from '../web/lang.js'
import { Session } from '../web/session.js'
import { sumMisses, topMisses } from '../web/score.js'

test('the 5k list is 5,000 different lowercase words, the first thousand being the 1k list', () => {
  const all = [...WORDS, ...MORE]
  assert.equal(all.length, 5000); assert.equal(new Set(all).size, 5000)
  for (const w of MORE) assert.match(w, /^[a-z]{3,14}$/)
})

test('every other language has a thousand different words and some proverbs', async () => {
  for (const l of Object.keys(LANGS).filter(l => l !== 'en')) {
    const { WORDS, QUOTES } = await import(`../web/words/${l}.js`)
    assert.equal(new Set(WORDS).size, 1000, l); assert.equal(WORDS.length, 1000, l)
    for (const w of WORDS) { assert.match(w, /^\p{L}{1,14}$/u, l); assert.equal(w, w.normalize('NFC')) }
    assert.ok(QUOTES.length >= 10)
    for (const q of QUOTES) { assert.equal(q, q.normalize('NFC').replace(/\s+/g, ' ').trim()); assert.doesNotMatch(q, /[’“”]/) } // typeable marks
  }
})

test('every language says everything, with the same placeholders', () => {
  const holes = s => (s.match(/\{\w+\}/g) ?? []).sort()
  for (const l of Object.keys(LANGS)) for (const [k, v] of Object.entries(UI.en)) {
    const t = UI[l][k]
    assert.ok(t, `${l}.${k}`)
    if (typeof v === 'string') assert.deepEqual(holes(t), holes(v), `${l}.${k}`)
    else assert.deepEqual(Object.keys(t), Object.keys(v), `${l}.${k}`)
  }
  assert.equal(fill('{a} of {b}', { a: 0, b: 'x' }), '0 of x')
})

test("punctuation adds 's in English only", () => {
  const low = () => .02, run = possessive => new Session({ kind: 'words', n: 1, words: ['casa'], quotes: [], possessive, random: low })
  let i = 0; const s = run(true), seq = [.5, .02]; s.random = () => seq[i++ % 2]
  assert.equal(s.decorate('casa'), "casa's")
  i = 0; const t = run(false); t.random = () => seq[i++ % 3] ?? 0
  assert.equal(t.decorate('casa'), 'casa-casa')
})

test('history adds up the misses of every run', () => {
  assert.deepEqual(topMisses(sumMisses([{ misses: { e: 2, é: 1 } }, {}, { misses: { e: 1, ' ': 2 } }])), [['e', 3], [' ', 2], ['é', 1]])
})
