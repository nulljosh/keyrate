import { test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

test('the one-file build for the Pi links to no other file and its script parses', () => {
  const dir = mkdtempSync(join(tmpdir(), 'keyrate-'))
  try {
    const out = join(dir, 'keyrate.html'), script = join(dir, 'keyrate.mjs')
    execFileSync(process.execPath, [fileURLToPath(new URL('../scripts/single.mjs', import.meta.url)), out])
    const html = readFileSync(out, 'utf8')
    assert.doesNotMatch(html, /<link /)
    assert.doesNotMatch(html, /<img |<script[^>]* src=/)
    assert.match(html, /--color-bg: #fff/) // the palette is inline
    writeFileSync(script, html.match(/<script type="module">\n([\s\S]*?)<\/script>/)[1])
    execFileSync(process.execPath, ['--check', script])
  } finally { rmSync(dir, { recursive: true, force: true }) }
})
