#!/usr/bin/env bash
# Runs one scheduled batch of Strength HUD Style A exercise animations via Antigravity CLI (`agy`)
# Safe for crontab: uses flock to prevent overlaps, skips automatically at 102/102, logs progress.
set -euo pipefail

export PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"
# Force agy headless credential store (~/.config/antigravity) under cron (no desktop keyring)
export SSH_CONNECTION="${SSH_CONNECTION:-127.0.0.1 0 127.0.0.1 22}"
REPO_DIR="$HOME/projects/home"
SCRIPTS_DIR="$REPO_DIR/garmin-strength-hud/companion/scripts"
OUT_DIR="$REPO_DIR/garmin-strength-hud/companion/web/public/media/exercises"
LOG_FILE="$HOME/strength-hud-progress.log"
LOCK_FILE="/tmp/strengthhud_gen.lock"

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "[$(date -Is)] Previous batch still running; skipping." >> "$LOG_FILE"
  exit 0
fi

DONE_COUNT=$(find "$OUT_DIR" -maxdepth 1 -name '*.webp' | wc -l | tr -d ' ')
if [ "$DONE_COUNT" -ge 102 ]; then
  echo "[$(date -Is)] ALL 102/102 exercise animations complete! Nothing left to generate." >> "$LOG_FILE"
  exit 0
fi

echo "" >> "$LOG_FILE"
echo "================================================================" >> "$LOG_FILE"
echo "[$(date -Is)] Starting scheduled Strength HUD batch ($DONE_COUNT / 102 done)..." >> "$LOG_FILE"

cd "$REPO_DIR"

PROMPT="Read garmin-strength-hud/companion/scripts/HANDOFF_CONTEXT.md for full project context.
Run run_workflow using ScriptPath=\"$SCRIPTS_DIR/run_batch.py\" with Args={\"groups\": [\"chest\", \"back\", \"shoulders\", \"arms\", \"legs\", \"core\", \"full_body\"], \"concurrency\": 2}.
Wait for the workflow to finish. Then run bash garmin-strength-hud/companion/scripts/sync_exercise_media.sh and bash garmin-strength-hud/companion/scripts/progress_status.sh.
Print a concise Russian progress report: how many out of 102 are done, how many remain, what was added in this run, and whether HTTP 429 quota was hit."

agy --mode auto --dangerously-skip-permissions --print-timeout 30m -p "$PROMPT" >> "$LOG_FILE" 2>&1 || true

bash "$SCRIPTS_DIR/sync_exercise_media.sh" >> "$LOG_FILE" 2>&1 || true
bash "$SCRIPTS_DIR/progress_status.sh" >> "$LOG_FILE" 2>&1 || true
echo "[$(date -Is)] Batch run finished." >> "$LOG_FILE"
