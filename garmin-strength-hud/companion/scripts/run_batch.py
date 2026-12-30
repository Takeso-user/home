import asyncio
import json
import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(WORKSPACES[0]) / "garmin-strength-hud" / "companion"
BRIEFS_PATH = ROOT / "scripts" / "exercise_briefs.json"
SLICE_SCRIPT = ROOT / "scripts" / "slice_sprite_webp.py"
SYNC_SCRIPT = ROOT / "scripts" / "sync_exercise_media.sh"
SPRITES_DIR = ROOT / "assets" / "sprites"
FRAMES_V2_DIR = ROOT / "assets" / "frames" / "v2"
OUT_DIR = ROOT / "web" / "public" / "media" / "exercises"
QA_DIR = ROOT / "assets" / "qa"

GROUPS = args.get("groups") or [args.get("group", "chest")]
CONCURRENCY = int(args.get("concurrency", 2))
ONLY_IDS = set(args.get("only_ids", []) or [])
FORCE = bool(args.get("force", False))

STYLE_HEADER = """STRICT ART DIRECTION (commercial fitness app Style A — Fitbod / MuscleWiki / Hevy Pro):
- Single 2K (2048x2048) 1:1 square 2x2 ANIMATION SPRITE SHEET containing 4 equal 1024x1024 quadrants (2 rows x 2 columns).
- Pure flat solid dark slate background: exact hex #14181F across the ENTIRE 2048x2048 canvas.
- ZERO grid lines, ZERO borders, ZERO boxes, ZERO frames, ZERO text, ZERO numbers, ZERO arrows, ZERO labels, ZERO watermarks anywhere on the image.
- Minimalist thin subtle horizontal floor line in muted slate (#2A3342) near the bottom of each quadrant (exact y = 88% down each quadrant).
- Subject: clean, sleek, minimalist athletic 3D-matte anatomical mannequin (faceless smooth sculpted head, realistic athletic human proportions, smooth cool-silver/light-slate matte body #CBD5E1 with subtle clean anatomical shading, wearing minimalist dark charcoal athletic shorts #1E293B).
- Equipment: sleek minimalist dark gunmetal (#3B4759) with crisp bright cyan (#00BBFF) accents (cable lines, barbell plate outer rings, dumbbell bands, grip accents).
- Style: crisp vector-inspired semi-3D technical fitness illustration, razor-sharp edges, soft studio rim lighting.

CRITICAL SCALE & STATIC CAMERA LOCK (HIGHEST PRIORITY):
- ALL 4 QUADRANTS MUST USE THE EXACT SAME FIXED STATIC ZOOMED-OUT CAMERA!
- The mannequin's head diameter, torso length, arm length, leg length, barbell plate circular diameter, and bench/machine size MUST BE 100% IDENTICAL IN PIXEL SIZE across all 4 quadrants.
- NEVER zoom in when the athlete bends, crouches, or lies low, and NEVER zoom out when standing upright: size all 4 quadrants to fit the tallest/widest pose comfortably with ~14% empty #14181F margin on all sides of every quadrant.
- Stationary floor line, anchored feet, bench, rack, or machine frame MUST sit at the EXACT SAME (x, y) position in every quadrant. ONLY articulated body joints and moving weights/cables move smoothly from Top-Left -> Top-Right -> Bottom-Left -> Bottom-Right."""

RESULT_SCHEMA = {
    "type": "object",
    "properties": {
        "sprite_sheet": {"type": "string", "description": "Absolute path to the generated 2x2 sprite sheet image"},
        "error": {"type": "string", "description": "Empty string if completed, otherwise brief error reason"},
    },
    "required": ["sprite_sheet", "error"],
}

data = json.loads(BRIEFS_PATH.read_text(encoding="utf-8"))
sem = asyncio.Semaphore(CONCURRENCY)
SPRITES_DIR.mkdir(parents=True, exist_ok=True)
FRAMES_V2_DIR.mkdir(parents=True, exist_ok=True)

PY_VENV = Path.home() / ".local" / "venv-media" / "bin" / "python"
PY_EXE = str(PY_VENV) if PY_VENV.exists() else "python3"

