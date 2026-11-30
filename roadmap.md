# Keyrate roadmap

Semver. Each minor ships on the web first, then Apple, Kotlin and the terminal. A release is done when `scripts/check.sh` is green, it is deployed, and it has QA screenshots. The history of finished steps lives in `git log`.

Now: **2.5.1** (2026-11-19: the terminal app builds on Linux; brew on macOS and Linux). Grade 2026-11-19: C+ overall. Web B+, landing B, Mac B, iOS C+, Android D, desktop D, joshuatree/Pi D, docs C.

## 2.4.0: Landing and web accounts (shipped 2026-11-19)
- [ ] Docs: architecture.svg redraw, ARCHITECTURE.md and LOOP-HANDOFF.md refresh, a user help page

## 2.5.0: Mac and iPhone (shipped 2026-11-19; App Store and signing items wait on Joshua's Mac)
- [ ] Google and GitHub sign-in (OAuth apps under Joshua's accounts, GitHub OAuth in jaybulb-api)
- [ ] Sign in with Apple entitlement (needs Joshua's team signing)
- [ ] jaybulb-api: GitHub OAuth
- [ ] History: last 20 runs and the keys you miss across them (also the answer to 4.3(a))
- [ ] GitHub releases: a notarized Mac .dmg each tag; iOS links to the App Store or TestFlight
- [ ] App Store: resubmit iOS and Mac with the changes above and a reply to 4.3(a). Expedited review is for urgent bug fixes, not rejections, so it doesn't apply
- [ ] Real iPhone walk upstairs: keyboard, autocorrect off, rotation, VoiceOver

## 2.6.0: Terminal
- [ ] `keyrate` TUI made live (tui/, SwiftPM): the test, the result card, the five keys
- [ ] Linux build of the TUI (Swift on Linux) for the Pi and servers (CI job tui-linux added)

## 2.7.0: Everywhere
- [ ] Check it on the Pi itself (`keyrate` in the joshuatree shell, open :8080 from another device)
- [ ] Android: emulator walk, soft keyboard, release build under 10 MB, Play internal test (Joshua signs in)
- [ ] Desktop: Linux .deb and Windows .msi built on CI; Wayland, X11 and Windows font checks

## 2.8.0: Fast and solid
- [ ] Landing and test at Lighthouse 100 across the board, no layout shift
- [x] Shared jaybulb.com CSS and JS vendored, so the site needs one origin (web/vendor, CSP no longer allows jaybulb.com, 2026-11-29)
- [x] CSP and security headers in web/_headers (live, checked 2026-11-29)
- [x] Works offline as an installable web app (manifest + network-first service worker, 2026-11-29)
- [ ] CLOUDFLARE_API_TOKEN secret, then deploy on push

## 3.0.0: Online
- [ ] Bests synced to your account (opt-in; storage format v2, hence the major)
- [ ] Leaderboards, daily and weekly per mode
- [ ] Profile and avatar (upload or a generated keycap)
- [x] Shareable result card. Web done 2026-11-29 (a 1200x630 PNG, shared or saved). Native ports open.

## 3.1.0: Languages
- [ ] Spanish, French, German and Portuguese word lists from public domain novels, a language picker, translated UI, right-to-left check

## 3.2.0: Practice
- [x] Lessons: home row first, a finger guide on the keyboard. Web done 2026-11-29 (home, top, bottom row; 95% accuracy moves on). Native ports open.
- [x] Test options: stop on error, blind, zen, key sounds (off by default). Web done 2026-11-29; stop on error never sets a best. Native ports still open.
- [x] Custom text (never sets a best), word list sizes 200 and 1k. Web done 2026-11-29. The 5k list still needs a bigger novel count, and the native ports are open.

## 4.0.0: Races
- [ ] Live races and matchmaking on Durable Objects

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
