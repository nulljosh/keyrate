# Draft: privacy wording for saving bests to an account

Waiting for Joshua's approval. Nothing here is published. The policy people read is still `PRIVACY.md` and `web/privacy.html`.

## Changes to the policy

Under **What stays on your device**, replace "Nothing else is saved, and it never leaves the device:" with:

> Nothing else is saved. It stays on the device unless you choose to save your best speeds to your account on the website:

Under **What leaves your device**, replace "Nothing you type and no score." with:

> Nothing you type. Your best speeds leave your device only if you choose to save them to your account.

Under **Accounts (optional)**, replace "Your results are not uploaded." with:

> Your results are not uploaded unless you turn on saving on the account page of the website. Then we keep your best speed for each mode, and nothing else about your runs. Turning it off stops new uploads. The speeds already saved stay until you delete your account.

## After approval

1. Copy the wording into `PRIVACY.md` and `web/privacy.html`, with a new date. If the leaderboard wording (`LEADERBOARDS-PRIVACY-DRAFT.md`) goes in too, merge the sentences both drafts change.
2. Update "Your results stay on your device either way" in `README.md`.
3. Check that the App Store privacy answers cover scores linked to an account.
4. Set `SYNC_ON = true` in `web/sync.js`, then deploy.
5. Log in on two browsers, turn saving on in both, and check that a new best in one shows up in the other.
