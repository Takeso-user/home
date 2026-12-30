# Strength HUD — 24/7 Exercise Animation Generation Handoff Context (v2 6-Frame Pipeline)

## Project Goal
Generate commercial-grade **Style A** looping **6-frame** animated WebP exercise demonstrations (`512x512`, ~50–85 KB each) for all **102 built-in exercises** in Strength HUD (`Web PWA + iOS SwiftUI + Android Jetpack Compose`).

## Approved Art Direction (Style A v2 — 2x2 Locked-Scale Sprite Sheet -> 6-Frame Ping-Pong)
- **Single 2K (`2048x2048`) 2x2 sprite sheet per exercise (ONLY 1 AI call per exercise!)** containing 4 sequential poses:
  - Top-Left: `0%` Start
  - Top-Right: `33%` Early Motion
  - Bottom-Left: `66%` Late Motion
  - Bottom-Right: `100%` Peak
- **Strict Static Camera & Scale Lock:** identical mannequin height, head diameter, limb proportions, barbell plate size, and floor line (`y=88%`) across all 4 quadrants — eliminates subject shrinking/zooming between poses!
- **Pure flat dark slate background `#14181F`**, thin muted floor line `#2A3342`, cool-silver matte anatomical mannequin `#CBD5E1` in charcoal shorts `#1E293B`, primary muscles coral-red `#FF4455`, secondary muscles warm amber `#FFAA00`, dark gunmetal equipment `#3B4759` with cyan `#00BBFF` accents.
- **Deterministic Post-Processing (`slice_sprite_webp.py`):** trims inner seams, locks bottom floor contact (`y_bottom`) across all 4 frames to exact median, verifies non-empty motion, and encodes a razor-sharp **6-frame ping-pong loop** (`[F1 480ms, F2 150ms, F3 150ms, F4 480ms, F3 150ms, F2 150ms]`, zero optical-flow blur or deformation!).

## Files & Scripts
- `garmin-strength-hud/companion/scripts/exercise_briefs.json` — biomechanical pose specs for all **102** exercises across 7 groups (`chest`, `back`, `shoulders`, `arms`, `legs`, `core`, `full_body`).
- `garmin-strength-hud/companion/scripts/run_batch.py` — idempotent v2 `run_workflow` script (skips exercises that already have `assets/sprites/<id>_2x2.png`, calls `image-generator` 1x per exercise, slices & floor-aligns via `slice_sprite_webp.py`, builds 4-panel QA sheets, syncs iOS/Android bundles, stops cleanly on HTTP 429).
- `garmin-strength-hud/companion/scripts/slice_sprite_webp.py` — pure Python + Pillow 2x2 sprite slicer, floor-lock aligner, and 6-frame WebP encoder.
- `garmin-strength-hud/companion/scripts/sync_exercise_media.sh` — copies all `.webp` files from `web/public/media/exercises/` into iOS `Resources/ExerciseMedia/` and Android `assets/exercises/`.
- `garmin-strength-hud/companion/scripts/progress_status.sh` — prints exact `X / 102` v2 6-frame progress overall and per muscle group.
- `garmin-strength-hud/companion/scripts/ubuntu_cron_batch.sh` — crontab runner (`0 4,10,16,22 * * *` UTC, protected by `flock`).
- `garmin-strength-hud/companion/scripts/pull_from_ubuntu.sh` — pulls new v2 WebPs, sprites & QA sheets from `ha-homeassistant-server` to Mac and syncs iOS/Android.
