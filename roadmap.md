# Keyrate roadmap

Semver. Each minor ships on the web first, then Apple, Kotlin and the terminal. A release is done when `scripts/check.sh` is green, it is deployed, and it has QA screenshots. The history of finished steps lives in `git log`.

Now: **2.5.1** (2026-11-19: the terminal app builds on Linux; brew on macOS and Linux). Grade 2026-11-19: C+ overall. Web B+, landing B, Mac B, iOS C+, Android D, desktop D, joshuatree/Pi D, docs C.

## 2.4.0: Landing and web accounts (shipped 2026-11-19)

## 2.5.0: Mac and iPhone (shipped 2026-11-19; App Store and signing items wait on Joshua's Mac)
- [ ] Google and GitHub sign-in (OAuth apps under Joshua's accounts, GitHub OAuth in jaybulb-api)
- [ ] Sign in with Apple entitlement (needs Joshua's team signing), then set `appleSignIn` to true in `SettingsScreen.swift`. The sign-in code is in
- [ ] jaybulb-api: GitHub OAuth
- [ ] GitHub releases: a notarized Mac .dmg each tag (the README and landing link to the App Store; `scripts/dmg.sh` makes and attaches it, still to do: run it on Joshua's Mac, or add signing secrets so CI can)

## 2.6.0: Keyrate Pro
- [ ] Drill and the heat map behind Pro, tested and submitted. Before submitting: the App Privacy label must add email for accounts (it says Data Not Collected), and the review notes must stop saying there are no network calls

## 2.6.x: Terminal

## 2.7.0: Everywhere
- [ ] Check it on the Pi itself (`keyrate` in the joshuatree shell, open :8080 from another device)
- [ ] Android: emulator walk (type a full run on the soft keyboard), measure the release build (`cd kmp && ./gradlew :composeApp:assembleRelease` prints the size and fails at 10 MB), Play internal test (Joshua signs in)
- [ ] Desktop: look at the text on a real Wayland, X11 and Windows screen (CI builds the .deb and .msi, and checks the system fonts first)

## 2.8.0: Fast and solid
- [ ] Landing and test at Lighthouse 100 across the board, no layout shift
- [ ] CLOUDFLARE_API_TOKEN secret, then deploy on push

## 3.0.0: Online
- [ ] Bests synced to your account (opt-in; storage format v2, hence the major). Format v2 and the opt-in upload are in on the web (switched off); still to do: approve `docs/SYNC-PRIVACY-DRAFT.md`, then switch it on
- [ ] Leaderboards, daily and weekly per mode. The server (`/board`, switched off), the web page (`/leaderboards/`, not linked), the iPhone, iPad and Mac screen (switched off), a read-only leaderboard in the Android and desktop apps (switched off) and a read-only `keyrate board` in the terminal (switched off) are in; still to do: approve `docs/LEADERBOARDS-PRIVACY-DRAFT.md` and follow its steps, then adding a run from Android, desktop and the terminal (they have no accounts yet)
- [ ] Profile and avatar (upload or a generated keycap)

## 3.1.0: Languages

## 3.2.0: Practice

## 4.0.0: Races
- [ ] Live races and matchmaking on Durable Objects. The server (`/race/ws`) and the web page (`/race/`, not linked) are in; still to do: approve `docs/RACES-PRIVACY-DRAFT.md` and follow its steps

## The long road (one line each; a major only when stored data or the scoring changes)
- 5.0.0: Coach. A plan built from your weak keys: daily drills, streaks, a weekly report
- 6.0.0: Keyboards. Layouts (Dvorak, Colemak, AZERTY, QWERTZ), split and ortho boards drawn as you own them
- 7.0.0: Code. Typing tests in real code (Swift, Kotlin, JS, Python) with brackets and indents scored
- 8.0.0: Classroom. Teachers make a class, set a test, see the room's weak keys (no student tracking beyond the class)
- 9.0.0: Hardware. Read a USB or Bluetooth keyboard's own key events; per-switch timing on the Pi (joshuatree)
- 10.0.0: Open scoring. The scoring spec and vectors as a standard other apps can pass
- 20.0.0: Every language Keyrate's word lists cover with public domain text, typed in its own script
- 50.0.0: Ten years of your typing: the long graph, exportable, yours
- 100.0.0: Keyrate on every screen with a keyboard, the same score on all of them

## Launch (Joshua)
Apple login and 2FA, Play sign-in, signing and notarizing, store submits. Product Hunt (a Tuesday), Show HN, r/typing, r/MechanicalKeyboards, r/macapps.

## Out of scope
Themes beyond light and dark in the brand palette. Ads. Tracking.

## Inbox
New Apple Notes land here; sort them into a release.

## Ingested 2026-11-23

- [ ] **Keyrate**: Simplify readme + Claude markdowns.
  - Refresh and update roadmap. Give it a md folder.
  - Fix and resolve all GitHub issues.
