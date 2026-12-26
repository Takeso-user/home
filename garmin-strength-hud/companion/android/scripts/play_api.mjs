#!/usr/bin/env node
/**
 * Zero-dependency Google Play Android Publisher API v3 CLI for Strength HUD.
 * Authenticates via Service Account JSON (RS256 JWT -> OAuth2 access token).
 *
 * Usage:
 *   GOOGLE_PLAY_JSON_PATH=/path/to/sa.json node scripts/play_api.mjs --status
 *   GOOGLE_PLAY_JSON_PATH=/path/to/sa.json node scripts/play_api.mjs --upload app/build/outputs/bundle/release/app-release.aab --track internal
 */
import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";

const PACKAGE_NAME = process.env.ANDROID_PACKAGE_NAME || "pl.sergiuszmalcew.strengthhud";
const SA_PATH = process.env.GOOGLE_PLAY_JSON_PATH || "";

if (!SA_PATH) {
  console.error("✗ GOOGLE_PLAY_JSON_PATH is required (loaded from macOS Keychain via upload_GPConsole.sh).");
  process.exit(1);
}

const sa = JSON.parse(await fs.readFile(SA_PATH, "utf8"));

async function getAccessToken() {
  const now = Math.floor(Date.now() / 1000);
  const b64url = (obj) => Buffer.from(JSON.stringify(obj), "utf8").toString("base64url");
  const header = b64url({ alg: "RS256", typ: "JWT" });
  const claim = b64url({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/androidpublisher",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600
  });
  const sig = crypto.sign("RSA-SHA256", Buffer.from(`${header}.${claim}`, "utf8"), sa.private_key).toString("base64url");
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: `grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=${encodeURIComponent(`${header}.${claim}.${sig}`)}`
  });
  const data = await res.json();
  if (!res.ok) throw new Error(`Google OAuth failed (${res.status}): ${JSON.stringify(data)}`);
  return data.access_token;
}

const BASE = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(PACKAGE_NAME)}`;
const UPLOAD_BASE = `https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/${encodeURIComponent(PACKAGE_NAME)}`;

async function apiFetch(token, url, opts = {}) {
  const res = await fetch(url, {
    ...opts,
    headers: { Authorization: `Bearer ${token}`, ...(opts.headers || {}) }
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch {}
  return { ok: res.ok, status: res.status, json, text };
}

const token = await getAccessToken();

// Create an edit transaction
const editRes = await apiFetch(token, `${BASE}/edits`, {
  method: "POST",
  headers: { "Content-Type": "application/json" },
  body: "{}"
});
if (!editRes.ok) {
  if (editRes.status === 404) {
    console.log(`ℹ️  App '${PACKAGE_NAME}' is not yet created in Google Play Console.`);
    console.log("   Create it once in Play Console (All apps → Create app), upload the first AAB manually,");
    console.log("   and all subsequent publishes & status checks will work automatically via API.");
    process.exit(0);
  }
  console.error(`✗ Failed to open Play Console edit (${editRes.status}):`, editRes.json || editRes.text);
  process.exit(1);
}
const editId = editRes.json.id;

const isStatus = process.argv.includes("--status");
const uploadIdx = process.argv.indexOf("--upload");
const trackIdx = process.argv.indexOf("--track");
const track = (trackIdx !== -1 && process.argv[trackIdx + 1]) ? process.argv[trackIdx + 1] : "internal";

if (isStatus || uploadIdx === -1) {
  console.log(`📊 Google Play Console Live Status — ${PACKAGE_NAME}`);
  const tracksRes = await apiFetch(token, `${BASE}/edits/${editId}/tracks`);
  await apiFetch(token, `${BASE}/edits/${editId}`, { method: "DELETE" });
  if (!tracksRes.ok) {
    console.error(`✗ Failed to fetch tracks (${tracksRes.status}):`, tracksRes.json || tracksRes.text);
    process.exit(1);
  }
  const tracks = tracksRes.json?.tracks || [];
  if (tracks.length === 0) {
    console.log("  No tracks/releases published yet.");
  } else {
    for (const t of tracks) {
      console.log(`\n  Track: ${t.track}`);
      for (const rel of t.releases || []) {
        const codes = (rel.versionCodes || []).join(", ");
        console.log(`    • ${rel.name || "(unnamed)"} | status=${rel.status} | versionCodes=[${codes}]`);
      }
    }
  }
  process.exit(0);
}

const aabPath = path.resolve(process.argv[uploadIdx + 1]);
const aabBuf = await fs.readFile(aabPath);
console.log(`▶ Uploading ${path.basename(aabPath)} (${(aabBuf.length / (1024 * 1024)).toFixed(2)} MB) to track '${track}'...`);

const upRes = await apiFetch(token, `${UPLOAD_BASE}/edits/${editId}/bundles?uploadType=media`, {
  method: "POST",
  headers: { "Content-Type": "application/octet-stream" },
  body: aabBuf
});
if (!upRes.ok) {
  await apiFetch(token, `${BASE}/edits/${editId}`, { method: "DELETE" });
  console.error(`✗ AAB upload failed (${upRes.status}):`, upRes.json || upRes.text);
  process.exit(1);
}
const versionCode = upRes.json.versionCode;
console.log(`✓ Uploaded AAB (versionCode=${versionCode})`);

const putTrack = async (status) =>
  apiFetch(token, `${BASE}/edits/${editId}/tracks/${encodeURIComponent(track)}`, {
    method: "PUT",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      track,
      releases: [{ versionCodes: [String(versionCode)], status }]
    })
  });

let trackRes = await putTrack("completed");
let finalStatus = "completed";
if (!trackRes.ok && String(trackRes.text || "").toLowerCase().includes("draft")) {
  // Brand-new draft apps on Google Play only allow 'draft' release status until first review
  trackRes = await putTrack("draft");
  finalStatus = "draft";
}
if (!trackRes.ok) {
  await apiFetch(token, `${BASE}/edits/${editId}`, { method: "DELETE" });
  console.error(`✗ Updating track '${track}' failed (${trackRes.status}):`, trackRes.json || trackRes.text);
  process.exit(1);
}

const commitRes = await apiFetch(token, `${BASE}/edits/${editId}:commit`, { method: "POST" });
if (!commitRes.ok) {
  console.error(`✗ Commit failed (${commitRes.status}):`, commitRes.json || commitRes.text);
  process.exit(1);
}

console.log(`🎉 Published versionCode=${versionCode} to Google Play track '${track}' (status=${finalStatus})!`);
