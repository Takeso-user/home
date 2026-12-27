#!/usr/bin/env bash
# Prints exact Strength HUD exercise animation generation progress (overall & per muscle group)
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
python3 - "$ROOT_DIR" <<'PY'
import json, sys
from pathlib import Path

root = Path(sys.argv[1])
briefs = json.loads((root / "scripts" / "exercise_briefs.json").read_text(encoding="utf-8"))
out_dir = root / "web" / "public" / "media" / "exercises"
frames_dir = root / "assets" / "frames"

# Add the 3 initial pilot exercises that are not in briefs (already completed)
pilot_groups = {
    "chest": ["bench_press"],
    "back": ["seated_row"],
    "legs": ["barbell_squat"],
}

total_all = 0
total_done = 0
partial_list = []

print("=== Strength HUD Exercise Animations Progress ===")
for grp, items in briefs.items():
    ids = pilot_groups.get(grp, []) + [e["id"] for e in items]
    done = [i for i in ids if (out_dir / f"{i}.webp").exists()]
    part = [i for i in ids if i not in done and (frames_dir / f"{i}_1.jpg").exists()]
    partial_list.extend(part)
    total_all += len(ids)
    total_done += len(done)
    pct = (len(done) / len(ids) * 100) if ids else 0
    extra = f"  (+{len(part)} Frame1 saved: {', '.join(part)})" if part else ""
    print(f"  {grp:10s}: {len(done):2d} / {len(ids):2d} ({pct:5.1f}%){extra}")

rem = total_all - total_done
pct_all = (total_done / total_all * 100) if total_all else 0
print("-" * 52)
print(f"TOTAL DONE: {total_done} / {total_all} ({pct_all:.1f}%) | REMAINING: {rem}")
if partial_list:
    print(f"SAVED FRAME 1 READY FOR 1-CALL FINISH: {', '.join(partial_list)}")
PY
