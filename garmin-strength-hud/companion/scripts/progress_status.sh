#!/usr/bin/env bash
# Prints exact Strength HUD v2 (6-frame 2x2 sprite) animation generation progress overall & per group
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
python3 - "$ROOT_DIR" <<'PY'
import json, sys
from pathlib import Path

root = Path(sys.argv[1])
briefs = json.loads((root / "scripts" / "exercise_briefs.json").read_text(encoding="utf-8"))
sprites_dir = root / "assets" / "sprites"
out_dir = root / "web" / "public" / "media" / "exercises"

total_all = 0
total_v2 = 0
total_legacy = 0

print("=== Strength HUD v2 (6-Frame Locked-Scale) Animations Progress ===")
for grp, items in briefs.items():
    ids = [e["id"] for e in items]
    v2_done = [i for i in ids if (sprites_dir / f"{i}_2x2.png").exists() and (out_dir / f"{i}.webp").exists()]
    legacy = [i for i in ids if i not in v2_done and (out_dir / f"{i}.webp").exists()]
    total_all += len(ids)
    total_v2 += len(v2_done)
    total_legacy += len(legacy)
    pct = (len(v2_done) / len(ids) * 100) if ids else 0
    extra = f"  (+{len(legacy)} legacy 2f pending upgrade)" if legacy else ""
    print(f"  {grp:10s}: {len(v2_done):2d} / {len(ids):2d} ({pct:5.1f}%){extra}")

rem = total_all - total_v2
pct_all = (total_v2 / total_all * 100) if total_all else 0
print("-" * 62)
print(f"TOTAL V2 (6-FRAME): {total_v2} / {total_all} ({pct_all:.1f}%) | REMAINING: {rem} (incl. {total_legacy} legacy upgrades)")
PY
