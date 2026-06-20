#!/bin/bash
# 渲染应用图标并生成 Resources/AppIcon.icns。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
MASTER="$TMP/icon_1024.png"

echo "▸ 渲染图标…"
swift "$ROOT/scripts/gen_icon.swift" "$MASTER"

echo "▸ 生成 iconset…"
SET="$TMP/AppIcon.iconset"
mkdir -p "$SET"
for spec in "16:16x16" "32:16x16@2x" "32:32x32" "64:32x32@2x" \
            "128:128x128" "256:128x128@2x" "256:256x256" "512:256x256@2x" \
            "512:512x512" "1024:512x512@2x"; do
    px="${spec%%:*}"; name="${spec##*:}"
    sips -z "$px" "$px" "$MASTER" --out "$SET/icon_${name}.png" >/dev/null
done

echo "▸ 打包 icns…"
mkdir -p "$ROOT/Resources"
iconutil -c icns "$SET" -o "$ROOT/Resources/AppIcon.icns"
rm -rf "$TMP"
echo "✓ 已生成 Resources/AppIcon.icns"
