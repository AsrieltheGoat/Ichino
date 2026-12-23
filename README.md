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
3. Return to **Overview**, select **Log in** and paste the decoded QR data:
   - Leave **Preview mode** unchecked to log in and sync immediately. Writes unlock after 60 seconds.
   - Check **Preview mode** to view only the player summary. From Overview, you can log in to the game server or exit preview.
4. If the account has unused regular tickets, follow the prompt to discard them before writing.
5. Open **Collectibles**, **Tickets**, **Travel Partners**, **Unlock Songs** or **Rating & Scores**. A successful `UpsertUserAll` request logs you out automatically. Manual logout takes 2 seconds.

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

- Pushes to `main` or `master`, pull requests and manual `workflow_dispatch` runs trigger `flutter analyze`, `flutter test` and release builds for all five platforms. The workflow uploads the builds as artifacts.
- Pushing a `v*` tag creates a GitHub Release after all builds pass, with these files attached:
  - `ichino-android.apk`
  - `ichino-windows-x64.zip`
  - `ichino-linux-x64.tar.gz`
  - `ichino-macos.zip`
  - `ichino-ios-unsigned.ipa`
- Android, Windows and Linux release builds lack production signing. The iOS build is unsigned. The macOS build lacks Developer ID signing and notarization. Configure signing secrets for each platform before public distribution.
