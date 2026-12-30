#!/usr/bin/env bash
# Pulls newly generated WebP animations and keyframes from the 24/7 Ubuntu server back to this Mac
# and syncs them into Web, iOS, and Android bundles.
set -euo pipefail

HOST="${1:-takez0@192.168.1.37}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

echo "Pulling WebP animations & saved keyframes from $HOST..."
rsync -az --stats \
  "$HOST:~/projects/home/garmin-strength-hud/companion/web/public/media/exercises/" \
  "$ROOT_DIR/web/public/media/exercises/"

rsync -az \
  "$HOST:~/projects/home/garmin-strength-hud/companion/assets/frames/" \
  "$ROOT_DIR/assets/frames/"

bash "$ROOT_DIR/scripts/sync_exercise_media.sh"
bash "$ROOT_DIR/scripts/progress_status.sh"
