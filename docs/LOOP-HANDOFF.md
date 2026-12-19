# Keyrate loop handoff (2026-12-18)

## What the loop is

A self-paced `/loop` that takes `roadmap.md` one small step at a time. Each step ends with its check green and a look at the result in light and dark. No cron, no background jobs. Nothing is pushed until `scripts/check.sh` passes.

## Where things stand

- **Web:** live at keyrate.jaybulb.com. The test is at /app, help at /help. Modes: time, words, quote, drill, lesson, custom text. Lists of 200, 1,000 and 5,000 words. Five languages. History of the last 20 runs. Optional account.
- **iPhone, iPad and Mac:** SwiftUI app in `apple/`. 2.6.0 with Keyrate Pro is built and waits for its turn to be submitted. The words, rules and scoring match the web; custom text, lessons, the list sizes and the other languages are web only.
- **Android, Windows, Linux:** `kmp/` builds on CI and has not been released.
- **Terminal:** `tui/` is the live test, built on macOS and Linux by CI.
- **Shared scoring:** every port runs `tests/vectors.json`.

## Next, in order

1. Submit 2.6.0 (needs Joshua's yes). See the Pro section of `roadmap.md` for what to check first.
2. The new languages and the 5k list in the native apps.
3. The open lines in `roadmap.md`, top to bottom. Skip anything that needs Joshua's login or a store action.

## Restart prompt

```
/loop keyrate: take the next open line in roadmap.md that does not need Joshua, one small step at a time. Check with scripts/check.sh, look at it in light and dark, then open a pull request.
```
