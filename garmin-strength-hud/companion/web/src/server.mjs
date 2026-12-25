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

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PUBLIC_DIR = path.resolve(__dirname, "../public");

const MIME_TYPES = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".mjs": "application/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".webmanifest": "application/manifest+json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png"
};

function sendJson(res, status, obj, extraHeaders = {}) {
  const body = JSON.stringify(obj);
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Edit-Token",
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

async function readJsonBody(req, maxBytes = MAX_SHARE_BYTES) {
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
  const text = Buffer.concat(chunks).toString("utf8");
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
    res.writeHead(200, {
      "Content-Type": MIME_TYPES[ext] || "application/octet-stream",
      "Cache-Control": ext === ".html" ? "no-cache" : "public, max-age=3600"
    });
    res.end(data);
  } catch {
    res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("Not Found");
  }
}

export function createAppServer({ storage, firebaseProjectId = process.env.FIREBASE_PROJECT_ID || "", tokenVerifier = null } = {}) {
  const store = storage || createStorageFromEnv();

  return http.createServer(async (req, res) => {
    const method = req.method || "GET";
    const urlObj = new URL(req.url || "/", `http://${req.headers.host || "localhost"}`);
    const pathname = urlObj.pathname;

    if (method === "OPTIONS") {
      res.writeHead(204, {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Edit-Token"
      });
      res.end();
      return;
    }

    try {
      // 1. Health endpoint for Railway
      if (method === "GET" && pathname === "/health") {
        sendJson(res, 200, {
          ok: true,
          service: "strength-hud-sync",
          version: "2.0.0",
          storage: store.name,
          firebaseAuth: Boolean(firebaseProjectId || tokenVerifier)
        });
        return;
      }

      // 2. POST /v1/sync-bundle -> Create or update a 6-char Sync Code bundle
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

      // 3. GET /v1/sync-bundle/:code -> EXACT Garmin Connect IQ makeWebRequest endpoint (< 8 KB)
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

      // 4. GET /v1/share/:code -> Full share bundle for Web / iOS / Android import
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

      // 5. Optional Firebase Auth Cloud Backup (/v1/user/backup) stored in R2/FS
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

      // 6. Store-required legal & support pages + Web Companion PWA static assets
      if (method === "GET") {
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
        await serveStaticFile(res, pathname.slice(1));
        return;
      }

      sendJson(res, 404, { error: "Route not found" });
    } catch (err) {
      const status = err.statusCode || 500;
      sendJson(res, status, { error: err.message || "Internal server error" });
    }
  });
}

// Direct start when run via `node src/server.mjs`
const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  const port = Number(process.env.PORT || 3000);
  const server = createAppServer();
  server.listen(port, "0.0.0.0", () => {
    console.log(`[Strength HUD Web/Sync] Listening on http://0.0.0.0:${port}`);
  });
}
