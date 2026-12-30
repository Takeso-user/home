#!/usr/bin/env python3
"""
Strength HUD v2 — 2x2 Sprite Sheet Slicer, Floor-Lock Aligner & 6-Frame WebP Builder.

Pure Python + Pillow (zero NumPy/FFmpeg dependency — works identically on macOS and Ubuntu).
Takes a 2x2 4-keyframe sprite sheet (TL=0%, TR=33%, BL=66%, BR=100%):
  1. Splits cleanly into 4 square quadrants with inner seam trimming (removes faint grid lines).
  2. Computes foreground bounding boxes against #14181F and vertically aligns floor contact
     (y_bottom) to the exact median so feet/benches never bob up and down across frames.
  3. Validates that all 4 frames are non-empty and actually animate (rejects frozen/broken outputs).
  4. Saves lossless 2x2 sprite archive (`assets/sprites/<id>_2x2.png`) + 4 frames (`assets/frames/v2/`).
  5. Compiles a crisp 6-frame seamless ping-pong WebP (`[F1, F2, F3, F4, F3, F2]`, 512x512).

Usage:
  python3 slice_sprite_webp.py <exercise_id> <sprite_image_path> [--hold-ms 480] [--mid-ms 150]
"""

from __future__ import annotations

import argparse
import shutil
import statistics
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import List, Optional, Tuple

from PIL import Image, ImageChops, ImageStat

BG_RGB = (20, 24, 31)  # #14181F exact Strength HUD Style A background
ROOT_DIR = Path(__file__).resolve().parent.parent
SPRITES_DIR = ROOT_DIR / "assets" / "sprites"
FRAMES_V2_DIR = ROOT_DIR / "assets" / "frames" / "v2"
OUT_DIR = ROOT_DIR / "web" / "public" / "media" / "exercises"


def detect_foreground_bbox(img: Image.Image, threshold: int = 18) -> Optional[Tuple[int, int, int, int]]:
    """Returns (left, top, right, bottom) of non-background pixels (excluding faint floor line noise)."""
    bg = Image.new("RGB", img.size, BG_RGB)
    diff = ImageChops.difference(img.convert("RGB"), bg).convert("L")
    mask = diff.point(lambda p: 255 if p > threshold else 0)
    return mask.getbbox()


def shift_image_vertical(img: Image.Image, dy: int) -> Image.Image:
    """Shifts image vertically by dy pixels, filling exposed edge with exact #14181F background."""
    if dy == 0:
        return img
    canvas = Image.new("RGB", img.size, BG_RGB)
    canvas.paste(img, (0, dy))
    return canvas


