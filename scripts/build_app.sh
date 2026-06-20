#!/bin/bash
# 把 SwiftPM 可执行文件打包成可运行的 macOS .app（菜单栏应用）。
# 用法：./scripts/build_app.sh [debug|release]
# 可选环境变量：
#   MEOWTYPE_SIGN_IDENTITY：自签名 codesign 身份（默认 MeowType Self-Signed）
#   MEOWTYPE_SIGN_KEYCHAIN：签名 keychain 路径
#   MEOWTYPE_KEYCHAIN_PASSWORD：签名 keychain 解锁密码（未设则交互输入）
set -euo pipefail

CONFIG="${1:-release}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="喵记 MeowType"
BUNDLE="$ROOT/build/$APP_NAME.app"

echo "▸ 编译（${CONFIG}）…"
cd "$ROOT"
swift build -c "$CONFIG"

BIN="$(swift build -c "$CONFIG" --show-bin-path)/MeowType"

echo "▸ 组装 .app …"
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
cp "$BIN" "$BUNDLE/Contents/MacOS/MeowType"
cp "$ROOT/Resources/Info.plist" "$BUNDLE/Contents/Info.plist"

# 应用图标（缺失时先生成）
[ -f "$ROOT/Resources/AppIcon.icns" ] || "$ROOT/scripts/gen_icon.sh"
cp "$ROOT/Resources/AppIcon.icns" "$BUNDLE/Contents/Resources/AppIcon.icns"

# 优先用稳定的自签名证书：TCC 按「签名身份」记授权，重新编译（cdhash 变）也不失效。
# 没有证书时回退到 ad-hoc（每次编译都需重新授权）。
SIGN_KEYCHAIN="${MEOWTYPE_SIGN_KEYCHAIN:-$HOME/Library/Keychains/meowtype-signing.keychain-db}"
SIGN_ID="${MEOWTYPE_SIGN_IDENTITY:-MeowType Self-Signed}"
KEYCHAIN_PASSWORD="${MEOWTYPE_KEYCHAIN_PASSWORD:-}"   # 从环境变量读，避免把密码写进仓库
if security find-identity -p codesigning "$SIGN_KEYCHAIN" 2>/dev/null | grep -q "$SIGN_ID"; then
    echo "▸ 用稳定自签名证书签名（授权可跨重新编译保持）…"
    if [ -n "$KEYCHAIN_PASSWORD" ]; then
        security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$SIGN_KEYCHAIN" 2>/dev/null || true
    else
        security unlock-keychain "$SIGN_KEYCHAIN" 2>/dev/null || true   # 未提供密码：交互式输入
    fi
    SIGN=(--sign "$SIGN_ID" --keychain "$SIGN_KEYCHAIN")
else
    echo "▸ Ad-hoc 签名（未找到证书；每次编译需重新授权）…"
    SIGN=(--sign -)
fi
codesign --force "${SIGN[@]}" --identifier com.meowtype.app "$BUNDLE/Contents/MacOS/MeowType"
codesign --force "${SIGN[@]}" --identifier com.meowtype.app "$BUNDLE"

echo "✓ 已生成：$BUNDLE"
echo "  打开：open \"$BUNDLE\""
