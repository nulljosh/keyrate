# Architecture

A typing test that finds the keys you keep missing. Static pages on the web, no build step, and three native apps that follow the same rules. An account is optional and scores never leave the device.

## One set of rules

`web/session.js` decides what a keystroke does and `web/score.js` turns a finished run into numbers. Neither touches the page. `apple/`, `kmp/` and `tui/` port both, and every port runs the cases in `tests/vectors.json`, so a score means the same thing everywhere. `scripts/vectors.mjs` writes the Swift and Kotlin test files from that one list; `scripts/wordlist.mjs` does the same for the words.

## How the web test runs

A hidden input holds every word typed so far. On each input the page hands the whole text to `Session.setText()`, which accepts it or refuses it, and redraws the words. A finished run goes through `stats()`. Bests, settings, the last 20 runs and the keys missed go to `localStorage`.

The page starts with the 1,000 English words. Picking the 5k list or another language fetches that list, and the service worker keeps it for offline use.

| Web file | What it owns |
|---|---|
| `web/index.html`, `hero.js`, `hero.css` | The landing page. |
| `web/app/index.html` | The test: modes, options, result, history, lessons, share picture. |
| `web/session.js` | One run's rules. |
| `web/score.js` | Speed, accuracy, consistency, missed keys, drill and lesson words. |
| `web/words.js` | The 1,000 English words and the quotes. |
| `web/words/` | The other 4,000 English words, and Spanish, French, German and Portuguese. Each file names its source novels. |
| `web/lang.js` | Every label, in five languages. |
| `web/account/index.html`, `spark.js` | Optional account at api.jaybulb.com. |
| `web/sync.js` | Opt-in syncing of bests to the account. Switched off (`SYNC_ON`) until the privacy wording is approved. |
| `web/sw.js` | Offline: network first, cache when there is none. |
| `web/help.html`, `privacy.html` | Help and privacy. |

| Elsewhere | What it owns |
|---|---|
| `apple/` | iPhone, iPad and Mac app. SwiftUI, one xcodegen target. Keyrate Pro lives here. |
| `kmp/` | Android and desktop app. `shared/` has the rules, `composeApp/` the screens. |
| `tui/` | The test in a terminal, on macOS and Linux. Shares the Swift rules. |
| `scripts/single.mjs` | The web test as one file, English only, for JoshuaTree on the Pi. |
| `scripts/check.sh` | Every check before a push. |
| `worker/index.js` | Live races on Durable Objects: matchmaking and the race clock, a WebSocket at `/race/ws`. |
| `web/race/index.html` | The race page at `/race/`. Not linked from the site until the privacy policy covers races (`RACES-PRIVACY-DRAFT.md`). |
| `web/leaderboards/index.html` | The leaderboards page at `/leaderboards/`. Not linked from the site until the privacy policy covers leaderboards. |
| `wrangler.toml` | Cloudflare: only `web/` is served as files, and the race Worker. |

## Word lists

Counted for Keyrate from public domain novels on Project Gutenberg, never copied from another typing app. Every book weighs the same, a word has to turn up in several books, and names, archaic words and grim words are left out. The Gutenberg numbers are at the top of each file.
