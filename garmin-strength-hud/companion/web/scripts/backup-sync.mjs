#!/usr/bin/env node
/**
 * Strength HUD — Incremental Deduplicated Backup & Restore CLI (zero dependencies)
 *
 * How incremental backup works:
 *   - `latest.json`       Always holds the latest full state (1-file instant restore).
 *   - `manifest.json`     Tracks per-record SHA-256 hashes + overall stateHash.
 *   - `base-<ts>.json`    Initial full baseline snapshot (created once on first run).
 *   - `deltas/delta-<ts>.json`  Only added / updated / deleted keys when data actually changed.
 *   - If nothing changed since the previous run, NO new file is created!
 *
 * Usage:
 *   ADMIN_API_KEY=... node scripts/backup-sync.mjs
 *   ADMIN_API_KEY=... node scripts/backup-sync.mjs --restore ./backups/latest.json
 *   node scripts/backup-sync.mjs --env-file ~/.config/strength-hud/backup.env
 */
import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";

function stableStringify(value) {
  if (value === null || typeof value !== "object") return JSON.stringify(value);
  if (Array.isArray(value)) return `[${value.map(stableStringify).join(",")}]`;
  const keys = Object.keys(value).sort();
  return `{${keys.map((k) => `${JSON.stringify(k)}:${stableStringify(value[k])}`).join(",")}}`;
}

function sha256(str) {
  return crypto.createHash("sha256").update(str, "utf8").digest("hex");
}

function hashRecords(records) {
  const perKey = {};
  const keys = Object.keys(records).sort();
  for (const k of keys) {
    perKey[k] = sha256(stableStringify(records[k]));
  }
  const stateHash = sha256(keys.map((k) => `${k}:${perKey[k]}`).join("\n"));
  return { perKey, stateHash };
}

