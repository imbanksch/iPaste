#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
echo "== iPaste 环境检测 =="

echo
echo "1. Xcode"
if xcodebuild -version; then
  echo "Xcode 可用"
else
  echo "Xcode 不可用或 License 未同意。修复命令：sudo xcodebuild -license"
fi

echo
echo "2. 命令行工具路径"
if xcode-select -p; then
  echo "命令行工具路径正常"
else
  echo "修复命令：sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer"
fi

echo
echo "3. macOS SDK"
if xcrun --sdk macosx --show-sdk-version; then
  echo "SDK 可用"
else
  echo "修复命令：sudo xcodebuild -license && sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer"
fi

echo
echo "4. 工程文件"
test -f "$ROOT_DIR/iPaste.xcodeproj/project.pbxproj" && echo "工程文件存在" || echo "缺少 iPaste.xcodeproj/project.pbxproj"

echo
echo "5. 常见修复命令"
cat <<'EOF'
权限缺失：
  chmod +x scripts/build_dmg.sh scripts/doctor.sh scripts/generate_icon.swift scripts/clean_build.sh

架构不匹配：
  xcodebuild -project iPaste.xcodeproj -scheme iPaste -configuration Release ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build

命令行工具异常：
  sudo xcodebuild -license
  sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
  xcodebuild -runFirstLaunch
EOF
