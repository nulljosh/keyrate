# Draft: privacy wording for live races

Waiting for Joshua's approval. Nothing here is published. The policy people read is still `PRIVACY.md` and `web/privacy.html`.

## Changes to the policy

Under **What leaves your device**, replace "Nothing you type and no score." with:

> Nothing you type. Your progress and speed leave your device only while you are in a live race on the website.

Add a new section after **What leaves your device**:

> ## Live races (optional)
> You can race other people on the website without an account. While you race, your browser sends our server (Cloudflare) how many characters you have typed correctly, never the keys you press. The server works out your speed and place from that. The other people in the race see your progress, speed and place next to a player number, not a name. We do not save your progress, speed or place: they are gone when the race ends.

## After approval

1. Copy the wording into `PRIVACY.md` and `web/privacy.html`, with a new date. If the leaderboard or syncing wording (`LEADERBOARDS-PRIVACY-DRAFT.md`, `SYNC-PRIVACY-DRAFT.md`) goes in too, merge the sentences the drafts change.
2. Link `/race/` from the landing page footer (`web/index.html`) and the test (`web/app/index.html`), take the `noindex` line out of `web/race/index.html`, and add the page to `web/sitemap.xml`.
3. Change "scores never leave the device" and the race page's row in `ARCHITECTURE.md`.
4. Deploy, then open `/race/` in two browsers and check that they land in the same race and both finish.
