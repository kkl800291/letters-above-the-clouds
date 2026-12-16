#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${1:-$ROOT_DIR/build}"
GODOT_BIN="${GODOT_BIN:-godot}"

mkdir -p "$OUT_DIR/macos" "$OUT_DIR/windows"

echo "[export] Ensuring Godot import cache is up to date..."
"$GODOT_BIN" --headless --path "$ROOT_DIR" --import

echo "[export] Exporting macOS (.app)..."
rm -rf "$OUT_DIR/macos/CloudMail.app" "$OUT_DIR/CloudMail-macOS.zip"
"$GODOT_BIN" --headless --path "$ROOT_DIR" --export-release "macOS" "$OUT_DIR/macos/CloudMail.app"

echo "[export] Packaging macOS zip..."
ditto -c -k --sequesterRsrc --keepParent "$OUT_DIR/macos/CloudMail.app" "$OUT_DIR/CloudMail-macOS.zip"

echo "[export] Exporting Windows Desktop (.exe)..."
rm -rf "$OUT_DIR/windows/CloudMail.exe" "$OUT_DIR/windows/CloudMail.pck" "$OUT_DIR/CloudMail-Windows-x64.zip"
"$GODOT_BIN" --headless --path "$ROOT_DIR" --export-release "Windows Desktop" "$OUT_DIR/windows/CloudMail.exe"

echo "[export] Packaging Windows zip..."
(cd "$OUT_DIR/windows" && zip -q -r "$OUT_DIR/CloudMail-Windows-x64.zip" .)

echo "[export] Done:"
ls -lh "$OUT_DIR/CloudMail-macOS.zip" "$OUT_DIR/CloudMail-Windows-x64.zip"
du -sh "$OUT_DIR/macos/CloudMail.app" "$OUT_DIR/windows/CloudMail.exe"
