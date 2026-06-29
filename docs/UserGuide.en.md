# iPaste User Guide

English | [简体中文](使用说明书.md)

iPaste is a local offline clipboard history tool. It does not make network requests, upload clipboard content, collect analytics, sync to cloud services, or perform remote automatic updates.

## Daily Use

1. Double-click `iPaste-<version>.dmg`.
2. In the installation window, drag `iPaste.app` to the `Applications` shortcut. Do not drag the `.dmg` file itself.
3. Launch iPaste from Applications. A clipboard icon will appear in the menu bar.
4. Copy text, images, files, or folder paths. iPaste will save local history records.
5. Click the menu bar icon to open the history panel.
6. Search records in the panel. Single-click an item to copy it. Double-click an item to copy and try automatic paste. You can also click the small paste icon on the right side of each row.
7. Right-click a record to pin, delete, view details, or open Settings.

## Duplicate Handling

If the same content is copied again within the configured duplicate window, iPaste does not create a new duplicate record. Instead, it refreshes the existing record time and moves it to the top of normal records. This is not permanent pinning; the next new copied item will appear above it.

## Shortcuts

- `Option Space`: open the clipboard history panel.
- `Shift Option V`: copy the latest record and automatically paste it.

You can customize shortcuts in Settings -> General -> Shortcuts by clicking Record. Changes take effect immediately. The two shortcuts cannot use the same key combination. If a shortcut is already occupied by macOS or another app, iPaste keeps the previous setting.

Automatic paste requires Accessibility permission. Without it, iPaste falls back to copying to the clipboard, and you can paste manually with `Cmd V`.

## Required System Permission

Automatic paste requires Accessibility permission:

1. Open System Settings.
2. Go to Privacy & Security.
3. Open Accessibility.
4. Enable iPaste.
5. If iPaste is not listed, add `iPaste.app` manually.

## Local Data

Default data path:

`~/Library/Application Support/剪贴板记录工具/`

Text, file paths, and image indexes are stored in a SQLite database. Original images and thumbnails are stored in a local image directory. AES local encryption is disabled by default to reduce Keychain prompts. You can enable it in Settings -> Data Management. When enabled, the key is stored only in the local Keychain.

Settings -> Data Management shows the number of saved local records and the current disk usage of the iPaste data directory. Automatic cleanup is enabled by default; when iPaste starts, it deletes normal records older than the retention period. If automatic cleanup is disabled, records are not deleted automatically, but you can still click Clean Expired Records manually. Pinned records are not removed by automatic cleanup.

## Backup

The Backup page in Settings can export JSON or TXT and import JSON. Exported files are plain local files by default. Store them only in trusted locations.
