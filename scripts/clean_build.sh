#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"

rm -rf \
  "$BUILD_DIR/archive" \
  "$BUILD_DIR/DerivedData" \
  "$BUILD_DIR/TestDerivedData" \
  "$BUILD_DIR/export" \
  "$BUILD_DIR/dmg"

if [[ "${1:-}" == "--all" ]]; then
  rm -f "$BUILD_DIR"/iPaste-*.dmg "$BUILD_DIR"/iPaste.dmg
  rmdir "$BUILD_DIR" 2>/dev/null || true
  echo "已清理全部构建缓存和 DMG。"
else
  echo "已清理构建缓存，已保留 build/ 下的 DMG。"
fi
