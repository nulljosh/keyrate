# Draft: privacy wording for leaderboards

Waiting for Joshua's approval. Nothing here is published. The policy people read is still `PRIVACY.md` and `web/privacy.html`.

## Changes to the policy

Under **What stays on your device**, replace "Nothing else is saved, and it never leaves the device:" with:

> For leaderboards, the iPhone, iPad and Mac app also keeps today's best speed and accuracy for each mode. Nothing else is saved, and it stays on the device unless you put a result on a leaderboard:

Under **What leaves your device**, replace "Nothing you type and no score. The apps only use the network for two things you choose: an account, and Keyrate Pro through the App Store." with:

> Nothing you type. A score leaves your device only if you are logged in and choose to put it on a leaderboard. The apps only use the network for things you choose: an account, leaderboards, and Keyrate Pro through the App Store.

Under **Accounts (optional)**, replace "Your results are not uploaded." with:

> Your results are not uploaded unless you put one on a leaderboard.

Add a new section after **Accounts (optional)**:

> ## Leaderboards (optional)
> If you are logged in, you can put a result on the daily and weekly leaderboards. We keep your speed, your accuracy, the test mode and your account's ID number. Other people see the speed and accuracy, not your email address or your ID. A daily score is deleted when the day ends and a weekly score when the week ends (both in UTC time). Deleting your account does not remove a score early; it goes when its board ends.

## After approval

1. Copy the wording into `PRIVACY.md` and `web/privacy.html`, with a new date.
2. Check that the App Store privacy answers cover scores linked to an account.
3. Link `/leaderboards/` from the test and the landing page, and take the `noindex` line out of `web/leaderboards/index.html`.
4. Change the lines that say results stay on the device: the account page, and `hStays` in `web/lang.js`.
5. Add `BOARDS = "on"` under `[vars]` in `wrangler.toml`, then deploy.
6. In the iPhone, iPad and Mac app, set `Leaderboards.on` to true in `apple/Keyrate/Leaderboards.swift`, and change "Your results stay on this device" in `SettingsScreen.swift`.
7. In the terminal app, set `boardsOn` to true in `tui/Sources/Board.swift`, and add `keyrate board` to `--help` in `main.swift`. It only reads a leaderboard and sends nothing about your runs.
8. In the Android and desktop app, set `LEADERBOARDS_ON` to true in `kmp/shared/src/commonMain/kotlin/com/nulljosh/keyrate/Board.kt`. Add `<uses-permission android:name="android.permission.INTERNET" />` to `AndroidManifest.xml`, and `modules("jdk.crypto.ec")` under `nativeDistributions` in `kmp/composeApp/build.gradle.kts` so the installed desktop app can make secure connections. It only reads a leaderboard too.