quota_hit = False
quota_reason = ""
all_succeeded = []
all_failed = []
qa_sheets = []


def is_quota_error(msg: str) -> bool:
    low = (msg or "").lower()
    return ("429" in low) or ("resource_exhausted" in low) or ("exhausted your capacity" in low) or ("quota" in low)


async def process_one(ex, group_succeeded, group_failed):
    global quota_hit, quota_reason
    ex_id = ex["id"]
    if quota_hit:
        return

    existing_sprite = SPRITES_DIR / f"{ex_id}_2x2.png"

    # If v2 sprite sheet already saved locally, compile immediately without calling image-generator!
    if existing_sprite.exists() and not FORCE:
        proc = subprocess.run(
            [PY_EXE, str(SLICE_SCRIPT), ex_id, str(existing_sprite)],
            capture_output=True, text=True,
        )
        if proc.returncode == 0:
            size_kb = (OUT_DIR / f"{ex_id}.webp").stat().st_size / 1024.0
            log(f"RECOMPILED V2 FROM SAVED SPRITE: {ex_id}.webp ({size_kb:.1f} KB)")
            group_succeeded.append({"id": ex_id, "size_kb": round(size_kb, 1)})
            return

    prompt = f"""Generate a single 2K (2048x2048) 1:1 square 2x2 ANIMATION SPRITE SHEET (4 equal 1024x1024 seamless quadrants, NO grid lines, NO borders, NO text) for exercise: {ex['name']} (id: {ex_id}).

{STYLE_HEADER}

EXERCISE SPECIFICATION:
- Camera & View: {ex['view']}
- Equipment: {ex['equipment']}
- Primary Muscle Highlight (identical across all 4 quadrants): {ex['primary']}
- Secondary Muscle Highlight (identical across all 4 quadrants): {ex['secondary']}

4 SEQUENTIAL KEYFRAME POSES (strict chronological motion progression):
- TOP-LEFT (Frame 1 — 0% Start): {ex['frame1']}
- TOP-RIGHT (Frame 2 — 33% Early Motion): Smoothly 1/3 of the way from Frame 1 toward mid-motion ({ex['frame2']}). Keep exact same mannequin body size, camera zoom, and anchored floor/equipment position.
- BOTTOM-LEFT (Frame 3 — 66% Late Motion): Smoothly 2/3 of the way past mid-motion ({ex['frame2']}) approaching Frame 4. Keep exact same mannequin body size, camera zoom, and anchored floor/equipment position.
- BOTTOM-RIGHT (Frame 4 — 100% Peak): {ex['frame3']}

PROTOCOL (EXACTLY 1 IMAGE CALL — DO NOT DO EXTRA REFINEMENTS UNLESS CLEARLY BROKEN):
- Generate the single 2K 1:1 square 2x2 sprite sheet image in 1 call.
- Call finish with sprite_sheet=<absolute path to generated image>, error="".
- If HTTP 429 or HTTP 503 occurs, stop immediately and call finish with sprite_sheet="", error=<error message>."""

    async with sem:
        if quota_hit:
            return
        log(f"Starting v2 2x2 sprite for {ex_id} ({ex['name']}) [1 call -> 6-frame WebP]...")
        try:
            res = await agent(
                prompt,
                schema=RESULT_SCHEMA,
                role=f"Sprite {ex_id}",
                type_name="image-generator",
            )
        except Exception as exc:
            reason = str(exc)
            log(f"FAILED {ex_id}: agent error: {reason}")
            if is_quota_error(reason):
                quota_hit = True
                quota_reason = reason
            group_failed.append({"id": ex_id, "reason": reason})
            return

        err = (res.get("error") or "").strip()
        sprite_path = (res.get("sprite_sheet") or "").strip()

        if err or not sprite_path or not os.path.exists(sprite_path):
            reason = err or f"missing sprite_sheet: {sprite_path}"
            log(f"FAILED {ex_id}: {reason}")
            if is_quota_error(reason):
                quota_hit = True
                quota_reason = reason
            group_failed.append({"id": ex_id, "reason": reason})
            return

        proc = subprocess.run(
            [PY_EXE, str(SLICE_SCRIPT), ex_id, sprite_path],
            capture_output=True, text=True,
        )
        if proc.returncode != 0:
            reason = f"slice/webp error: {(proc.stderr or proc.stdout).strip()}"
            log(f"FAILED {ex_id}: {reason}")
            group_failed.append({"id": ex_id, "reason": reason})
            return

        size_kb = (OUT_DIR / f"{ex_id}.webp").stat().st_size / 1024.0
        log(f"DONE V2 {ex_id}.webp (6 frames, {size_kb:.1f} KB)")
        group_succeeded.append({"id": ex_id, "size_kb": round(size_kb, 1)})


