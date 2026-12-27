#!/usr/bin/env bash
# Syncs all generated animated WebP exercise assets from the Web source of truth
# into the iOS and Android companion app bundles.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SRC_DIR="$ROOT_DIR/web/public/media/exercises"
IOS_DIR="$ROOT_DIR/ios/StrengthHudCompanion/Resources/ExerciseMedia"
ANDROID_DIR="$ROOT_DIR/android/app/src/main/assets/exercises"

mkdir -p "$IOS_DIR" "$ANDROID_DIR"

COUNT=0
for f in "$SRC_DIR"/*.webp; do
  [ -e "$f" ] || continue
  cp "$f" "$IOS_DIR/"
  cp "$f" "$ANDROID_DIR/"
  COUNT=$((COUNT + 1))
done

TOTAL_SIZE="$(du -sh "$SRC_DIR" | awk '{print $1}')"
echo "Synced $COUNT exercise WebP animations ($TOTAL_SIZE) -> iOS & Android bundles."
