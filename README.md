# Ichino 2.0.0

Ichino is a Flutter app for managing account data, tickets, collectibles and local resources on Windows, macOS, Linux, Android and iOS.

- Version: **2.0.0+20000**
- Design: **Google Era** by default. Switch to **MiuiX** in Settings. Both styles support light and dark themes and custom colors.
- Supported platforms: Windows 10+, macOS, Linux, Android and iOS (Flutter)

## Features

| Feature | Description |
| --- | --- |
| Custom window frame | On Windows, macOS and Linux, `window_manager` hides the system title bar. Floating controls in the upper right minimize, maximize and close the window. Drag anywhere along the top to move the window or double-click to maximize it. |
| Account sidebar | After login, the sidebar shows your icon, username and online status. Full-width ASCII characters in usernames automatically convert to half-width. |
| Connection settings | Edit server and connection details in Settings. Changes save automatically. |
| Themes | Choose Google Era or MiuiX, follow the system theme or select light or dark mode, and customize the theme color. Android devices with Monet can use system colors. |
| Login and logout | Select **Log in** and paste decoded QR data. Choose normal login or read-only preview mode. Normal login syncs account data immediately. Writes unlock after 60 seconds. Manual logout takes 2 seconds. A successful `UpsertUserAll` request logs you out automatically. |
| Region details | Fetch region and arcade details on demand in Settings. Login does not send this request automatically. |
| Account snapshots | Sync songs, items, collectibles, travel partners, player icons and scores immediately after login. The write cooldown does not affect Get requests. |
| Regular tickets | Send one 2×, 3× or 5× ticket at a time. |
| Collectibles | Filter titles, icons, nameplates and backgrounds and specify quantities. |
| Travel partners | Search and filter 27 built-in partners or enter a custom ID. |
| Rating | Edit the player rating and preview rating. |
| mai-Miles | Set a custom value within the allowed range. |
| Song unlocks | Unlock base and hidden songs, Master and Re:Master. Search, filter, select multiple songs or enter custom IDs. Song aliases are cached locally. |
| Score deletion | Clear a score for a specific song and difficulty. |
| Ticket checks | Unused regular tickets block writes. You can discard them before continuing. |
| Preview mode | View a read-only player summary without calling `UserLoginApi` or starting the cooldown. Continue login or exit preview from Overview. |
| OPT Workshop | Download and automatically extract an `.opt` file from a direct URL or choose a local file. |
| About | View the open-source license and credits for LXNS. |
| Activity log | View, copy and clear records of actions and errors. |

## Quick start

1. Open **Settings** and enter the server and connection details. Changes save automatically.
2. If needed, go to **Settings → PowerOn region details** and select **Fetch PowerOn data**.
3. Return to **Overview**. Select **Log in** for decoded QR data, or use one of the [card login options](#card-login).
   - Leave **Preview mode** unchecked to log in and sync immediately. Writes unlock after 60 seconds.
   - Check **Preview mode** to view only the player summary. From Overview, you can log in to the game server or exit preview.
4. If the account has unused regular tickets, follow the prompt to discard them before writing.
5. Open **Collectibles**, **Tickets**, **Travel Partners**, **Unlock Songs** or **Rating & Scores**. A successful `UpsertUserAll` request logs you out automatically. Manual logout takes 2 seconds.

## Card login

In **Settings → Server and transport encryption**, enter the AimeDB TCP server as `host:port` and its 16-byte UTF-8 key. Both fields start blank. Use only a trusted server and your own card. The card client also uses `placeId`, `title_id` and `KeyChipID` from Settings. Use the 11–12 character cabinet ID and the title ID for your server.

On Android, enable NFC, open a card dialog and tap **Scan NFC card**. Hold the card against the phone. You can test detection without configuring a server. Scanning does not submit a login.

- **Banapass (AccountEx):** Scan a compatible NFC-A card and compare the serial with the four-byte UID shown in MIFARE Classic Tool. You can also enter the UID in reader order, with or without spaces. Enter the printed 20-digit access code and confirm **Log in**. Scanning a different serial clears the previous code. No card dump or keys are needed for this form.
- **Aime (AccountS):** Android can detect FeliCa cards, including FeliCa-based Banapass cards. Login requires a fresh 88-byte AccountS request body from a compatible reader as 176 hexadecimal digits, without the packet header or padding. The phone scan alone cannot supply this data.
- **Aime (MIFARE):** Open **Aime (AccountS)** and turn on **Use MIFARE card**. Enter the access code and serial as for Banapass.

**Android Banapass shortcut:** On a private phone, scan your card, enter the printed code and check **Remember this card** before logging in. After a successful login or preview, open Banapass and choose **Scan to log in** on subsequent visits. Select **Preview mode** before scanning for a read-only preview. A matching scan submits immediately. The reader is only active during the scan prompt.

One shortcut is stored at a time. It matches the scanned UID, current account and connection settings. **Forget card shortcut** removes the matching fingerprint. It does not clear the account settings. A UID can be copied, so keep your phone locked when unattended.

All three methods support **Preview mode**. Card lookup requires a compatible game server that accepts access-code login. The raw reader data and serial are not saved. The app stores the access code and connection settings locally, and exported settings include the server key. Treat these files and clipboard contents as sensitive.

References: [Kou](https://git.fragrance.moe/Fragrance/Kou) documents MIFARE AiME support. [Arcade Docs](https://sega.bsnk.me/allnet/aimedb/accounts/) describes AccountS. Ichino's Banapass and FeliCa login flows remain unverified against a live server.

## License and credits

- Ichino is free and open source under GPL-3.0. See `LICENSE` in the project root for the full terms.
- Player icons and song aliases come from LXNS. The respective creators and LXNS retain their rights.
- The interface uses Flutter. Some implementation ideas come from other open-source projects. Their respective licenses apply.

## Configuration compatibility

- Import and export settings from the Settings page. Ichino can automatically migrate version 1.0 settings.
- Connection fields are blank on first launch.

## Project structure

```
lib/                          Application source (screens, state, services, models, themes)
assets/                       Offline data and fonts
tool/                         Resource generation scripts
test/                         Automated tests
.github/workflows/            GitHub Actions builds and releases
```

## Build

```powershell
flutter pub get
flutter test
flutter build windows --release
flutter build macos --release    # Requires macOS and Xcode
flutter build linux --release    # Requires the Linux GTK toolchain
flutter build apk --release      # Requires the Android SDK
flutter build ios --release --no-codesign   # Requires macOS and Xcode
```

Windows executable: `build\windows\x64\runner\Release\ichino.exe`

Distribution archive: `dist\Ichino-2.0.0-windows-x64.zip`

Source archive: `dist\Ichino-2.0.0-source.zip`

### GitHub Actions

The workflow is defined in [.github/workflows/build.yml](.github/workflows/build.yml).

- Pushes to `main` or `master`, pull requests and manual `workflow_dispatch` runs trigger `flutter analyze`, `flutter test` and release builds for Android, Windows and Linux. The workflow uploads the builds as artifacts.
- Pushing a `v*` tag creates a GitHub Release after all builds pass, with these files attached:
  - `ichino-android.apk`
  - `ichino-windows-x64.zip`
  - `ichino-linux-x64.tar.gz`
- Android, Windows and Linux release builds lack production signing. Configure signing secrets for each platform before public distribution.