for grp in GROUPS:
    if quota_hit:
        log(f"Stopping before group {grp} due to quota limit.")
        break
    exercises = data.get(grp, [])
    if ONLY_IDS:
        exercises = [e for e in exercises if e["id"] in ONLY_IDS]
    todo = [e for e in exercises if FORCE or not (SPRITES_DIR / f"{e['id']}_2x2.png").exists()]
    already = [e["id"] for e in exercises if (SPRITES_DIR / f"{e['id']}_2x2.png").exists()]
    if not todo:
        log(f"Group {grp}: all {len(already)} v2 6-frame animations done, skipping.")
        continue

    phase(f"Batch v2 (6-frame): {grp} ({len(todo)} to generate, {len(already)} v2 done)")
    group_succeeded = []
    group_failed = []
    await asyncio.gather(*(process_one(ex, group_succeeded, group_failed) for ex in todo))
    all_succeeded.extend(group_succeeded)
    all_failed.extend(group_failed)

    if group_succeeded:
        QA_DIR.mkdir(parents=True, exist_ok=True)
        rows_data = []
        for item in group_succeeded:
            eid = item["id"]
            fpaths = [FRAMES_V2_DIR / f"{eid}_{k}.png" for k in (1, 2, 3, 4)]
            if all(p.exists() for p in fpaths):
                rows_data.append((eid, [str(p) for p in fpaths]))
        if rows_data:
            contact_path = QA_DIR / f"qa_{grp}_v2.jpg"
            qa_code = """
import json, sys
from PIL import Image, ImageDraw
rows = json.loads(sys.argv[1])
out_path = sys.argv[2]
thumb, pad, lbl_h = 200, 6, 20
w = 4 * thumb + 5 * pad
h = len(rows) * (thumb + lbl_h + pad) + pad
canvas = Image.new("RGB", (w, h), (10, 12, 15))
draw = ImageDraw.Draw(canvas)
for r_idx, (eid, paths) in enumerate(rows):
    y0 = pad + r_idx * (thumb + lbl_h + pad)
    draw.text((pad, y0 + 3), f"{eid} (v2: 0% -> 33% -> 66% -> 100%)", fill=(0, 187, 255))
    for c_idx, p in enumerate(paths):
        x0 = pad + c_idx * (thumb + pad)
        im = Image.open(p).convert("RGB").resize((thumb, thumb), Image.Resampling.LANCZOS)
        canvas.paste(im, (x0, y0 + lbl_h))
canvas.save(out_path, format="JPEG", quality=88)
"""
            subprocess.run(
                [PY_EXE, "-c", qa_code, json.dumps(rows_data), str(contact_path)],
                check=True,
            )
            qa_sheets.append(str(contact_path))
            log(f"QA v2 4-frame contact sheet saved: {contact_path} ({len(rows_data)} exercises)")

if all_succeeded:
    subprocess.run(["bash", str(SYNC_SCRIPT)], check=True)

total_v2 = len(list(SPRITES_DIR.glob("*_2x2.png")))
summary = {
    "pipeline": "v2_2x2_6frame",
    "total_v2_done": total_v2,
    "total_target": 102,
    "quota_hit": quota_hit,
    "quota_reason": quota_reason,
    "succeeded": all_succeeded,
    "failed": all_failed,
    "qa_sheets": qa_sheets,
}
print(json.dumps(summary, indent=2))
