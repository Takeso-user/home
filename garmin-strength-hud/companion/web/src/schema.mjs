import crypto from "node:crypto";

// Unambiguous alphabet (excludes 0, O, 1, I, L) for easy entry in Garmin Connect IQ Settings
const CODE_ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";
export const MAX_WATCH_BYTES = 7800; // Strictly under Connect IQ 8 KB limit
export const MAX_SHARE_BYTES = 65536;

export function generateSyncCode(length = 6) {
  const bytes = crypto.randomBytes(length);
  let out = "";
  for (let i = 0; i < length; i++) {
    out += CODE_ALPHABET[bytes[i] % CODE_ALPHABET.length];
  }
  return out;
}

export function generateEditToken() {
  return crypto.randomBytes(18).toString("base64url");
}

export function normalizeSyncCode(raw) {
  if (typeof raw !== "string") return "";
  return raw.toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 12);
}

function clampInt(val, min, max, fallback) {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, Math.round(n)));
}

function cleanFloat(val, fallback = 0) {
  const n = Number(val);
  if (!Number.isFinite(n) || n < 0) return fallback;
  return Math.round(n * 10) / 10;
}

function cleanStr(val, maxLen, fallback = "") {
  if (typeof val !== "string") return fallback;
  const trimmed = val.trim();
  return trimmed.length > 0 ? trimmed.slice(0, maxLen) : fallback;
}

/**
 * Validates and normalizes an incoming Strength HUD v2 (or legacy v1) schedule payload.
 * Produces BOTH:
 * - `watchBundle`: compact JSON guaranteed to fit Connect IQ makeWebRequest (< 7800 bytes)
 * - `shareBundle`: complete JSON for Web / iOS / Android import & sharing
 */
