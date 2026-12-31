#!/usr/bin/env bash
set -euo pipefail

# DiceLock Automated Test, Export & Packaging Script (Windows x86_64 & Linux x86_64)
# Usage: ./scripts/build_release.sh [version]

VERSION="${1:-1.0.0}"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_WIN="$PROJECT_DIR/builds/windows"
BUILD_LIN="$PROJECT_DIR/builds/linux"
DIST_DIR="$PROJECT_DIR/dist"

echo "=== DiceLock Release Builder v$VERSION ==="
echo "Project: $PROJECT_DIR"

echo ""
echo "[1/4] Running all 5 headless QA & security test suites..."
for test_script in \
  res://tests/test_crypto_and_generator.gd \
  res://tests/test_tray_sync.gd \
  res://tests/test_phase3_ui.gd \
  res://tests/test_phase4_audio_polish.gd \
  res://tests/test_phase4b_pro_features.gd; do
  echo "  -> $test_script"
  godot --headless --path "$PROJECT_DIR" --script "$test_script"
done

echo ""
echo "[2/4] Preparing build & dist directories..."
rm -rf "$BUILD_WIN" "$BUILD_LIN" "$DIST_DIR"
mkdir -p "$BUILD_WIN" "$BUILD_LIN" "$DIST_DIR"

echo ""
echo "[3/4] Exporting Windows x86_64 & Linux x86_64 release builds..."
echo "  (Note: requires Godot 4.8 export templates installed via Editor -> Manage Export Templates)"
godot --headless --path "$PROJECT_DIR" --export-release "Windows Desktop" "$BUILD_WIN/DiceLock.exe"
godot --headless --path "$PROJECT_DIR" --export-release "Linux" "$BUILD_LIN/DiceLock.x86_64"
chmod +x "$BUILD_LIN/DiceLock.x86_64"

echo ""
echo "[4/4] Packaging archives & generating SHA-256 checksums..."
cp "$PROJECT_DIR/LICENSE" "$BUILD_WIN/"
cp "$PROJECT_DIR/LICENSE" "$BUILD_LIN/"
cp "$PROJECT_DIR/data/wordlists/LICENSE_EFF_CC_BY.txt" "$BUILD_WIN/"
cp "$PROJECT_DIR/data/wordlists/LICENSE_EFF_CC_BY.txt" "$BUILD_LIN/"

(cd "$BUILD_WIN" && zip -q -r "$DIST_DIR/DiceLock-v${VERSION}-windows-x86_64.zip" .)
(cd "$BUILD_LIN" && tar -czf "$DIST_DIR/DiceLock-v${VERSION}-linux-x86_64.tar.gz" .)

(cd "$DIST_DIR" && shasum -a 256 DiceLock-v${VERSION}-* > SHA256SUMS.txt)

echo ""
echo "=== Release Artifacts Ready ==="
ls -lh "$DIST_DIR"
echo ""
cat "$DIST_DIR/SHA256SUMS.txt"
