# Strength HUD — 24/7 Exercise Animation Generation Handoff Context

## Project Goal
Generate commercial-grade **Style A** looping animated WebP exercise demonstrations (512×512, ~20–45 KB each) for all **102 built-in exercises** in Strength HUD (`Web PWA + iOS SwiftUI + Android Jetpack Compose`).

UI integration, 102-exercise catalog, and native Front+Back Anatomical SVG/Canvas Muscle Maps are **100% complete and verified** on all 3 platforms (Web `npm test` 15/15, iOS `swift test` 10/10 + `xcodebuild`, Android `compileDebugKotlin` + `testDebugUnitTest`).

## Approved Art Direction (Style A)
- 1:1 square (`1024x1024` generated → `512x512` WebP)
- Solid dark slate background `#14181F`, thin muted floor line `#2A3342`
- Sleek minimalist 3D-matte cool-silver anatomical mannequin (`#CBD5E1`) in dark charcoal shorts (`#1E293B`)
- Primary target muscles highlighted in coral-red (`#FF4455`), secondary muscles in warm amber (`#FFAA00`)
- Dark gunmetal gym equipment (`#3B4759`) with bright cyan (`#00BBFF`) accents (plate rims, cables, bands)
- **2-keyframe Fitbod/WorkoutLabs cadence** (`Start ↔ Peak`, 850ms each, zero morphing artifacts, ~20–25 KB per WebP) — uses only **2 AI calls per exercise**, and salvages Frame 1 locally immediately if quota/503 interrupts!

## Files & Scripts
- `garmin-strength-hud/companion/scripts/exercise_briefs.json` — biomechanical pose specs for all 99 non-pilot exercises across 7 groups (`chest`, `back`, `shoulders`, `arms`, `legs`, `core`, `full_body`).
- `garmin-strength-hud/companion/scripts/run_batch.py` — idempotent `run_workflow` script (skips existing `.webp`, reuses saved `assets/frames/<id>_1.jpg`, builds WebPs, generates QA contact sheets, syncs iOS/Android bundles, stops cleanly on HTTP 429).
- `garmin-strength-hud/companion/scripts/build_exercise_webp.sh` — builds 512×512 animated WebP via `ffmpeg` + `img2webp`.
- `garmin-strength-hud/companion/scripts/sync_exercise_media.sh` — copies all `.webp` files from `web/public/media/exercises/` into iOS `Resources/ExerciseMedia/` and Android `assets/exercises/`.
- `garmin-strength-hud/companion/scripts/progress_status.sh` — prints exact `X / 102` progress overall and per muscle group.
- `garmin-strength-hud/companion/scripts/generate_exercises_api.mjs` — optional direct Gemini API generator if using `GEMINI_API_KEY`.

## Prompt to Start / Schedule in Antigravity CLI (`agy`) on Ubuntu Server
Start `agy` inside `tmux` (or with `agy remote-control start`) in the repo root and send:

```
/schedule каждые 6 часов (0 4,10,16,22 * * *, до 30 итераций) запускай run_workflow со скриптом garmin-strength-hud/companion/scripts/run_batch.py (Args: {"groups": ["chest","back","shoulders","arms","legs","core","full_body"], "concurrency": 2}). После каждого запуска проверяй QA-контакт-лист, запускай bash garmin-strength-hud/companion/scripts/sync_exercise_media.sh и bash garmin-strength-hud/companion/scripts/progress_status.sh, и пиши краткий отчёт: сколько анимаций завершено из 102, сколько осталось и какие упражнения добавились. Как только станет 102/102 — отмени расписание.
```
