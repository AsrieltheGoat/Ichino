# Ichino 2.0.0 development notes

## Change log

- 2026-12-24 — Added `NOTES.md` to version control with the original 20-commit history and the card login changes in `3b187c3`. The staged changes passed `git diff --cached --check`. APK verification is pending. Flutter 3.50.4 required Android Gradle Plugin 9.1.1 in the temporary build copy; the repository still specifies 9.1.0.
- 2026-12-24 — Added optional Android NFC scanning to the card dialogs. A four-byte NFC-A serial can fill the Banapass or MIFARE field; the access code remains manual. FeliCa detection does not generate AccountS login data. Updated the README and added a mocked scan test for serial entry and clearing on FeliCa detection. `git diff --check` and all 21 tests in `qr_login_dialog_test.dart`, `card_login_client_test.dart` and `qr_preview_login_test.dart` passed in an isolated Flutter 3.50.4 build copy. Physical cards and live server login remain untested.
- 2026-12-24 — Added a standing instruction to `AGENTS.md` to record every repository change here during the same task, including any verification performed.

## Initial snapshot

The history below covers all 20 commits on `main` through `8a002cb` as of 2026-12-24, newest first. Author names come from Git.

## Card login · `3b187c3`

- **Overview:** Added Banapass (AccountEx) and Aime (AccountS) alongside QR login. The Aime dialog can switch to MIFARE. All three card methods support read-only preview. Android can detect FeliCa, but AccountS login requires data from an external reader.
- **Settings:** Added an AimeDB TCP endpoint and key. Both default to blank and survive settings import and export. **Exported settings include the configured key.** The app saves the access code locally and discards the reader data and serial.
- **Login flow:** Added `CardLoginClient` and shared the preview flow with QR login. Card login clears stale QR tokens and checks that the game server returns the expected account. Changing settings during lookup or preview cancels login. An active cabinet session stops at preview.
- **Tests added:** Covered settings import and export, invalid input, missing endpoints, request formatting and split TCP replies for each method, switching to MIFARE, continuing from preview, and rejecting a mismatched account.
- **Documentation:** Updated the [README quick start](README.md#quick-start) and added [card setup, compatibility and storage details](README.md#card-login).

## Commit history

### 2026-12-24 · Asriel Nguyen

- `8a002cb` — Made MiuiX navigation labels scale down to fit one line and corrected the expected capitalization of “AES key” in a validation test. The commit title mentions a missing library, but the diff contains no dependency change.
- `2022e04` — Removed macOS and iOS builds and release artifacts from GitHub Actions. CI continues to build Android, Windows and Linux. The Apple platform projects and local build instructions remain.
- `264cbfc` — Translated the interface, validation messages, activity logs, README and development tooling into English. Updated related tests and mapping data.

### 2026-12-22 · chuxuehaocai

- `83a0a36` — Restored gift songs as presents in the in-game UI. Removed the extra music unlock introduced in `9750e2c` and updated the screen text and regression test.

### 2026-12-19 · chuxuehaocai

- `9750e2c` — Added a base music unlock alongside each gift song to address delivery failures. The December 22 change superseded this behavior.
- `15ef52c` — Preserved input focus when pasting and fixed stalls in the collectible picker.
- `48f2d4a` — Added tap-outside keyboard dismissal.
- `e43f83f` — Corrected the malformed GlobalSign intermediate certificate on iOS.
- `df37b59` — Capped custom ratings at 99,999.
- `d0b3bfe` — Added a GitHub link to the About page.

### 2026-12-18 · chuxuehaocai

- `26bb8b2` — Added gift songs to Entertainment and introduced a shared song picker.
- `71cee27` — Updated connection settings, PowerOn region lookup and OPT resource delivery.

### 2026-12-17 · chuxuehaocai

- `38f16f8` — Corrected contrast for MiuiX tertiary buttons.
- `5d7aad1` — Added a Settings switch between Material and MiuiX.
- `1cc37f2` — Removed internal A000 labels from user-facing text.
- `ecc229f` — Added custom theme colors for Material and MiuiX.
- `38b1f95` — Fixed issues with login, account writes and mobile ticket forms.
- `84c952f` — Repaired paid ticket and collectible issuance.

### 2026-12-16

- `302250a` · chuxuehaocai — Imported the Ichino 2.0.0 Flutter source, platform projects, assets, tests, build workflows and documentation.
- `1f2b857` · ±nil — Added the GPL-3.0 license.