export function validateAndNormalizeBundle(raw) {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
    return { ok: false, error: "Body must be a JSON object" };
  }

  const VALID_GOALS = ["fat_loss", "hypertrophy", "maintenance", "off"];
  const goal = VALID_GOALS.includes(raw.goal) ? raw.goal : "fat_loss";
  const defaultRestSec = clampInt(raw.defaultRestSec, 15, 600, 90);
  const transitionRestSec = clampInt(raw.transitionRestSec, 0, 600, 90);
  const warmupSec = clampInt(raw.warmupSec, 0, 3600, 0);
  const cooldownSec = clampInt(raw.cooldownSec, 0, 3600, 0);

  // Normalize catalog
  const catalog = [];
  const catalogById = new Map();
  if (Array.isArray(raw.catalog)) {
    for (const item of raw.catalog.slice(0, 60)) {
      if (!item || typeof item !== "object") continue;
      const id = cleanStr(item.id, 32);
      if (!id || catalogById.has(id)) continue;
      const entry = {
        id,
        name: cleanStr(item.name, 28, id),
        group: cleanStr(item.group, 16, "Gym"),
        weight: cleanFloat(item.weight, 0),
        uni: Boolean(item.uni ?? item.unilateral ?? false),
        bw: Boolean(item.bw ?? item.bodyweight ?? false),
        timed: Boolean(item.timed ?? false),
        targetSec: clampInt(item.targetSec, 0, 600, 0)
      };
      catalog.push(entry);
      catalogById.set(id, entry);
    }
  }

  // Accept either v2 `workouts[]` or legacy v1 `days{}`
  const rawWorkouts = [];
  if (Array.isArray(raw.workouts)) {
    rawWorkouts.push(...raw.workouts);
  } else if (raw.days && typeof raw.days === "object") {
    for (const key of Object.keys(raw.days).sort()) {
      const day = raw.days[key];
      if (day && typeof day === "object") {
        rawWorkouts.push({ id: day.id || key, ...day });
      }
    }
  }

  const workouts = [];
  const seenIds = new Set();
  for (let i = 0; i < rawWorkouts.length && workouts.length < 15; i++) {
    const w = rawWorkouts[i];
    if (!w || typeof w !== "object" || !Array.isArray(w.exercises) || w.exercises.length === 0) {
      continue;
    }
    let id = cleanStr(w.id, 28, `w_${i + 1}`);
    if (seenIds.has(id)) id = `${id}_${i + 1}`;
    seenIds.add(id);

    const exercises = [];
    for (let j = 0; j < w.exercises.length && exercises.length < 20; j++) {
      const ex = w.exercises[j];
      if (!ex || typeof ex !== "object") continue;
      const exId = cleanStr(ex.id, 28, `ex_${j + 1}`);
      const cat = catalogById.get(exId);
      const timed = Boolean(ex.timed ?? cat?.timed ?? false);
      const bw = Boolean(ex.bw ?? ex.bodyweight ?? cat?.bw ?? false);
      const uni = Boolean(ex.uni ?? ex.unilateral ?? cat?.uni ?? false);
      const ss = cleanStr(ex.ss ?? ex.supersetId ?? "", 4);
      const warmupSets = clampInt(ex.warmupSets, 0, 5, 0);

      const exObj = {
        id: exId,
        name: cleanStr(ex.name, 26, cat?.name || exId),
        group: cleanStr(ex.group, 14, cat?.group || "Gym"),
        sets: clampInt(ex.sets, 1, 20, 3),
        reps: clampInt(ex.reps ?? ex.targetReps, 1, 100, timed ? 1 : 12),
        weight: bw ? 0 : cleanFloat(ex.weight ?? cat?.weight, 0),
        restSec: clampInt(ex.restSec, 0, 600, defaultRestSec)
      };
      if (warmupSets > 0) exObj.warmupSets = warmupSets;
      if (uni) exObj.uni = true;
      if (bw) exObj.bw = true;
      if (timed) {
        exObj.timed = true;
        exObj.targetSec = clampInt(ex.targetSec ?? cat?.targetSec, 10, 600, 45);
      }
      if (ss) exObj.ss = ss;
      exercises.push(exObj);
    }

    if (exercises.length > 0) {
      workouts.push({
        id,
        title: cleanStr(w.title, 26, id),
        warmupSec: clampInt(w.warmupSec, 0, 3600, warmupSec),
        cooldownSec: clampInt(w.cooldownSec, 0, 3600, cooldownSec),
        transitionRestSec: clampInt(w.transitionRestSec, 0, 600, transitionRestSec),
        exercises
      });
    }
  }

  if (workouts.length === 0) {
    return { ok: false, error: "At least one workout with exercises is required" };
  }

  const shareBundle = {
    version: 2,
    goal,
    defaultRestSec,
    transitionRestSec,
    warmupSec,
    cooldownSec,
    catalog,
    workouts
  };

  // Build compact Watch bundle strictly < MAX_WATCH_BYTES (7800 B)
  // First strip optional default values from catalog, then trim catalog if needed
  let watchCatalog = catalog.map((c) => {
    const o = { id: c.id, name: c.name, group: c.group, weight: c.weight };
    if (c.uni) o.uni = true;
    if (c.bw) o.bw = true;
    if (c.timed) {
      o.timed = true;
      o.targetSec = c.targetSec;
    }
    return o;
  });

  let watchBundle = {
    version: 2,
    goal,
    defaultRestSec,
    transitionRestSec,
    catalog: watchCatalog,
    workouts
  };

  let watchJson = JSON.stringify(watchBundle);
  while (Buffer.byteLength(watchJson, "utf8") > MAX_WATCH_BYTES && watchCatalog.length > 0) {
    watchCatalog = watchCatalog.slice(0, Math.floor(watchCatalog.length / 2));
    watchBundle = { ...watchBundle, catalog: watchCatalog };
    watchJson = JSON.stringify(watchBundle);
  }

  const byteSize = Buffer.byteLength(watchJson, "utf8");
  if (byteSize > MAX_WATCH_BYTES) {
    return {
      ok: false,
      error: `Workouts exceed Garmin Connect IQ 8 KB limit (${byteSize} bytes). Reduce workouts or exercises.`
    };
  }

  return {
    ok: true,
    watchBundle,
    watchJson,
    shareBundle,
    byteSize,
    workoutCount: workouts.length
  };
}
