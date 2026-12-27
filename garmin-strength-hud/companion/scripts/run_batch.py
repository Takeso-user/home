import asyncio
import json
import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(WORKSPACES[0]) / "garmin-strength-hud" / "companion"
BRIEFS_PATH = ROOT / "scripts" / "exercise_briefs.json"
BUILD_SCRIPT = ROOT / "scripts" / "build_exercise_webp.sh"
SYNC_SCRIPT = ROOT / "scripts" / "sync_exercise_media.sh"
FRAMES_DIR = ROOT / "assets" / "frames"
OUT_DIR = ROOT / "web" / "public" / "media" / "exercises"
QA_DIR = ROOT / "assets" / "qa"

GROUPS = args.get("groups") or [args.get("group", "chest")]
CONCURRENCY = int(args.get("concurrency", 2))
ONLY_IDS = set(args.get("only_ids", []) or [])

STYLE_HEADER = """STRICT ART DIRECTION (commercial fitness app Style A — Fitbod / MuscleWiki / Hevy Pro):
- 1:1 square (1024x1024).
- Pure flat solid dark slate background: exact hex #14181F (no gradients, no gym room background, no walls, no clutter, no text, no labels, no arrows, no watermarks).
- Minimalist thin subtle horizontal floor line in muted slate (#2A3342) near bottom.
- Subject: clean, sleek, minimalist athletic 3D-matte anatomical mannequin (faceless smooth sculpted head, realistic athletic human proportions, smooth cool-silver/light-slate matte body #CBD5E1 with subtle clean anatomical shading, wearing minimalist dark charcoal athletic shorts #1E293B).
- Equipment: sleek minimalist dark gunmetal (#3B4759) with crisp bright cyan (#00BBFF) accents (cable lines, barbell plate outer rings, dumbbell bands, grip accents).
- Composition: generous breathing margin (~12%+ empty #14181F margin on all 4 sides) so nothing is cropped and the camera framing stays rock-solid across animation frames.
- Style: crisp vector-inspired semi-3D technical fitness illustration, ultra-clean edges, soft studio rim lighting, zero text or arrows."""

RESULT_SCHEMA = {
    "type": "object",
    "properties": {
        "frame1": {"type": "string", "description": "Absolute path to Frame 1 image"},
        "frame3": {"type": "string", "description": "Absolute path to Frame 3 image"},
        "error": {"type": "string", "description": "Empty string if completed, otherwise brief error reason"},
    },
    "required": ["frame1", "frame3", "error"],
}