def slice_and_align_2x2(
    sprite_path: Path,
    out_size: int = 512,
    trim_ratio: float = 0.025,
) -> List[Image.Image]:
    src = Image.open(sprite_path).convert("RGB")
    w, h = src.size
    if w < 512 or h < 512:
        raise ValueError(f"Sprite sheet too small: {w}x{h} (expected >= 1024x1024)")

    half_w = w // 2
    half_h = h // 2

    # Order: Top-Left (0%), Top-Right (33%), Bottom-Left (66%), Bottom-Right (100%)
    boxes = [
        (0, 0, half_w, half_h),
        (half_w, 0, w, half_h),
        (0, half_h, half_w, h),
        (half_w, half_h, w, h),
    ]

    frames: List[Image.Image] = []
    for (x0, y0, x1, y1) in boxes:
        cw = x1 - x0
        ch = y1 - y0
        tx = int(cw * trim_ratio)
        ty = int(ch * trim_ratio)
        quad = src.crop((x0 + tx, y0 + ty, x1 - tx, y1 - ty))

        # Fit cleanly into exact square out_size x out_size on solid #14181F background
        qw, qh = quad.size
        side = max(qw, qh)
        if qw != qh:
            sq = Image.new("RGB", (side, side), BG_RGB)
            sq.paste(quad, ((side - qw) // 2, (side - qh) // 2))
            quad = sq
        frames.append(quad.resize((out_size, out_size), Image.Resampling.LANCZOS))

    # Validate non-empty foreground & collect bottom contact line (floor lock)
    bottoms: List[int] = []
    for idx, f in enumerate(frames):
        bbox = detect_foreground_bbox(f)
        if bbox is None:
            raise ValueError(f"Quadrant {idx + 1} appears blank/empty")
        bw = bbox[2] - bbox[0]
        bh = bbox[3] - bbox[1]
        if (bw * bh) < (out_size * out_size * 0.02):
            raise ValueError(f"Quadrant {idx + 1} foreground too small ({bw}x{bh})")
        bottoms.append(bbox[3])

    # Verify the 4 frames actually animate (not 4 identical copies)
    diffs = []
    for i in range(len(frames) - 1):
        d = ImageChops.difference(frames[i], frames[i + 1])
        diffs.append(sum(ImageStat.Stat(d).mean) / 3.0)
    if max(diffs) < 0.8:
        raise ValueError(f"Sprite sheet frames look frozen/identical (max diff={max(diffs):.2f})")

    # Align vertical floor contact (y_bottom) to exact median (clamped +/-36px for safety)
    target_bottom = int(round(statistics.median(bottoms)))
    aligned: List[Image.Image] = []
    for f, b in zip(frames, bottoms):
        dy = max(-36, min(36, target_bottom - b))
        aligned.append(shift_image_vertical(f, dy))

    return aligned


def encode_6frame_webp(
    frames4: List[Image.Image],
    out_path: Path,
    hold_ms: int = 480,
    mid_ms: int = 150,
    quality: int = 84,
) -> None:
    """Encodes [F1, F2, F3, F4, F3, F2] seamless 6-frame ping-pong WebP."""
    seq = [
        (frames4[0], hold_ms),
        (frames4[1], mid_ms),
        (frames4[2], mid_ms),
        (frames4[3], hold_ms),
        (frames4[2], mid_ms),
        (frames4[1], mid_ms),
    ]
    out_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_out = out_path.with_suffix(".webp.tmp")

    img2webp_bin = shutil.which("img2webp")
    if img2webp_bin:
        with tempfile.TemporaryDirectory() as tmpdir:
            cmd = [img2webp_bin, "-loop", "0"]
            for idx, (frame, dur) in enumerate(seq):
                fp = Path(tmpdir) / f"f_{idx}.png"
                frame.save(fp, format="PNG")
                cmd.extend(["-d", str(dur), "-lossy", "-q", str(quality), "-m", "6", str(fp)])
            cmd.extend(["-o", str(tmp_out)])
            subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    else:
        imgs = [f for f, _ in seq]
        durs = [d for _, d in seq]
        imgs[0].save(
            tmp_out,
            format="WEBP",
            save_all=True,
            append_images=imgs[1:],
            duration=durs,
            loop=0,
            quality=quality,
            method=6,
        )

    tmp_out.replace(out_path)


def main() -> int:
    parser = argparse.ArgumentParser(description="Slice 2x2 exercise sprite sheet into 6-frame WebP.")
    parser.add_argument("exercise_id", help="Exercise ID (e.g. deadlift)")
    parser.add_argument("sprite_path", help="Path to 2x2 sprite sheet image")
    parser.add_argument("--hold-ms", type=int, default=480, help="Duration for Start/Peak poses (ms)")
    parser.add_argument("--mid-ms", type=int, default=150, help="Duration for Mid poses (ms)")
    parser.add_argument("--quality", type=int, default=84, help="WebP quality (default 84)")
    args = parser.parse_args()

    ex_id = args.exercise_id.strip()
    sprite_src = Path(args.sprite_path).resolve()
    if not sprite_src.exists():
        print(f"ERROR: Sprite image not found: {sprite_src}", file=sys.stderr)
        return 1

    frames4 = slice_and_align_2x2(sprite_src, out_size=512)

    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    FRAMES_V2_DIR.mkdir(parents=True, exist_ok=True)

    archived_sprite = SPRITES_DIR / f"{ex_id}_2x2.png"
    if not (archived_sprite.exists() and archived_sprite.samefile(sprite_src)):
        Image.open(sprite_src).convert("RGB").save(archived_sprite, format="PNG")

    for idx, frame in enumerate(frames4, start=1):
        frame.save(FRAMES_V2_DIR / f"{ex_id}_{idx}.png", format="PNG")

    out_webp = OUT_DIR / f"{ex_id}.webp"
    encode_6frame_webp(frames4, out_webp, hold_ms=args.hold_ms, mid_ms=args.mid_ms, quality=args.quality)

    size_kb = out_webp.stat().st_size / 1024.0
    print(f"OK {ex_id}.webp (6-frame v2 ping-pong, {size_kb:.1f} KB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
