# Ichino 2.0.0 development notes

## Change log

- 2026-12-26 — Added **Scan to autofill** for paired Banapass cards and documented it in the README. A matching scan fills the UID and masked saved code; editing the UID or forgetting the shortcut clears the autofilled code. Verified that the existing **Scan to log in** submits directly without filling the form, and preview still works. First pairing requires the printed code. No card keys were added. All seven `qr_login_dialog_test.dart` tests passed in the isolated Flutter workspace with mocked NFC. Diff checks passed. Physical NFC and live login remain unverified.
- 2026-12-26 — Made Android the only build and release target. Removed the Windows, Linux, macOS and iOS runners, desktop window controls, WinHTTP transport and unused dependencies. Kept tablet layouts and the game services' `Windows/Lite` request header. Updated the APK workflow, VS Code tasks, icon generator and README. Verified 130 Flutter tests across two runs in an isolated copy (restored the missing `LICENSE` fixture before rerunning its test), all five launcher icon sizes, workflow dependencies and artifact names, VS Code JSON and `git diff --check`. No device or APK build was run.
- 2026-12-25 — Applied patch `4e19e729a520a7dabc05c72b223a6e51bf742165` against the English Song Search heading. Signed-in users can open **B50** to view Best 35 and Best 15 scores, refresh account data and save the board as a PNG. Translated the new controls, messages and matching test expectations. All five `best50_test.dart` tests passed in the isolated Flutter workspace. The adapted patch passed `git apply --reverse --check`.
- 2026-12-25 — Added an opt-in Android Banapass shortcut after a successful login or preview. A matching scan submits the existing saved account code, respecting Preview mode. The shortcut stores one fingerprint bound to the UID, account and connection settings. Added **Forget card shortcut**, documentation and a mocked pairing test covering mismatches, preview and removal. `git diff --check` passed. Local Flutter testing was interrupted during startup; use the commit's GitHub Actions checks for results. Physical tap testing remains outstanding.
- 2026-12-25 — Improved Banapass scanning: dismiss the keyboard before scanning, show the detected card type, accept spaced four-byte UIDs from MIFARE Classic Tool and clear the printed access code when a rescan changes the serial. Updated the README and added a widget test for same-card and different-card rescans and manual UID submission. `git diff --check` passed. Physical cards and live login remain unverified.
- 2026-12-25 — Compared the supplied Android demo with `MainActivity.kt`, `card_login_dialog.dart`, `card_login_client.dart` and `app_controller.dart`. Recorded the [FeliCa scan gap](#felica-scan-gap). Documentation only; no hardware or live login test.
- 2026-12-25 — Reviewed the seven linked project overviews and clarified the scope of the Kou reference in the README. Static PE metadata reports image version 0.0 for `amdaemon.exe`, which does not identify a product release. The executable was neither run nor committed.
- 2026-12-25 — Recorded the [card reader research leads](#card-reader-research-leads) and their verification status. Confirmed with `file` and `git status` that `amdaemon.exe` is an untracked 64-bit Windows executable in the project root. No application code changed.
- 2026-12-24 — Added `NOTES.md` to version control with the original 20-commit history and the card login changes in `3b187c3`. The staged changes passed `git diff --cached --check`. APK verification is pending. Flutter 3.50.4 required Android Gradle Plugin 9.1.1 in the temporary build copy; the repository still specifies 9.1.0.
- 2026-12-24 — Added optional Android NFC scanning to the card dialogs. A four-byte NFC-A serial can fill the Banapass or MIFARE field; the access code remains manual. FeliCa detection does not generate AccountS login data. Updated the README and added a mocked scan test for serial entry and clearing on FeliCa detection. `git diff --check` and all 21 tests in `qr_login_dialog_test.dart`, `card_login_client_test.dart` and `qr_preview_login_test.dart` passed in an isolated Flutter 3.50.4 build copy. Physical cards and live server login remain untested.
- 2026-12-24 — Added a standing instruction to `AGENTS.md` to record every repository change here during the same task, including any verification performed.

## FeliCa scan gap

The 26-second recording shows an Aime form and an NFC prompt around 0:04, populated fields around 0:06, sign-in around 0:09 and a synced account with a write cooldown around 0:23. It does not demonstrate Banapass login.

The visible fields are RC, ID, CKV and WCNT (16 bytes each), plus MACA (8 bytes). They total 72 bytes. Ichino expects an 88-byte AccountS body. The recording hides values and shows no network messages, so it cannot establish the request layout or explain the size difference.

On Android, `MainActivity.scan` returns only the string `felica` for NFC-F. The dialog therefore requires external reader data before it can call the existing login and sync flow. Verify the reader output and request format against a documented compatible reader interface before changing the client.

## Card reader research leads

A contributor reported using AimeDB network traffic, serial traffic from a SEGA reader and AIC Pico to build a working implementation. They described AIC Pico as a reference for communication between the game and reader. That interface alone cannot establish what the game sends to AimeDB. The contributor's build has not been independently verified.

The linked project overviews cover different parts of the system:

- **Kou** documents MIFARE AiME support only. Its README does not confirm Banapass AccountEx or FeliCa AccountS compatibility.
- **remote-aimeio** bridges Android NFC to Segatools. **PN532-Aime-Reader** uses an external reader. **segatools** emulates arcade hardware. Reader support in these projects does not establish standalone AimeDB login support in Ichino.
- **ARTEMiS** emulates network services. **arcade-notes** documents arcade platforms, and **SEGAguide** covers PC setup. These descriptions do not verify Ichino's request formats.

Keep three checks separate:

1. **Phone and card:** Confirm the serial byte order with a known NFC-A test card. FeliCa detection only establishes that the phone recognized the card technology.
2. **Game and reader:** Check the reader message format against documented examples. The Android scan does not produce the AccountS reader data.
3. **Game and AimeDB:** Compare `CardLoginClient` with an independent, sanitized interoperability fixture. The current loopback tests check local expectations; compatibility with a live server remains unverified.

Contributor references: [Kou](https://git.fragrance.moe/Fragrance/Kou), [remote-aimeio](https://git.fragrance.moe/Nyauru/remote-aimeio), [arcade-notes](https://git.fragrance.moe/ttsukasa13/arcade-notes), [PN532-Aime-Reader](https://git.fragrance.moe/zhicheng233/PN532-Aime-Reader), [SEGAguide](https://gitea.tendokyu.moe/Dniel97/SEGAguide), [artemis](https://gitea.tendokyu.moe/witherornot/artemis), [segatools](https://gitea.tendokyu.moe/roxandtol/segatools).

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
