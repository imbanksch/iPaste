# iPaste

[English](README.md) | 简体中文

iPaste 是一款本地优先的 macOS 剪贴板历史记录工具，使用 Swift、SwiftUI 和 AppKit 构建。

它常驻 macOS 菜单栏，将剪贴历史保存在本机磁盘，不包含云同步、遥测统计、自动更新、数据分析或网络请求逻辑。

## 功能

- 菜单栏剪贴历史面板
- 支持文本、图片、文件/文件夹路径记录
- 支持搜索、复制、粘贴、置顶、删除和详情查看
- 支持自定义全局快捷键
- 重复内容刷新到顶部，避免重复刷屏
- 本地 SQLite 存储
- 可选 AES-GCM 本地加密，密钥保存在 Keychain
- 本地 JSON/TXT 导入导出
- 本地 DMG 打包脚本

## 隐私模型

iPaste 设计为离线本地工具。

- 剪贴内容只保存在本机。
- 默认数据路径：`~/Library/Application Support/剪贴板记录工具/`
- 应用不会上传剪贴数据。
- 应用不包含分析、遥测、云同步或远程自动更新。
- JSON/TXT 导出文件是本地明文文件，请妥善保管。

你可以检查代码中是否存在 `URLSession` 等网络 API 来验证这一点。

## 权限

基础剪贴历史功能不需要网络权限。

自动粘贴功能需要 macOS 辅助功能权限，因为 iPaste 需要向目标 App 发送 `Cmd+V`：

1. 打开系统设置。
2. 进入“隐私与安全性”。
3. 打开“辅助功能”。
4. 启用 iPaste。
5. 如果列表里没有 iPaste，请手动添加 `iPaste.app`。

如果没有开启辅助功能权限，iPaste 会降级为只复制到剪贴板。

## 构建要求

- macOS 14 或更高版本
- Xcode 26.5 或兼容 macOS SDK 的 Xcode
- Xcode Command Line Tools

如果还没有同意 Xcode License，先运行：

```bash
sudo xcodebuild -license
```

## 构建

构建并生成通用架构 DMG：

```bash
./scripts/build_dmg.sh
```

脚本会读取 `VERSION` 文件，并生成：

- `build/iPaste-<version>.dmg`
- `build/iPaste-latest.dmg`

临时覆盖版本号：

```bash
VERSION=1.1.1 ./scripts/build_dmg.sh
```

清理构建缓存：

```bash
./scripts/clean_build.sh
```

清理全部构建产物，包括 DMG：

```bash
./scripts/clean_build.sh --all
```

检查构建环境：

```bash
./scripts/doctor.sh
```

## 从 DMG 安装

打开生成的 DMG，将 `iPaste.app` 拖到 DMG 窗口里的 `Applications` 快捷方式。

不要把 `.dmg` 文件本身拖进“应用程序”。

由于应用是本地签名且未 notarize，macOS 可能提示“来自身份不明开发者”。可以这样打开：

1. 右键点击 `iPaste.app`。
2. 选择“打开”。
3. 在系统弹窗里再次确认“打开”。

## 开发

运行 Debug 构建：

```bash
xcodebuild -project iPaste.xcodeproj -scheme iPaste -configuration Debug -derivedDataPath build/DerivedData CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- build
```

运行测试：

```bash
xcodebuild test -project iPaste.xcodeproj -scheme iPaste -configuration Debug -derivedDataPath build/TestDerivedData CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=-
```

## 项目结构

- `iPaste/AppDelegate.swift`：菜单栏生命周期、面板、设置窗口、快捷键
- `iPaste/Services/PasteboardMonitor.swift`：剪贴板监听和过滤
- `iPaste/Services/ClipboardStore.swift`：SQLite 持久化
- `iPaste/Services/PasteboardWriter.swift`：复制和自动粘贴
- `iPaste/Services/EncryptionService.swift`：AES-GCM 本地加密和 Keychain 密钥
- `iPaste/Services/ShortcutManager.swift`：Carbon 全局快捷键
- `iPaste/Views/`：SwiftUI 菜单面板和设置界面
- `scripts/`：打包、清理和环境检测脚本
- `docs/`：用户文档

## 许可证

本项目采用源码可用许可证。个人、教育、研究及其他非商业用途可免费使用；商业使用必须事先获得作者书面许可。详见 [`LICENSE`](LICENSE) 和中文说明 [`LICENSE.zh-CN.md`](LICENSE.zh-CN.md)。
