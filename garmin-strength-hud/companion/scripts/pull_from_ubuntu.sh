#!/usr/bin/env bash
# Pulls newly generated v2 (6-frame locked-scale) WebP animations, 2x2 sprites, and QA sheets
# from the 24/7 Ubuntu server back to this Mac and syncs them into Web, iOS, and Android bundles.
set -euo pipefail

HOST="${1:-ha-homeassistant-server}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

mkdir -p "$ROOT_DIR/assets/sprites" "$ROOT_DIR/assets/qa"

echo "Pulling v2 WebP animations, sprites & QA sheets from $HOST..."
rsync -az --stats \
  "$HOST:~/projects/home/garmin-strength-hud/companion/web/public/media/exercises/" \
  "$ROOT_DIR/web/public/media/exercises/"

rsync -az \
  "$HOST:~/projects/home/garmin-strength-hud/companion/assets/sprites/" \
  "$ROOT_DIR/assets/sprites/"

rsync -az \
  "$HOST:~/projects/home/garmin-strength-hud/companion/assets/qa/" \
  "$ROOT_DIR/assets/qa/"

bash "$ROOT_DIR/scripts/sync_exercise_media.sh"
bash "$ROOT_DIR/scripts/progress_status.sh"