async function loadOptionalEnvFile(envFilePath) {
  if (!envFilePath) return;
  try {
    const raw = await fs.readFile(path.resolve(envFilePath), "utf8");
    for (const line of raw.split(/\r?\n/)) {
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith("#")) continue;
      const eq = trimmed.indexOf("=");
      if (eq === -1) continue;
      const k = trimmed.slice(0, eq).trim();
      const v = trimmed.slice(eq + 1).trim().replace(/^["']|["']$/g, "");
      if (k && !process.env[k]) process.env[k] = v;
    }
  } catch (err) {
    if (err?.code !== "ENOENT") throw err;
  }
}

async function atomicWriteJson(filePath, obj) {
  await fs.mkdir(path.dirname(filePath), { recursive: true });
  const tmp = `${filePath}.${crypto.randomBytes(4).toString("hex")}.tmp`;
  await fs.writeFile(tmp, JSON.stringify(obj, null, 2), "utf8");
  await fs.rename(tmp, filePath);
}

async function readJsonOrNull(filePath) {
  try {
    return JSON.parse(await fs.readFile(filePath, "utf8"));
  } catch (err) {
    if (err?.code === "ENOENT") return null;
    throw err;
  }
}

export async function runIncrementalBackup({ baseUrl, adminKey, backupDir, keepDeltas = 90, fetchImpl = fetch }) {
  const res = await fetchImpl(`${baseUrl.replace(/\/$/, "")}/v1/admin/backup`, {
    headers: { "X-Admin-Key": adminKey }
  });
  const data = await res.json();
  if (!res.ok) {
    throw new Error(`Backup failed (${res.status}): ${data?.error || "unknown error"}`);
  }

  const records = data.records || {};
  const { perKey, stateHash } = hashRecords(records);
  const nowIso = data.exportedAt || new Date().toISOString();
  const stamp = nowIso.replace(/[:.]/g, "-");

  await fs.mkdir(backupDir, { recursive: true });
  const manifestPath = path.join(backupDir, "manifest.json");
  const latestPath = path.join(backupDir, "latest.json");
  const prevManifest = await readJsonOrNull(manifestPath);

  // Zero-duplication check: identical state -> skip writing any new snapshot/delta
  if (prevManifest && prevManifest.stateHash === stateHash) {
    prevManifest.lastCheckedAt = nowIso;
    await atomicWriteJson(manifestPath, prevManifest);
    return {
      changed: false,
      count: Object.keys(records).length,
      stateHash,
      message: `No changes (${Object.keys(records).length} records, hash=${stateHash.slice(0, 10)}) — skipped.`
    };
  }

  let outFile;
  let addedCount = 0;
  let updatedCount = 0;
  let deletedCount = 0;

  if (!prevManifest) {
    // First run: write full baseline snapshot
    outFile = path.join(backupDir, `base-${stamp}.json`);
    await atomicWriteJson(outFile, {
      version: 1,
      type: "base",
      exportedAt: nowIso,
      storage: data.storage,
      stateHash,
      count: Object.keys(records).length,
      records
    });
    addedCount = Object.keys(records).length;
  } else {
    // Subsequent run with changes: compute & write ONLY the incremental delta
    const prevHashes = prevManifest.perKey || {};
    const added = {};
    const updated = {};
    const deleted = [];

    for (const [k, h] of Object.entries(perKey)) {
      if (!(k in prevHashes)) {
        added[k] = records[k];
        addedCount++;
      } else if (prevHashes[k] !== h) {
        updated[k] = records[k];
        updatedCount++;
      }
    }
    for (const k of Object.keys(prevHashes)) {
      if (!(k in perKey)) {
        deleted.push(k);
        deletedCount++;
      }
    }

    const deltasDir = path.join(backupDir, "deltas");
    outFile = path.join(deltasDir, `delta-${stamp}.json`);
    await atomicWriteJson(outFile, {
      version: 1,
      type: "delta",
      exportedAt: nowIso,
      storage: data.storage,
      baseHash: prevManifest.stateHash,
      stateHash,
      summary: { added: addedCount, updated: updatedCount, deleted: deletedCount },
      added,
      updated,
      deleted
    });

    // Rotate old delta files beyond keepDeltas
    const files = (await fs.readdir(deltasDir))
      .filter((f) => f.startsWith("delta-") && f.endsWith(".json"))
      .sort();
    if (files.length > keepDeltas) {
      for (const old of files.slice(0, files.length - keepDeltas)) {
        await fs.unlink(path.join(deltasDir, old));
      }
    }
  }

  // Always update latest.json (1-file instant restore) & manifest.json
  await atomicWriteJson(latestPath, {
    version: 1,
    type: "latest",
    exportedAt: nowIso,
    storage: data.storage,
    stateHash,
    count: Object.keys(records).length,
    records
  });

  await atomicWriteJson(manifestPath, {
    version: 1,
    stateHash,
    storage: data.storage,
    count: Object.keys(records).length,
    lastChangedAt: nowIso,
    lastCheckedAt: nowIso,
    perKey
  });

  return {
    changed: true,
    outFile,
    stateHash,
    addedCount,
    updatedCount,
    deletedCount,
    count: Object.keys(records).length,
    message: `Saved ${path.basename(outFile)} (+${addedCount} ~${updatedCount} -${deletedCount}, total=${Object.keys(records).length})`
  };
}

// CLI entrypoint
const isMain = process.argv[1] && path.resolve(process.argv[1]) === path.resolve(new URL(import.meta.url).pathname);
if (isMain) {
  const envFileIdx = process.argv.indexOf("--env-file");
  if (envFileIdx !== -1 && process.argv[envFileIdx + 1]) {
    await loadOptionalEnvFile(process.argv[envFileIdx + 1]);
  } else {
    const homeDir = process.env.HOME || "";
    if (homeDir) await loadOptionalEnvFile(path.join(homeDir, ".config", "strength-hud", "backup.env"));
  }

  const baseUrl = (process.env.BACKUP_URL || "https://strengthhud.link").replace(/\/$/, "");
  const adminKey = process.env.ADMIN_API_KEY || "";
  const backupDir = path.resolve(process.env.BACKUP_DIR || path.join(process.cwd(), "backups"));
  const keepDeltas = Math.max(1, Number(process.env.KEEP_DELTAS || 90));

  if (!adminKey) {
    console.error("Error: ADMIN_API_KEY is required (set env var or ~/.config/strength-hud/backup.env).");
    process.exit(1);
  }

  const restoreIdx = process.argv.indexOf("--restore");
  if (restoreIdx !== -1) {
    const filePath = process.argv[restoreIdx + 1];
    if (!filePath) {
      console.error("Usage: node scripts/backup-sync.mjs --restore <latest.json|base-*.json>");
      process.exit(1);
    }
    const snapshot = JSON.parse(await fs.readFile(path.resolve(filePath), "utf8"));
    const res = await fetch(`${baseUrl}/v1/admin/restore`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Admin-Key": adminKey },
      body: JSON.stringify({ records: snapshot.records || snapshot })
    });
    const data = await res.json();
    if (!res.ok) {
      console.error(`Restore failed (${res.status}):`, data);
      process.exit(1);
    }
    console.log(`Restored ${data.restored} record(s) into storage '${data.storage}' at ${data.restoredAt}`);
    process.exit(0);
  }

  const result = await runIncrementalBackup({ baseUrl, adminKey, backupDir, keepDeltas });
  console.log(result.message);
}
