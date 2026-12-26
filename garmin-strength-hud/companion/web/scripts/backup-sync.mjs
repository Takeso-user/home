#!/usr/bin/env node
/**
 * Strength HUD — Automated Backup & Restore CLI (zero dependencies)
 *
 * Usage:
 *   # Download a timestamped backup into ./backups/ (keeps last 30 files):
 *   ADMIN_API_KEY=... node scripts/backup-sync.mjs
 *
 *   # Custom target URL / output directory / retention count:
 *   BACKUP_URL=https://strengthhud.link BACKUP_DIR=./backups KEEP_COUNT=30 ADMIN_API_KEY=... node scripts/backup-sync.mjs
 *
 *   # Restore a backup file into the active storage (e.g. when migrating Railway Volume -> Firestore):
 *   ADMIN_API_KEY=... node scripts/backup-sync.mjs --restore ./backups/strength-hud-backup-2026-12-26.json
 */
import fs from "node:fs/promises";
import path from "node:path";

const baseUrl = (process.env.BACKUP_URL || "https://strengthhud.link").replace(/\/$/, "");
const adminKey = process.env.ADMIN_API_KEY || "";
const backupDir = path.resolve(process.env.BACKUP_DIR || path.join(process.cwd(), "backups"));
const keepCount = Math.max(1, Number(process.env.KEEP_COUNT || 30));

if (!adminKey) {
  console.error("Error: ADMIN_API_KEY environment variable is required.");
  process.exit(1);
}

const restoreIdx = process.argv.indexOf("--restore");
if (restoreIdx !== -1) {
  const filePath = process.argv[restoreIdx + 1];
  if (!filePath) {
    console.error("Usage: node scripts/backup-sync.mjs --restore <backup-file.json>");
    process.exit(1);
  }
  const raw = await fs.readFile(path.resolve(filePath), "utf8");
  const snapshot = JSON.parse(raw);
  const res = await fetch(`${baseUrl}/v1/admin/restore`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Admin-Key": adminKey
    },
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

// Download snapshot
const res = await fetch(`${baseUrl}/v1/admin/backup`, {
  headers: { "X-Admin-Key": adminKey }
});
const data = await res.json();
if (!res.ok) {
  console.error(`Backup failed (${res.status}):`, data);
  process.exit(1);
}

await fs.mkdir(backupDir, { recursive: true });
const stamp = new Date().toISOString().replace(/[:.]/g, "-");
const outFile = path.join(backupDir, `strength-hud-backup-${stamp}.json`);
await fs.writeFile(outFile, JSON.stringify(data, null, 2), "utf8");
console.log(`Backup saved: ${outFile} (${data.count} records, storage=${data.storage})`);

// Rotate old backups (keep newest keepCount)
const files = (await fs.readdir(backupDir))
  .filter((f) => f.startsWith("strength-hud-backup-") && f.endsWith(".json"))
  .sort();
if (files.length > keepCount) {
  const toDelete = files.slice(0, files.length - keepCount);
  for (const f of toDelete) {
    await fs.unlink(path.join(backupDir, f));
  }
  console.log(`Rotated ${toDelete.length} old backup(s), keeping ${keepCount}.`);
}
