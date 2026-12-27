#!/usr/bin/env node
/**
 * Resumable Commercial Batch Generator for Strength HUD Exercise Animations (Style A)
 * Uses official Gemini Interactions API (Nano Banana 3 / Nano Banana 2.1) with zero npm dependencies.
 *
 * Usage:
 *   export GEMINI_API_KEY="AIza..."
 *   node companion/scripts/generate_exercises_api.mjs --group=chest
 *   node companion/scripts/generate_exercises_api.mjs --all
 *   node companion/scripts/generate_exercises_api.mjs --group=back --model=gemini-nano-banana-2.1 --concurrency=2
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { execFileSync } from "node:child_process";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");
const BRIEFS_PATH = path.join(__dirname, "exercise_briefs.json");
const BUILD_SCRIPT = path.join(__dirname, "build_exercise_webp.sh");
const SYNC_SCRIPT = path.join(__dirname, "sync_exercise_media.sh");
const FRAMES_DIR = path.join(ROOT, "assets", "frames");
const OUT_DIR = path.join(ROOT, "web", "public", "media", "exercises");

const API_KEY = process.env.GEMINI_API_KEY || process.env.GOOGLE_API_KEY || "";
if (!API_KEY) {
  console.error("ERROR: Set GEMINI_API_KEY before running.\nExample: export GEMINI_API_KEY='AIza...'");
  process.exit(1);
}

const argv = process.argv.slice(2);
const flag = (name, def = "") => {
  const hit = argv.find((a) => a.startsWith(`--${name}=`));
  return hit ? hit.slice(name.length + 3) : def;
};
const RUN_ALL = argv.includes("--all");
const GROUP = flag("group", "chest");
const MODEL = flag("model", "gemini-nano-banana-3");
const CONCURRENCY = Math.max(1, Number(flag("concurrency", "2")) || 2);

const STYLE_HEADER = `STRICT ART DIRECTION (commercial fitness app Style A — Fitbod / MuscleWiki / Hevy Pro):
- 1:1 square (1024x1024).
- Pure flat solid dark slate background: exact hex #14181F (no gradients, no gym room background, no walls, no clutter, no text, no labels, no arrows, no watermarks).
- Minimalist thin subtle horizontal floor line in muted slate (#2A3342) near bottom.
- Subject: clean, sleek, minimalist athletic 3D-matte anatomical mannequin (faceless smooth sculpted head, realistic athletic human proportions, smooth cool-silver/light-slate matte body #CBD5E1 with subtle clean anatomical shading, wearing minimalist dark charcoal athletic shorts #1E293B).
- Equipment: sleek minimalist dark gunmetal (#3B4759) with crisp bright cyan (#00BBFF) accents (cable lines, barbell plate outer rings, dumbbell bands, grip accents).
- Composition: generous breathing margin (~12%+ empty #14181F margin on all 4 sides) so nothing is cropped and the camera framing stays rock-solid across all animation frames.
- Style: crisp vector-inspired semi-3D technical fitness illustration, ultra-clean edges, soft studio rim lighting, zero text or arrows.`;

async function callNanoBanana(inputParts) {
  const res = await fetch("https://generativelanguage.googleapis.com/v1beta/interactions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-goog-api-key": API_KEY,
      "Api-Revision": "2026-05-20"
    },
    body: JSON.stringify({
      model: MODEL,
      input: inputParts,
      response_format: {
        type: "image",
        aspect_ratio: "1:1"
      }
    })
  });

  const json = await res.json();
  if (!res.ok) {
    throw new Error(`HTTP ${res.status}: ${JSON.stringify(json?.error || json)}`);
  }

  // Extract base64 image from Interactions response (supports both output_image helper and outputs[] array)
  const img =
    json.output_image ||
    (Array.isArray(json.outputs)
      ? json.outputs.find((o) => o.type === "image" && o.data)
      : null);
  if (!img || !img.data) {
    throw new Error("No image data returned in interaction response");
  }
  return {
    bytes: Buffer.from(img.data, "base64"),
    mime: img.mime_type || "image/png"
  };
}

async function generateExercise(ex) {
  const webpPath = path.join(OUT_DIR, `${ex.id}.webp`);
  if (fs.existsSync(webpPath)) {
    console.log(`[SKIP] ${ex.id}.webp already exists`);
    return { id: ex.id, status: "skipped" };
  }

  fs.mkdirSync(FRAMES_DIR, { recursive: true });
  const f1Path = path.join(FRAMES_DIR, `${ex.id}_1.jpg`);
  const f2Path = path.join(FRAMES_DIR, `${ex.id}_2.jpg`);
  const f3Path = path.join(FRAMES_DIR, `${ex.id}_3.jpg`);

  console.log(`[START] ${ex.id} (${ex.name})...`);

  // 1. Frame 1 (Start Pose) — reuse if partially saved from an earlier run
  let f1Buf;
  if (fs.existsSync(f1Path)) {
    f1Buf = fs.readFileSync(f1Path);
    console.log(`  ↳ reusing saved ${ex.id}_1.jpg`);
  } else {
    const r1 = await callNanoBanana([
      {
        type: "text",
        text: `Generate FRAME 1 (Start Pose) for exercise: ${ex.name}.\n\n${STYLE_HEADER}\n\n- Camera & View: ${ex.view}\n- Equipment: ${ex.equipment}\n- Primary Muscles: ${ex.primary}\n- Secondary Muscles: ${ex.secondary}\n- Pose: ${ex.frame1}`
      }
    ]);
    f1Buf = r1.bytes;
    fs.writeFileSync(f1Path, f1Buf);
  }

  // 2. Frame 3 (Peak Contraction / Full Depth) edited directly from Frame 1
  let f3Buf;
  if (fs.existsSync(f3Path)) {
    f3Buf = fs.readFileSync(f3Path);
    console.log(`  ↳ reusing saved ${ex.id}_3.jpg`);
  } else {
    const r3 = await callNanoBanana([
      {
        type: "text",
        text: `Directly EDIT the attached Start Pose image to create FRAME 3 (Peak Contraction / Full Depth Pose) for ${ex.name}.\nCRITICAL LOCKS: Keep 100% identical camera framing, solid #14181F background, floor line height, stationary bench/machine/rack, anchored feet/hips, mannequin shading, shorts, equipment design, and muscle colors. ONLY move the articulated joints and moving equipment.\n- Target Pose: ${ex.frame3}\n- Zero text, zero arrows.`
      },
      { type: "image", mime_type: "image/jpeg", data: f1Buf.toString("base64") }
    ]);
    f3Buf = r3.bytes;
    fs.writeFileSync(f3Path, f3Buf);
  }

  // 3. Frame 2 (50% Mid-Movement) interpolated between Frame 1 and Frame 3
  let f2Buf;
  if (fs.existsSync(f2Path)) {
    f2Buf = fs.readFileSync(f2Path);
    console.log(`  ↳ reusing saved ${ex.id}_2.jpg`);
  } else {
    const r2 = await callNanoBanana([
      {
        type: "text",
        text: `Create FRAME 2 (exact 50% MID-MOVEMENT Pose) halfway between the first attached Start Pose image and the second attached Peak Pose image for ${ex.name}.\nCRITICAL LOCKS: 100% identical camera, solid #14181F background, floor line, stationary equipment, character style, and muscle colors.\n- Target Pose: ${ex.frame2}\n- Zero text, zero arrows.`
      },
      { type: "image", mime_type: "image/jpeg", data: f1Buf.toString("base64") },
      { type: "image", mime_type: "image/jpeg", data: f3Buf.toString("base64") }
    ]);
    f2Buf = r2.bytes;
    fs.writeFileSync(f2Path, f2Buf);
  }

  // 4. Compile 512x512 animated WebP
  execFileSync("bash", [BUILD_SCRIPT, ex.id, f1Path, f2Path, f3Path], { stdio: "inherit" });
  return { id: ex.id, status: "done" };
}

async function main() {
  const briefs = JSON.parse(fs.readFileSync(BRIEFS_PATH, "utf8"));
  const list = RUN_ALL ? Object.values(briefs).flat() : (briefs[GROUP] || []);
  if (list.length === 0) {
    console.error(`Unknown group "${GROUP}". Available: ${Object.keys(briefs).join(", ")}`);
    process.exit(1);
  }

  console.log(`Model: ${MODEL} | Target exercises: ${list.length} | Concurrency: ${CONCURRENCY}`);
  let idx = 0;
  let ok = 0;
  const failed = [];

  async function worker() {
    while (idx < list.length) {
      const ex = list[idx++];
      try {
        await generateExercise(ex);
        ok++;
      } catch (err) {
        console.error(`[FAIL] ${ex.id}: ${err.message}`);
        failed.push({ id: ex.id, error: err.message });
      }
    }
  }

  await Promise.all(Array.from({ length: CONCURRENCY }, () => worker()));
  execFileSync("bash", [SYNC_SCRIPT], { stdio: "inherit" });

  console.log(`\nSummary: ${ok} completed/skipped, ${failed.length} failed.`);
  if (failed.length) {
    console.log("Failed IDs:", failed.map((f) => f.id).join(", "));
    process.exitCode = 1;
  }
}

main();
