import crypto from "node:crypto";
import http from "node:http";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import {
  generateEditToken,
  generateSyncCode,
  MAX_SHARE_BYTES,
  normalizeSyncCode,
  validateAndNormalizeBundle
} from "./schema.mjs";
import { createStorageFromEnv } from "./storage.mjs";
import { verifyFirebaseToken } from "./firebaseAuth.mjs";
import { createBackupBucketFromEnv, IncrementalBackupManager } from "./backupScheduler.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PUBLIC_DIR = path.resolve(__dirname, "../public");
const PAIR_CODE_TTL_MS = 15 * 60 * 1000; // 15 minutes
const MAX_CLOUD_LOGS = 200;

const MIME_TYPES = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".mjs": "application/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".webmanifest": "application/manifest+json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".webp": "image/webp",
  ".jpg": "image/jpeg"
};

function sendJson(res, status, obj, extraHeaders = {}) {
  const body = JSON.stringify(obj);
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Edit-Token, X-Signature, X-Billing-Signature",
    ...extraHeaders
  });
  res.end(body);
}

function sendRawJson(res, status, rawJson) {
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    "Access-Control-Allow-Origin": "*"
  });
  res.end(rawJson);
}

async function readRawBody(req, maxBytes = MAX_SHARE_BYTES) {
  const chunks = [];
  let total = 0;
  for await (const chunk of req) {
    total += chunk.length;
    if (total > maxBytes) {
      const err = new Error("Payload too large");
      err.statusCode = 413;
      throw err;
    }
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}

async function readJsonBody(req, maxBytes = MAX_SHARE_BYTES) {
  const raw = await readRawBody(req, maxBytes);
  const text = raw.toString("utf8");
  if (!text.trim()) {
    const err = new Error("Empty request body");
    err.statusCode = 400;
    throw err;
  }
  try {
    return JSON.parse(text);
  } catch {
    const err = new Error("Invalid JSON body");
    err.statusCode = 400;
    throw err;
  }
}

function sanitizeWatchId(raw) {
  if (typeof raw !== "string") return "";
  const cleaned = raw.trim().replace(/[^A-Za-z0-9_-]/g, "");
  return cleaned.length >= 8 && cleaned.length <= 80 ? cleaned : "";
}

function sanitizeWorkspaceId(raw) {
  if (typeof raw !== "string") return "";
  const cleaned = raw.trim().replace(/[^A-Za-z0-9_-]/g, "");
  return cleaned.length >= 6 && cleaned.length <= 64 ? cleaned : "";
}

function verifyHmacSignature(rawBuf, secret, signatureHeader) {
  if (!secret || !signatureHeader) return false;
  const provided = String(signatureHeader).trim().replace(/^sha256=/i, "");
  const expected = crypto.createHmac("sha256", secret).update(rawBuf).digest("hex");
  const a = Buffer.from(provided, "utf8");
  const b = Buffer.from(expected, "utf8");
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}

async function getLicenseForWatch(store, watchId, freeBetaMode = false) {
  const record = await store.getJson(`licenses/${watchId}`);
  if (record && record.pro === true) {
    return { pro: true, plan: record.plan || "lifetime", updatedAt: record.updatedAt || null };
  }
  if (freeBetaMode) {
    return { pro: true, plan: "beta_free", updatedAt: null };
  }
  return { pro: false, plan: "free", updatedAt: null };
}

async function serveStaticFile(res, relPath) {
  const safePath = path.normalize(relPath).replace(/^(\.\.[/\\])+/, "");
  const fullPath = path.join(PUBLIC_DIR, safePath);
  if (!fullPath.startsWith(PUBLIC_DIR)) {
    res.writeHead(403);
    res.end("Forbidden");
    return;
  }
  try {
    const data = await fs.readFile(fullPath);
    const ext = path.extname(fullPath);
    const cacheHeader = ext === ".webp" ? "public, max-age=604800" : "no-cache";
    res.writeHead(200, {
      "Content-Type": MIME_TYPES[ext] || "application/octet-stream",
      "Cache-Control": cacheHeader
    });
    res.end(data);
  } catch {
    res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("Not Found");
  }
}

export function createAppServer({
  storage,
  firebaseProjectId = process.env.FIREBASE_PROJECT_ID || "",
  billingWebhookSecret = process.env.BILLING_WEBHOOK_SECRET || "",
  proCheckoutUrl = process.env.PRO_CHECKOUT_URL || "",
  adminApiKey = process.env.ADMIN_API_KEY || "",
  freeBetaMode = process.env.FREE_BETA_MODE === "true",
  backupBucket = createBackupBucketFromEnv(),
  enableBackupScheduler = false,
  tokenVerifier = null
} = {}) {
  const store = storage || createStorageFromEnv();
  const backupManager = new IncrementalBackupManager({ store, bucket: backupBucket });
  if (enableBackupScheduler && backupBucket) {
    backupManager.start();
  }

  const server = http.createServer(async (req, res) => {
    const method = req.method || "GET";
    const urlObj = new URL(req.url || "/", `http://${req.headers.host || "localhost"}`);
    const pathname = urlObj.pathname;

    if (method === "OPTIONS") {
      res.writeHead(204, {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Edit-Token, X-Signature, X-Billing-Signature"
      });
      res.end();
      return;
    }

    try {
      // 1. Health & Web Config
      if ((method === "GET" || method === "HEAD") && pathname === "/health") {
        sendJson(res, 200, {
          ok: true,
          service: "strength-hud-sync",
          version: "2.1.0",
          storage: store.name,
          firebaseAuth: Boolean(firebaseProjectId || tokenVerifier),
          billingWebhook: Boolean(billingWebhookSecret),
          freeBetaMode: Boolean(freeBetaMode),
          backup: backupManager.getStatus()
        });
        return;
      }

      if (method === "GET" && pathname === "/v1/config") {
        sendJson(res, 200, {
          version: "2.1.0",
          checkoutUrl: proCheckoutUrl
        });
        return;
      }

      // =========================================================================
      // WATCH-FIRST HARDWARE PAIRING & BIDIRECTIONAL CLOUD SYNC (v2.1)
      // =========================================================================

      // 2a. POST /v1/watch/pair/start -> Watch sends hardware uniqueIdentifier, gets 6-char pairCode
      if (method === "POST" && pathname === "/v1/watch/pair/start") {
        const body = await readJsonBody(req);
        const watchId = sanitizeWatchId(body.watchId);
        if (!watchId) {
          sendJson(res, 400, { error: "Valid watchId required" });
          return;
        }

        let pairCode = "";
        for (let i = 0; i < 5; i++) {
          const candidate = generateSyncCode(6);
          const existing = await store.getJson(`pairs/${candidate}`);
          if (!existing || existing.expiresAt < Date.now()) {
            pairCode = candidate;
            break;
          }
        }
        if (!pairCode) pairCode = generateSyncCode(6);

        const expiresAt = Date.now() + PAIR_CODE_TTL_MS;
        await store.putJson(`pairs/${pairCode}`, {
          pairCode,
          watchId,
          expiresAt,
          createdAt: new Date().toISOString()
        });

        const watchLink = await store.getJson(`watches/${watchId}`);
        const license = await getLicenseForWatch(store, watchId, freeBetaMode);

        sendJson(res, 200, {
          pairCode,
          expiresAt,
          paired: Boolean(watchLink && watchLink.workspaceId),
          workspaceId: watchLink?.workspaceId || null,
          license
        });
        return;
      }

      // 2b. POST /v1/watch/pair/claim -> Web / iOS / Android binds pairCode OR BLE watchId to workspaceId
      if (method === "POST" && pathname === "/v1/watch/pair/claim") {
        const body = await readJsonBody(req);
        const pairCode = normalizeSyncCode(body.pairCode || "");
        let watchId = sanitizeWatchId(body.watchId || "");

        if (pairCode.length >= 6) {
          const pairRec = await store.getJson(`pairs/${pairCode}`);
          if (!pairRec || !pairRec.watchId || pairRec.expiresAt < Date.now()) {
            sendJson(res, 404, { error: "Pairing code expired or not found" });
            return;
          }
          watchId = sanitizeWatchId(pairRec.watchId);
        }

        if (!watchId) {
          sendJson(res, 400, { error: "Provide a valid pairCode or watchId" });
          return;
        }

        const reqWsId = sanitizeWorkspaceId(body.workspaceId || "");
        const reqToken = String(req.headers["x-edit-token"] || body.editToken || "");

        let workspaceId = "";
        let editToken = "";

        if (reqWsId) {
          const existingWs = await store.getJson(`workspaces/${reqWsId}`);
          if (existingWs && existingWs.editToken === reqToken) {
            workspaceId = reqWsId;
            editToken = existingWs.editToken;
          }
        }

        if (!workspaceId) {
          // Reuse existing workspace bound to this watch if caller doesn't own one yet, or mint new
          const prevLink = await store.getJson(`watches/${watchId}`);
          if (prevLink && prevLink.workspaceId) {
            const prevWs = await store.getJson(`workspaces/${prevLink.workspaceId}`);
            if (prevWs && (!reqWsId || prevWs.editToken === reqToken)) {
              workspaceId = prevWs.workspaceId;
              editToken = prevWs.editToken;
            }
          }
        }

        if (!workspaceId) {
          workspaceId = `ws_${generateSyncCode(8).toLowerCase()}`;
          editToken = generateEditToken();
          await store.putJson(`workspaces/${workspaceId}`, {
            workspaceId,
            editToken,
            watchIds: [watchId],
            createdAt: new Date().toISOString(),
            updatedAt: new Date().toISOString()
          });
        } else {
          const ws = await store.getJson(`workspaces/${workspaceId}`);
          const list = Array.isArray(ws.watchIds) ? ws.watchIds : [];
          if (!list.includes(watchId)) list.push(watchId);
          ws.watchIds = list;
          ws.updatedAt = new Date().toISOString();
          await store.putJson(`workspaces/${workspaceId}`, ws);
        }

        await store.putJson(`watches/${watchId}`, {
          watchId,
          workspaceId,
          linkedAt: new Date().toISOString()
        });

        // Migrate any pre-pairing cloud logs sent by this watch into the workspace
        const orphanLogs = await store.getJson(`watch_logs/${watchId}`);
        if (orphanLogs && Array.isArray(orphanLogs.logs) && orphanLogs.logs.length > 0) {
          const wsLogsRec = (await store.getJson(`workspace_logs/${workspaceId}`)) || { workspaceId, logs: [] };
          const seen = new Set(wsLogsRec.logs.map((l) => l.logId));
          for (const l of orphanLogs.logs) {
            if (l && l.logId && !seen.has(l.logId)) {
              wsLogsRec.logs.unshift(l);
              seen.add(l.logId);
            }
          }
          wsLogsRec.logs = wsLogsRec.logs.slice(0, MAX_CLOUD_LOGS);
          await store.putJson(`workspace_logs/${workspaceId}`, wsLogsRec);
        }

        const license = await getLicenseForWatch(store, watchId, freeBetaMode);
        sendJson(res, 200, {
          workspaceId,
          editToken,
          watchId,
          license
        });
        return;
      }

      // 2c. GET / POST /v1/workspace/:workspaceId/plans -> Companion pulls or pushes plans for its paired watch
      const wsPlansMatch = pathname.match(/^\/v1\/workspace\/([A-Za-z0-9_-]{6,64})\/plans$/);
      if (method === "GET" && wsPlansMatch) {
        const workspaceId = wsPlansMatch[1];
        const ws = await store.getJson(`workspaces/${workspaceId}`);
        const providedToken = String(req.headers["x-edit-token"] || urlObj.searchParams.get("editToken") || "");
        if (!ws || !providedToken || ws.editToken !== providedToken) {
          sendJson(res, 401, { error: "Invalid workspace edit token" });
          return;
        }
        sendJson(res, 200, {
          ok: true,
          workspaceId,
          bundle: ws.shareBundle || ws.watchBundle || null,
          updatedAt: ws.updatedAt || null
        });
        return;
      }
      if (method === "POST" && wsPlansMatch) {
        const workspaceId = wsPlansMatch[1];
        const ws = await store.getJson(`workspaces/${workspaceId}`);
        const providedToken = String(req.headers["x-edit-token"] || "");
        if (!ws || !providedToken || ws.editToken !== providedToken) {
          sendJson(res, 401, { error: "Invalid workspace edit token" });
          return;
        }

        const body = await readJsonBody(req);
        const validation = validateAndNormalizeBundle(body);
        if (!validation.ok) {
          sendJson(res, 400, { error: validation.error });
          return;
        }

        const updatedAt = new Date().toISOString();
        ws.watchBundle = validation.watchBundle;
        ws.shareBundle = validation.shareBundle;
        ws.byteSize = validation.byteSize;
        ws.workoutCount = validation.workoutCount;
        ws.updatedAt = updatedAt;
        await store.putJson(`workspaces/${workspaceId}`, ws);

        sendJson(res, 200, {
          ok: true,
          workspaceId,
          byteSize: validation.byteSize,
          workoutCount: validation.workoutCount,
          updatedAt
        });
        return;
      }

      // 2d. GET /v1/workspace/:workspaceId/logs -> Companion fetches cloud workout logs pushed by watch
      const wsLogsMatch = pathname.match(/^\/v1\/workspace\/([A-Za-z0-9_-]{6,64})\/logs$/);
      if (method === "GET" && wsLogsMatch) {
        const workspaceId = wsLogsMatch[1];
        const ws = await store.getJson(`workspaces/${workspaceId}`);
        const providedToken = String(req.headers["x-edit-token"] || urlObj.searchParams.get("editToken") || "");
        if (!ws || !providedToken || ws.editToken !== providedToken) {
          sendJson(res, 401, { error: "Invalid workspace edit token" });
          return;
        }
        const logsRec = (await store.getJson(`workspace_logs/${workspaceId}`)) || { workspaceId, logs: [] };
        const watchLicenses = [];
        for (const wid of ws.watchIds || []) {
          watchLicenses.push({ watchId: wid, ...(await getLicenseForWatch(store, wid, freeBetaMode)) });
        }
        sendJson(res, 200, {
          workspaceId,
          logs: logsRec.logs,
          watches: watchLicenses
        });
        return;
      }

      // 2e. GET /v1/watch/sync?watchId=<id> -> Watch pulls compact v2 plans + license status
      if (method === "GET" && pathname === "/v1/watch/sync") {
        const watchId = sanitizeWatchId(urlObj.searchParams.get("watchId") || "");
        if (!watchId) {
          sendJson(res, 400, { error: "Valid watchId query param required" });
          return;
        }
        const license = await getLicenseForWatch(store, watchId, freeBetaMode);
        const watchLink = await store.getJson(`watches/${watchId}`);
        if (!watchLink || !watchLink.workspaceId) {
          sendJson(res, 404, { error: "Watch not paired yet", license });
          return;
        }
        const ws = await store.getJson(`workspaces/${watchLink.workspaceId}`);
        if (!ws || !ws.watchBundle) {
          sendJson(res, 404, { error: "No plans published to workspace yet", license });
          return;
        }
        const payload = { ...ws.watchBundle, license: { pro: license.pro, plan: license.plan } };
        sendRawJson(res, 200, JSON.stringify(payload));
        return;
      }

      // 2f. POST /v1/watch/log -> Watch uploads completed workout log directly to cloud
      if (method === "POST" && pathname === "/v1/watch/log") {
        const body = await readJsonBody(req);
        const watchId = sanitizeWatchId(body.watchId);
        const log = body.log;
        if (!watchId || !log || typeof log !== "object" || !log.logId) {
          sendJson(res, 400, { error: "Valid watchId and log object with logId required" });
          return;
        }

        const watchLink = await store.getJson(`watches/${watchId}`);
        const storageKey = watchLink?.workspaceId ? `workspace_logs/${watchLink.workspaceId}` : `watch_logs/${watchId}`;
        const rec = (await store.getJson(storageKey)) || { logs: [] };
        const cleanLog = { ...log, receivedAt: new Date().toISOString(), watchId };

        if (!rec.logs.some((item) => item && item.logId === cleanLog.logId)) {
          rec.logs.unshift(cleanLog);
          rec.logs = rec.logs.slice(0, MAX_CLOUD_LOGS);
          await store.putJson(storageKey, rec);
        }

        const license = await getLicenseForWatch(store, watchId, freeBetaMode);
        sendJson(res, 200, { ok: true, count: rec.logs.length, license });
        return;
      }

      // 2g. GET /v1/watch/license?watchId=<id> & POST /v1/billing/webhook (LemonSqueezy / Paddle MoR)
      if (method === "GET" && pathname === "/v1/watch/license") {
        const watchId = sanitizeWatchId(urlObj.searchParams.get("watchId") || "");
        if (!watchId) {
          sendJson(res, 400, { error: "Valid watchId required" });
          return;
        }
        const license = await getLicenseForWatch(store, watchId, freeBetaMode);
        sendJson(res, 200, { watchId, ...license });
        return;
      }

      if (method === "POST" && pathname === "/v1/billing/webhook") {
        if (!billingWebhookSecret) {
          sendJson(res, 503, { error: "Billing webhook secret not configured" });
          return;
        }
        const rawBuf = await readRawBody(req, 128 * 1024);
        const sig = req.headers["x-signature"] || req.headers["x-billing-signature"] || "";
        if (!verifyHmacSignature(rawBuf, billingWebhookSecret, sig)) {
          sendJson(res, 401, { error: "Invalid webhook signature" });
          return;
        }

        let evt;
        try {
          evt = JSON.parse(rawBuf.toString("utf8"));
        } catch {
          sendJson(res, 400, { error: "Invalid webhook JSON" });
          return;
        }

        const eventName = String(evt.meta?.event_name || evt.event_type || evt.event || "order_created").toLowerCase();
        const rawWatchId =
          evt.meta?.custom_data?.watchId ||
          evt.data?.custom_data?.watchId ||
          evt.custom_data?.watchId ||
          evt.watchId ||
          "";
        const watchId = sanitizeWatchId(rawWatchId);
        if (!watchId) {
          sendJson(res, 400, { error: "Missing custom_data.watchId in webhook payload" });
          return;
        }

        const isRevoke = eventName.includes("refund");
        const licenseRecord = {
          watchId,
          pro: !isRevoke,
          plan: isRevoke ? "revoked" : "lifetime",
          orderId: String(evt.data?.id || evt.orderId || ""),
          eventName,
          updatedAt: new Date().toISOString()
        };
        await store.putJson(`licenses/${watchId}`, licenseRecord);

        sendJson(res, 200, { ok: true, watchId, pro: licenseRecord.pro, plan: licenseRecord.plan });
        return;
      }

      // 2h. POST /v1/admin/license -> Secure QA / Beta Tester Pro toggle (requires X-Admin-Key matching ADMIN_API_KEY)
      if (method === "POST" && pathname === "/v1/admin/license") {
        if (!adminApiKey) {
          sendJson(res, 503, { error: "Admin API key not configured" });
          return;
        }
        const providedKey = String(req.headers["x-admin-key"] || "");
        const a = Buffer.from(providedKey, "utf8");
        const b = Buffer.from(adminApiKey, "utf8");
        if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
          sendJson(res, 401, { error: "Invalid admin key" });
          return;
        }
        const body = await readJsonBody(req);
        const watchId = sanitizeWatchId(body.watchId);
        if (!watchId) {
          sendJson(res, 400, { error: "Valid watchId required" });
          return;
        }
        const pro = Boolean(body.pro);
        const plan = typeof body.plan === "string" && body.plan.trim()
          ? body.plan.trim().slice(0, 24)
          : (pro ? "qa_tester" : "free");
        const record = {
          watchId,
          pro,
          plan,
          note: typeof body.note === "string" ? body.note.slice(0, 80) : "",
          updatedAt: new Date().toISOString()
        };
        await store.putJson(`licenses/${watchId}`, record);
        sendJson(res, 200, { ok: true, watchId, pro, plan, updatedAt: record.updatedAt });
        return;
      }

      // 2i. GET /v1/admin/backup -> Full JSON snapshot of persistent records (requires X-Admin-Key)
      if (method === "GET" && pathname === "/v1/admin/backup") {
        if (!adminApiKey) {
          sendJson(res, 503, { error: "Admin API key not configured" });
          return;
        }
        const providedKey = String(req.headers["x-admin-key"] || "");
        const a = Buffer.from(providedKey, "utf8");
        const b = Buffer.from(adminApiKey, "utf8");
        if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
          sendJson(res, 401, { error: "Invalid admin key" });
          return;
        }
        if (typeof store.listKeys !== "function") {
          sendJson(res, 501, { error: `Storage adapter '${store.name}' does not support listing keys` });
          return;
        }
        const prefixes = ["workspaces/", "watches/", "licenses/", "bundles/", "workspace_logs/", "watch_logs/", "users/"];
        const records = {};
        for (const p of prefixes) {
          const keys = await store.listKeys(p);
          for (const k of keys) {
            const val = await store.getJson(k);
            if (val !== null) records[k] = val;
          }
        }
        sendJson(res, 200, {
          ok: true,
          version: 1,
          exportedAt: new Date().toISOString(),
          storage: store.name,
          count: Object.keys(records).length,
          records
        });
        return;
      }

      // 2j. POST /v1/admin/restore -> Restore a backup snapshot into active storage (requires X-Admin-Key)
      if (method === "POST" && pathname === "/v1/admin/restore") {
        if (!adminApiKey) {
          sendJson(res, 503, { error: "Admin API key not configured" });
          return;
        }
        const providedKey = String(req.headers["x-admin-key"] || "");
        const a = Buffer.from(providedKey, "utf8");
        const b = Buffer.from(adminApiKey, "utf8");
        if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
          sendJson(res, 401, { error: "Invalid admin key" });
          return;
        }
        const body = await readJsonBody(req);
        const records = body?.records;
        if (!records || typeof records !== "object" || Array.isArray(records)) {
          sendJson(res, 400, { error: "Body must contain records object" });
          return;
        }
        const allowedPrefixes = ["workspaces/", "watches/", "licenses/", "bundles/", "workspace_logs/", "watch_logs/", "users/"];
        let restored = 0;
        for (const [k, v] of Object.entries(records)) {
          if (!allowedPrefixes.some((p) => k.startsWith(p))) continue;
          if (!v || typeof v !== "object") continue;
          await store.putJson(k, v);
          restored++;
        }
        sendJson(res, 200, {
          ok: true,
          storage: store.name,
          restored,
          restoredAt: new Date().toISOString()
        });
        return;
      }

      // 2k. POST /v1/admin/backup/run -> Trigger immediate incremental S3 bucket backup (requires X-Admin-Key)
      if (method === "POST" && pathname === "/v1/admin/backup/run") {
        if (!adminApiKey) {
          sendJson(res, 503, { error: "Admin API key not configured" });
          return;
        }
        const providedKey = String(req.headers["x-admin-key"] || "");
        const a = Buffer.from(providedKey, "utf8");
        const b = Buffer.from(adminApiKey, "utf8");
        if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
          sendJson(res, 401, { error: "Invalid admin key" });
          return;
        }
        const result = await backupManager.runOnce("manual");
        sendJson(res, result.ok ? 200 : 500, result);
        return;
      }

      // 2l. POST /v1/admin/backup/restore-latest -> Restore directly from S3 bucket backups/latest.json
      if (method === "POST" && pathname === "/v1/admin/backup/restore-latest") {
        if (!adminApiKey) {
          sendJson(res, 503, { error: "Admin API key not configured" });
          return;
        }
        const providedKey = String(req.headers["x-admin-key"] || "");
        const a = Buffer.from(providedKey, "utf8");
        const b = Buffer.from(adminApiKey, "utf8");
        if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
          sendJson(res, 401, { error: "Invalid admin key" });
          return;
        }
        const result = await backupManager.restoreLatest();
        sendJson(res, 200, result);
        return;
      }

      // =========================================================================
      // LEGACY / DIRECT 6-CHAR SYNC CODE & SHARE LINKS (v2.0 compatibility)
      // =========================================================================

      if (method === "POST" && pathname === "/v1/sync-bundle") {
        const body = await readJsonBody(req);
        const validation = validateAndNormalizeBundle(body);
        if (!validation.ok) {
          sendJson(res, 400, { error: validation.error });
          return;
        }

        const requestedCode = normalizeSyncCode(body.code || "");
        const providedToken = String(req.headers["x-edit-token"] || body.editToken || "");

        let code = "";
        let editToken = "";

        if (requestedCode.length >= 4) {
          const existing = await store.getJson(`bundles/${requestedCode}`);
          if (existing && existing.editToken && existing.editToken === providedToken) {
            code = requestedCode;
            editToken = existing.editToken;
          }
        }

        if (!code) {
          for (let attempt = 0; attempt < 5; attempt++) {
            const candidate = generateSyncCode(6);
            const collision = await store.getJson(`bundles/${candidate}`);
            if (!collision) {
              code = candidate;
              break;
            }
          }
          if (!code) code = generateSyncCode(8);
          editToken = generateEditToken();
        }

        const nowIso = new Date().toISOString();
        const record = {
          code,
          editToken,
          updatedAt: nowIso,
          byteSize: validation.byteSize,
          workoutCount: validation.workoutCount,
          watchBundle: validation.watchBundle,
          shareBundle: validation.shareBundle
        };

        await store.putJson(`bundles/${code}`, record);

        const proto = req.headers["x-forwarded-proto"] || "http";
        const host = req.headers.host || "localhost:3000";
        const origin = `${proto}://${host}`;

        sendJson(res, 200, {
          code,
          editToken,
          byteSize: validation.byteSize,
          workoutCount: validation.workoutCount,
          watchUrl: `${origin}/v1/sync-bundle/${code}`,
          shareUrl: `${origin}/?share=${code}`,
          updatedAt: nowIso
        });
        return;
      }

      const syncMatch = pathname.match(/^\/v1\/sync-bundle\/([A-Za-z0-9_-]{4,16})$/);
      if (method === "GET" && syncMatch) {
        const code = normalizeSyncCode(syncMatch[1]);
        const record = await store.getJson(`bundles/${code}`);
        if (!record || !record.watchBundle) {
          sendJson(res, 404, { error: "Sync code not found" });
          return;
        }
        sendRawJson(res, 200, JSON.stringify(record.watchBundle));
        return;
      }

      const shareMatch = pathname.match(/^\/v1\/share\/([A-Za-z0-9_-]{4,16})$/);
      if (method === "GET" && shareMatch) {
        const code = normalizeSyncCode(shareMatch[1]);
        const record = await store.getJson(`bundles/${code}`);
        if (!record || !record.shareBundle) {
          sendJson(res, 404, { error: "Shared plan not found" });
          return;
        }
        sendJson(res, 200, {
          code,
          updatedAt: record.updatedAt,
          bundle: record.shareBundle
        });
        return;
      }

      // Optional Firebase Auth Cloud Backup (/v1/user/backup) stored in R2/FS
      if (pathname === "/v1/user/backup" && (method === "GET" || method === "POST")) {
        const user = await verifyFirebaseToken(req.headers.authorization, firebaseProjectId, tokenVerifier);
        if (!user) {
          sendJson(res, 401, { error: "Valid Firebase Bearer token required" });
          return;
        }
        const key = `users/${user.uid}/backup`;
        if (method === "GET") {
          const existing = await store.getJson(key);
          if (!existing) {
            sendJson(res, 404, { error: "No backup found" });
            return;
          }
          sendJson(res, 200, existing);
          return;
        }
        const body = await readJsonBody(req, 256 * 1024);
        const backupRecord = {
          uid: user.uid,
          updatedAt: new Date().toISOString(),
          payload: body
        };
        await store.putJson(key, backupRecord);
        sendJson(res, 200, { ok: true, updatedAt: backupRecord.updatedAt });
        return;
      }

      // Static PWA + legal pages + short QR pairing redirect (/p/:code -> /?pair=:code)
      if (method === "GET" || method === "HEAD") {
        const pairShortMatch = pathname.match(/^\/p\/([A-Za-z0-9_-]{4,12})$/);
        if (pairShortMatch) {
          const cleanCode = normalizeSyncCode(pairShortMatch[1]);
          res.writeHead(302, { Location: `/?pair=${encodeURIComponent(cleanCode)}` });
          res.end();
          return;
        }
        if (pathname === "/" || pathname === "/index.html") {
          await serveStaticFile(res, "index.html");
          return;
        }
        if (pathname === "/privacy" || pathname === "/privacy.html") {
          await serveStaticFile(res, "privacy.html");
          return;
        }
        if (pathname === "/support" || pathname === "/support.html") {
          await serveStaticFile(res, "support.html");
          return;
        }
        if (pathname === "/terms" || pathname === "/terms.html") {
          await serveStaticFile(res, "terms.html");
          return;
        }
        await serveStaticFile(res, pathname.slice(1));
        return;
      }

      sendJson(res, 404, { error: "Route not found" });
    } catch (err) {
      const status = err.statusCode || 500;
      sendJson(res, status, { error: err.message || "Internal server error" });
    }
  });

  server.backupManager = backupManager;
  server.on("close", () => backupManager.stop());
  return server;
}

// Direct start when run via `node src/server.mjs`
const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  const port = Number(process.env.PORT || 3000);
  const server = createAppServer({ enableBackupScheduler: true });
  server.listen(port, "0.0.0.0", () => {
    console.log(`[Strength HUD Web/Sync] Listening on http://0.0.0.0:${port}`);
  });
}
