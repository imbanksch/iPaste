# iPaste

English | [简体中文](README.zh-CN.md)

iPaste is a local-first macOS clipboard history tool built with Swift, SwiftUI, and AppKit.

It runs from the macOS menu bar, stores clipboard history on the local disk, and does not include cloud sync, telemetry, automatic updates, analytics, or network request logic.

## Features

- Menu bar clipboard history panel
- Text, image, and file/folder path records
- Search, copy, paste, pin, delete, and detail view
- Custom global shortcuts
- Duplicate refresh instead of duplicate spam
- Local SQLite storage
- Optional local AES-GCM encryption with a Keychain-stored key
- JSON/TXT local import and export
- DMG packaging script for local distribution

## Privacy Model

iPaste is designed to work offline.

- Clipboard content is stored only on the local machine.
- Default data path: `~/Library/Application Support/剪贴板记录工具/`
- The app does not upload clipboard data.
- The app does not use analytics or telemetry.
- The app does not implement cloud sync or remote auto-update.
- JSON/TXT exports are plain local files. Store exported backups carefully.

You can inspect this policy in code by checking that the project does not use network APIs such as `URLSession`.

## Permissions

Basic clipboard history does not require network access.

Automatic paste uses macOS Accessibility permission because it sends `Cmd+V` to the target app:

1. Open System Settings.
2. Go to Privacy & Security.
3. Open Accessibility.
4. Enable iPaste.
5. If iPaste is not listed, add `iPaste.app` manually.

If Accessibility permission is not enabled, iPaste falls back to copying the selected item to the clipboard.

## Build Requirements

- macOS 14 or newer
- Xcode 26.5 or compatible Xcode with macOS SDK
- Xcode Command Line Tools

If Xcode has not been accepted yet, run:

```bash
sudo xcodebuild -license
```

## Build

Build and create a universal DMG:

```bash
./scripts/build_dmg.sh
```

The script reads the version from `VERSION` and creates:

- `build/iPaste-<version>.dmg`
- `build/iPaste-latest.dmg`

Override the version for one build:

```bash
VERSION=1.1.1 ./scripts/build_dmg.sh
```

Clean build caches:

```bash
./scripts/clean_build.sh
```

Clean all build outputs, including DMG files:

```bash
./scripts/clean_build.sh --all
```

Run environment checks:

```bash
./scripts/doctor.sh
```

## Install From DMG

Open the generated DMG and drag `iPaste.app` to the `Applications` shortcut inside the DMG window.

Do not drag the `.dmg` file itself into Applications.

Because the app is locally signed and not notarized, macOS may show an unidentified developer warning. Open it with:

1. Right-click `iPaste.app`.
2. Choose Open.
3. Confirm Open in the system dialog.

## Development

Run a debug build:

```bash
xcodebuild -project iPaste.xcodeproj -scheme iPaste -configuration Debug -derivedDataPath build/DerivedData CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- build
```

Run tests:

```bash
xcodebuild test -project iPaste.xcodeproj -scheme iPaste -configuration Debug -derivedDataPath build/TestDerivedData CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=-
```

## Project Structure

- `iPaste/AppDelegate.swift`: menu bar app lifecycle, panel, settings window, shortcuts
- `iPaste/Services/PasteboardMonitor.swift`: clipboard monitoring and filtering
- `iPaste/Services/ClipboardStore.swift`: SQLite persistence
- `iPaste/Services/PasteboardWriter.swift`: copy and automatic paste
- `iPaste/Services/EncryptionService.swift`: local AES-GCM and Keychain key storage
- `iPaste/Services/ShortcutManager.swift`: Carbon global hotkeys
- `iPaste/Views/`: SwiftUI menu panel and settings UI
- `scripts/`: packaging, cleanup, and doctor scripts
- `docs/`: user-facing documentation

## License

This project is source-available. Personal, educational, research, and other non-commercial use is free. Commercial use requires prior written permission from the author. See `LICENSE` and the Chinese reference translation `LICENSE.zh-CN.md`.