data = json.loads(BRIEFS_PATH.read_text(encoding="utf-8"))
sem = asyncio.Semaphore(CONCURRENCY)
FRAMES_DIR.mkdir(parents=True, exist_ok=True)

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

    existing_f1 = FRAMES_DIR / f"{ex_id}_1.jpg"
    existing_f3 = FRAMES_DIR / f"{ex_id}_3.jpg"

    # If both frames already exist locally, compile immediately without calling image-generator!
    if existing_f1.exists() and existing_f3.exists():
        proc = subprocess.run(
            ["bash", str(BUILD_SCRIPT), ex_id, str(existing_f1), str(existing_f3)],
            capture_output=True, text=True,
        )
        if proc.returncode == 0:
            size_kb = (OUT_DIR / f"{ex_id}.webp").stat().st_size / 1024.0
            log(f"COMPILED FROM SAVED FRAMES: {ex_id}.webp ({size_kb:.1f} KB)")
            group_succeeded.append({"id": ex_id, "size_kb": round(size_kb, 1)})
            return

    if existing_f1.exists():
        # Reuse saved Frame 1! Only generate Frame 3 (1 single image call!)
        prompt = f"""Edit the existing Start Pose reference image at `{existing_f1}` to create FRAME 3 (Peak Contraction / Full Depth Pose) for: {ex['name']} (id: {ex_id}).

{STYLE_HEADER}

EXERCISE DETAILS:
- Camera & View: {ex['view']}
- Equipment: {ex['equipment']}
- Primary Muscle Highlight: {ex['primary']}
- Secondary Muscle Highlight: {ex['secondary']}

TARGET POSE (FRAME 3):
{ex['frame3']}

CRITICAL LOCKS:
- Keep 100% identical camera framing, solid #14181F background, floor line height, stationary bench/machine/rack, anchored feet/hips, mannequin shading, shorts, equipment design, and muscle colors.
- ONLY move the articulated body joints and moving equipment.
- Do NOT do unnecessary extra refinement regenerations if the first edit is accurate — conserve quota!
- Call finish with frame1="{existing_f1}", frame3=<your saved path>, error="".
- If HTTP 429 or HTTP 503 occurs, stop immediately and call finish with error."""
    else:
        # 2-keyframe pipeline: Frame 1 (Start) -> direct edit to Frame 3 (Peak) = ONLY 2 image calls!
        prompt = f"""Generate a crisp 2-keyframe looping exercise animation pair (Start Pose + Peak Pose) for: {ex['name']} (id: {ex_id}).

{STYLE_HEADER}

EXERCISE DETAILS:
- Camera & View: {ex['view']}
- Equipment: {ex['equipment']}
- Primary Muscle Highlight: {ex['primary']}
- Secondary Muscle Highlight: {ex['secondary']}

STEP-BY-STEP PROTOCOL (EXACTLY 2 IMAGE CALLS — DO NOT DO EXTRA REFINEMENTS UNLESS CLEARLY BROKEN):
1. Generate FRAME 1 (Start Pose):
   {ex['frame1']}
2. DIRECTLY EDIT your Frame 1 image to create FRAME 3 (Peak Contraction / Full Depth Pose):
   {ex['frame3']}
   CRITICAL LOCKS: Keep 100% identical camera framing, solid #14181F background, floor line height, stationary bench/machine/rack, anchored feet/hips, mannequin shading, shorts, equipment design, and muscle colors. ONLY move the articulated body joints and moving equipment!

Call finish with frame1=<path>, frame3=<path>, error="".
If HTTP 429 or HTTP 503 occurs, stop immediately and return whatever frame path(s) succeeded along with error."""

    async with sem:
        if quota_hit:
            return
        mode_lbl = "Frame 3 only (reusing F1)" if existing_f1.exists() else "2-frame (F1+F3)"
        log(f"Starting {ex_id} ({ex['name']}) [{mode_lbl}]...")
        try:
            res = await agent(
                prompt,
                schema=RESULT_SCHEMA,
                role=f"Animate {ex_id}",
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
        f1, f3 = res.get("frame1", ""), res.get("frame3", "")

        # Immediately salvage any completed frame locally so ZERO quota is ever wasted!
        if f1 and os.path.exists(f1) and not existing_f1.exists():
            shutil.copy2(f1, existing_f1)
            log(f"  ↳ salvaged {ex_id}_1.jpg")
        if f3 and os.path.exists(f3) and not existing_f3.exists():
            shutil.copy2(f3, existing_f3)
            log(f"  ↳ salvaged {ex_id}_3.jpg")

        if err or not (existing_f1.exists() and existing_f3.exists()):
            reason = err or f"missing frames: f1={f1} f3={f3}"
            log(f"FAILED {ex_id}: {reason}")
            if is_quota_error(reason):
                quota_hit = True
                quota_reason = reason
            group_failed.append({"id": ex_id, "reason": reason, "salvaged_f1": existing_f1.exists()})
            return

        proc = subprocess.run(
            ["bash", str(BUILD_SCRIPT), ex_id, str(existing_f1), str(existing_f3)],
            capture_output=True, text=True,
        )
        if proc.returncode != 0:
            log(f"FAILED {ex_id}: webp build error: {proc.stderr}")
            group_failed.append({"id": ex_id, "reason": f"webp build: {proc.stderr}"})
            return

        size_kb = (OUT_DIR / f"{ex_id}.webp").stat().st_size / 1024.0
        log(f"DONE {ex_id}.webp ({size_kb:.1f} KB)")
        group_succeeded.append({"id": ex_id, "size_kb": round(size_kb, 1)})

for grp in GROUPS:
    if quota_hit:
        log(f"Stopping before group {grp} due to quota limit.")
        break
    exercises = data.get(grp, [])
    if ONLY_IDS:
        exercises = [e for e in exercises if e["id"] in ONLY_IDS]
    todo = [e for e in exercises if not (OUT_DIR / f"{e['id']}.webp").exists()]
    already = [e["id"] for e in exercises if (OUT_DIR / f"{e['id']}.webp").exists()]
    if not todo:
        log(f"Group {grp}: all {len(already)} already done, skipping.")
        continue

    phase(f"Batch: {grp} ({len(todo)} to generate, {len(already)} already done)")
    group_succeeded = []
    group_failed = []
    await asyncio.gather(*(process_one(ex, group_succeeded, group_failed) for ex in todo))
    all_succeeded.extend(group_succeeded)
    all_failed.extend(group_failed)

    if group_succeeded:
        QA_DIR.mkdir(parents=True, exist_ok=True)
        pairs = []
        for item in group_succeeded:
            eid = item["id"]
            p1 = FRAMES_DIR / f"{eid}_1.jpg"
            p3 = FRAMES_DIR / f"{eid}_3.jpg"
            if p1.exists() and p3.exists():
                pairs.append((eid, p1, p3))
        if pairs:
            contact_path = QA_DIR / f"qa_{grp}_run.jpg"
            if shutil.which("ffmpeg"):
                tmp_qa = Path(f"/tmp/qa_{grp}")
                tmp_qa.mkdir(parents=True, exist_ok=True)
                pair_imgs = []
                for idx, (eid, p1, p3) in enumerate(pairs):
                    out_p = tmp_qa / f"{idx:02d}_{eid}.png"
                    subprocess.run(
                        [
                            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                            "-i", str(p1), "-i", str(p3),
                            "-filter_complex",
                            "[0:v]scale=240:240[a];[1:v]scale=240:240[b];[a][b]hstack=inputs=2",
                            str(out_p),
                        ],
                        check=True,
                    )
                    pair_imgs.append(str(out_p))
                cols = 2 if len(pair_imgs) > 1 else 1
                rows = (len(pair_imgs) + cols - 1) // cols
                inputs = []
                for p in pair_imgs:
                    inputs.extend(["-i", p])
                concat_in = "".join(f"[{i}:v]" for i in range(len(pair_imgs)))
                subprocess.run(
                    [
                        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                        *inputs,
                        "-filter_complex", f"{concat_in}concat=n={len(pair_imgs)}:v=1:a=0,tile={cols}x{rows}:margin=4:padding=4:color=#0A0C0F",
                        "-q:v", "3",
                        str(contact_path),
                    ],
                    check=True,
                )
            else:
                py_bin = Path.home() / ".local" / "venv-media" / "bin" / "python"
                py_exe = str(py_bin) if py_bin.exists() else "python3"
                qa_code = """
import json, sys
from PIL import Image
pairs = json.loads(sys.argv[1])
out_path = sys.argv[2]
cols = 2 if len(pairs) > 1 else 1
rows = (len(pairs) + cols - 1) // cols
cell_w, cell_h, pad = 480, 240, 8
canvas = Image.new("RGB", (cols * cell_w + (cols + 1) * pad, rows * cell_h + (rows + 1) * pad), (10, 12, 15))
for idx, (eid, p1, p3) in enumerate(pairs):
    r, c = divmod(idx, cols)
    x = pad + c * (cell_w + pad)
    y = pad + r * (cell_h + pad)
    i1 = Image.open(p1).convert("RGB").resize((240, 240), Image.Resampling.LANCZOS)
    i3 = Image.open(p3).convert("RGB").resize((240, 240), Image.Resampling.LANCZOS)
    canvas.paste(i1, (x, y))
    canvas.paste(i3, (x + 240, y))
canvas.save(out_path, format="JPEG", quality=88)
"""
                subprocess.run(
                    [py_exe, "-c", qa_code, json.dumps([[e, str(p1), str(p3)] for e, p1, p3 in pairs]), str(contact_path)],
                    check=True,
                )
            qa_sheets.append(str(contact_path))
            log(f"QA contact sheet saved: {contact_path} ({len(pairs)} exercises)")

if all_succeeded:
    subprocess.run(["bash", str(SYNC_SCRIPT)], check=True)

total_webp = len(list(OUT_DIR.glob("*.webp")))
summary = {
    "total_webp_done": total_webp,
    "total_target": 102,
    "quota_hit": quota_hit,
    "quota_reason": quota_reason,
    "succeeded": all_succeeded,
    "failed": all_failed,
    "qa_sheets": qa_sheets,
}
print(json.dumps(summary, indent=2))
