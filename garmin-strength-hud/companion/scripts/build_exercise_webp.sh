#!/usr/bin/env bash
# Compiles 2 keyframes (Start, Peak) OR 3 keyframes (Start, Mid, Peak) into a crisp 512x512 looping animated WebP.
# Automatically uses ffmpeg+img2webp if installed, or falls back to Python Pillow (~/.local/venv-media/bin/python or python3).
# Usage (3-frame): ./build_exercise_webp.sh <exercise_id> <frame1> <frame2> <frame3> [hold_ms] [mid_ms]
# Usage (2-frame): ./build_exercise_webp.sh <exercise_id> <frame1> <frame3> [hold_ms]
set -euo pipefail

EX_ID="$1"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
FRAMES_DIR="$ROOT_DIR/assets/frames"
OUT_DIR="$ROOT_DIR/web/public/media/exercises"
TMP_DIR="/tmp/strengthhud_webp_${EX_ID}"

mkdir -p "$FRAMES_DIR" "$OUT_DIR" "$TMP_DIR"

THREE_FRAME=0
if [ "$#" -ge 4 ] && [ -f "$4" ]; then
  THREE_FRAME=1
  F1="$2"
  F2="$3"
  F3="$4"
  HOLD_MS="${5:-650}"
  MID_MS="${6:-240}"
  [ ! "$F1" -ef "$FRAMES_DIR/${EX_ID}_1.jpg" ] && cp "$F1" "$FRAMES_DIR/${EX_ID}_1.jpg"
  [ ! "$F2" -ef "$FRAMES_DIR/${EX_ID}_2.jpg" ] && cp "$F2" "$FRAMES_DIR/${EX_ID}_2.jpg"
  [ ! "$F3" -ef "$FRAMES_DIR/${EX_ID}_3.jpg" ] && cp "$F3" "$FRAMES_DIR/${EX_ID}_3.jpg"
else
  F1="$2"
  F3="$3"
  HOLD_MS="${4:-850}"
  [ ! "$F1" -ef "$FRAMES_DIR/${EX_ID}_1.jpg" ] && cp "$F1" "$FRAMES_DIR/${EX_ID}_1.jpg"
  [ ! "$F3" -ef "$FRAMES_DIR/${EX_ID}_3.jpg" ] && cp "$F3" "$FRAMES_DIR/${EX_ID}_3.jpg"
fi

if command -v ffmpeg >/dev/null 2>&1 && command -v img2webp >/dev/null 2>&1; then
  if [ "$THREE_FRAME" -eq 1 ]; then
    ffmpeg -y -hide_banner -loglevel error -i "$F1" -vf scale=512:512:flags=lanczos "$TMP_DIR/1.png"
    ffmpeg -y -hide_banner -loglevel error -i "$F2" -vf scale=512:512:flags=lanczos "$TMP_DIR/2.png"
    ffmpeg -y -hide_banner -loglevel error -i "$F3" -vf scale=512:512:flags=lanczos "$TMP_DIR/3.png"
    img2webp -loop 0 -lossy -q 82 -m 6 \
      -d "$HOLD_MS" "$TMP_DIR/1.png" \
      -d "$MID_MS"  "$TMP_DIR/2.png" \
      -d "$HOLD_MS" "$TMP_DIR/3.png" \
      -d "$MID_MS"  "$TMP_DIR/2.png" \
      -o "$OUT_DIR/${EX_ID}.webp"
  else
    ffmpeg -y -hide_banner -loglevel error -i "$F1" -vf scale=512:512:flags=lanczos "$TMP_DIR/1.png"
    ffmpeg -y -hide_banner -loglevel error -i "$F3" -vf scale=512:512:flags=lanczos "$TMP_DIR/3.png"
    img2webp -loop 0 -lossy -q 82 -m 6 \
      -d "$HOLD_MS" "$TMP_DIR/1.png" \
      -d "$HOLD_MS" "$TMP_DIR/3.png" \
      -o "$OUT_DIR/${EX_ID}.webp"
  fi
else
  PY_BIN="$HOME/.local/venv-media/bin/python"
  [ -x "$PY_BIN" ] || PY_BIN="$(command -v python3)"
  if [ "$THREE_FRAME" -eq 1 ]; then
    "$PY_BIN" - "$F1" "$F2" "$F3" "$HOLD_MS" "$MID_MS" "$OUT_DIR/${EX_ID}.webp" <<'PY'
import sys
from PIL import Image
f1, f2, f3, hold, mid, out = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), int(sys.argv[5]), sys.argv[6]
i1 = Image.open(f1).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
i2 = Image.open(f2).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
i3 = Image.open(f3).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
i1.save(out, format="WEBP", save_all=True, append_images=[i2, i3, i2], duration=[hold, mid, hold, mid], loop=0, quality=82, method=6)
PY
  else
    "$PY_BIN" - "$F1" "$F3" "$HOLD_MS" "$OUT_DIR/${EX_ID}.webp" <<'PY'
import sys
from PIL import Image
f1, f3, hold, out = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
i1 = Image.open(f1).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
i3 = Image.open(f3).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
i1.save(out, format="WEBP", save_all=True, append_images=[i3], duration=[hold, hold], loop=0, quality=82, method=6)
PY
  fi
fi

rm -rf "$TMP_DIR"
ls -lh "$OUT_DIR/${EX_ID}.webp"
