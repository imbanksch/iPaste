# Security Policy

English | [简体中文](SECURITY.zh-CN.md)

## Privacy and Data Handling

iPaste is designed as a local offline clipboard history app.

- Clipboard history is stored on the local disk.
- Default storage path: `~/Library/Application Support/剪贴板记录工具/`
- The app does not intentionally send clipboard data to remote services.
- The app does not include telemetry, analytics, cloud sync, or remote auto-update logic.
- JSON and TXT exports are plain local files and should be stored carefully.

## Local Encryption

Local AES-GCM encryption can be enabled in Settings.

When enabled, the encryption key is generated locally and stored in the user's macOS Keychain. Encryption protects stored data at rest, but the app can decrypt data while the user is logged in and iPaste is running.

## Permissions

Automatic paste requires macOS Accessibility permission because iPaste simulates `Cmd+V`.

Without Accessibility permission, iPaste falls back to copying the selected item to the clipboard.

## Reporting Issues

Please open a GitHub issue for security or privacy concerns.

Do not include private clipboard content, exported backups, local database files, or screenshots containing secrets in public issues.
