#!/bin/sh
# Compile Mirage Launcher pour Windows depuis Linux, puis son installateur. Il faut Rust, cargo-xwin et nsis.
set -e
cd "$(dirname "$0")/.."
VERSION=$(grep -m1 '^version' src-tauri/Cargo.toml | cut -d'"' -f2)
(cd src-tauri && cargo xwin build --release --target x86_64-pc-windows-msvc)
EXE="$PWD/src-tauri/target/x86_64-pc-windows-msvc/release/mirage-launcher.exe"
mkdir -p dist
# Le moteur Mirage, s'il a été compilé (moteur/LISEZMOI.md) : MIRAGE_ENGINE=<suspect-native.exe modifié>.
ENGINE=""
[ -n "$MIRAGE_ENGINE" ] && [ -f "$MIRAGE_ENGINE" ] && ENGINE="-DENGINE=$MIRAGE_ENGINE"
(cd dist && makensis -V2 -DVERSION="$VERSION" -DEXE="$EXE" $ENGINE ../installer/mirage.nsi)
mv installer/Mirage-Launcher-Setup-"$VERSION".exe dist/ 2>/dev/null || true
sha256sum dist/Mirage-Launcher-Setup-"$VERSION".exe
