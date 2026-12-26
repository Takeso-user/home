import crypto from "node:crypto";

const BACKUP_PREFIXES = [
  "workspaces/",
  "watches/",
  "licenses/",
  "bundles/",
  "workspace_logs/",
  "watch_logs/",
  "users/"
];

function sha256Hex(data) {
  return crypto.createHash("sha256").update(data).digest("hex");
}

function hmacSha256(key, data) {
  return crypto.createHmac("sha256", key).update(data).digest();
}

export function stableStringify(value) {
  if (value === null || typeof value !== "object") return JSON.stringify(value);
  if (Array.isArray(value)) return `[${value.map(stableStringify).join(",")}]`;
  const keys = Object.keys(value).sort();
  return `{${keys.map((k) => `${JSON.stringify(k)}:${stableStringify(value[k])}`).join(",")}}`;
}

export function hashRecords(records) {
  const perKey = {};
  const keys = Object.keys(records).sort();
  for (const k of keys) {
    perKey[k] = sha256Hex(Buffer.from(stableStringify(records[k]), "utf8"));
  }
  const stateHash = sha256Hex(Buffer.from(keys.map((k) => `${k}:${perKey[k]}`).join("\n"), "utf8"));
  return { perKey, stateHash };
}

/**
 * Zero-dependency S3-compatible AWS Signature V4 client (Railway Object Storage / Tigris / R2 / S3).
 * Defaults to virtual-host URL style (https://<bucket>.<endpoint>/<key>), required by Railway Buckets.
 */
export class S3BucketClient {
  constructor({ endpoint, bucket, region = "auto", accessKeyId, secretAccessKey, urlStyle = "virtual-host" }) {
    const cleanEndpoint = String(endpoint || "").replace(/^https?:\/\//i, "").replace(/\/+$/, "");
    this.endpointHost = cleanEndpoint;
    this.bucket = bucket;
    this.region = region || "auto";
    this.accessKeyId = accessKeyId;
    this.secretAccessKey = secretAccessKey;
    this.urlStyle = urlStyle;
  }

  signRequest(method, key, bodyBuf = Buffer.alloc(0), contentType = "application/json", now = new Date()) {
    const amzDate = now.toISOString().replace(/[:-]|\.\d{3}/g, "");
    const dateStamp = amzDate.slice(0, 8);
    const encodedKey = key.split("/").map(encodeURIComponent).join("/");

    const host = this.urlStyle === "path" ? this.endpointHost : `${this.bucket}.${this.endpointHost}`;
    const canonicalUri = this.urlStyle === "path" ? `/${this.bucket}/${encodedKey}` : `/${encodedKey}`;
    const payloadHash = sha256Hex(bodyBuf);

    const headers = {
      host,
      "x-amz-content-sha256": payloadHash,
      "x-amz-date": amzDate
    };
    if (method === "PUT") {
      headers["content-type"] = contentType;
    }

    const sortedKeys = Object.keys(headers).sort();
    const canonicalHeaders = sortedKeys.map((k) => `${k}:${headers[k]}\n`).join("");
    const signedHeaders = sortedKeys.join(";");

    const canonicalRequest = [
      method,
      canonicalUri,
      "",
      canonicalHeaders,
      signedHeaders,
      payloadHash
    ].join("\n");

    const credentialScope = `${dateStamp}/${this.region}/s3/aws4_request`;
    const stringToSign = [
      "AWS4-HMAC-SHA256",
      amzDate,
      credentialScope,
      sha256Hex(Buffer.from(canonicalRequest, "utf8"))
    ].join("\n");

    const kDate = hmacSha256(`AWS4${this.secretAccessKey}`, dateStamp);
    const kRegion = hmacSha256(kDate, this.region);
    const kService = hmacSha256(kRegion, "s3");
    const kSigning = hmacSha256(kService, "aws4_request");
    const signature = crypto.createHmac("sha256", kSigning).update(stringToSign).digest("hex");

    const authorization =
      `AWS4-HMAC-SHA256 Credential=${this.accessKeyId}/${credentialScope}, ` +
      `SignedHeaders=${signedHeaders}, Signature=${signature}`;

    return {
      url: `https://${host}${canonicalUri}`,
      headers: { ...headers, Authorization: authorization }
    };
  }

  async putJson(key, obj) {
    const body = Buffer.from(JSON.stringify(obj, null, 2), "utf8");
    const signed = this.signRequest("PUT", key, body, "application/json");
    const res = await fetch(signed.url, { method: "PUT", headers: signed.headers, body });
    if (!res.ok) {
      const txt = await res.text().catch(() => "");
      throw new Error(`S3 PUT ${key} failed (${res.status}): ${txt.slice(0, 160)}`);
    }
  }

  async getJson(key) {
    const signed = this.signRequest("GET", key);
    const res = await fetch(signed.url, { method: "GET", headers: signed.headers });
    if (res.status === 404) return null;
    if (!res.ok) {
      const txt = await res.text().catch(() => "");
      throw new Error(`S3 GET ${key} failed (${res.status}): ${txt.slice(0, 160)}`);
    }
    return await res.json();
  }
}

export function createBackupBucketFromEnv(env = process.env) {
  const endpoint = env.BACKUP_BUCKET_ENDPOINT || "";
  const bucket = env.BACKUP_BUCKET_NAME || "";
  const accessKeyId = env.BACKUP_BUCKET_ACCESS_KEY_ID || "";
  const secretAccessKey = env.BACKUP_BUCKET_SECRET_ACCESS_KEY || "";
  if (!endpoint || !bucket || !accessKeyId || !secretAccessKey) {
    return null;
  }
  return new S3BucketClient({
    endpoint,
    bucket,
    region: env.BACKUP_BUCKET_REGION || "auto",
    accessKeyId,
    secretAccessKey,
    urlStyle: env.BACKUP_BUCKET_URL_STYLE || "virtual-host"
  });
}

/**
 * Server-side daily incremental deduplicated backup manager.
 * - Compares per-record SHA-256 against `backups/manifest.json` in S3.
 * - Skips S3 writes completely when no data changed.
 * - Writes `backups/base-<ts>.json` on first run, and ONLY `backups/deltas/delta-<ts>.json` on changes.
 * - Keeps `backups/latest.json` always up to date for 1-call disaster recovery.
 */
export class IncrementalBackupManager {
  constructor({ store, bucket, intervalMs = 24 * 60 * 60 * 1000, initialDelayMs = 15_000 }) {
    this.store = store;
    this.bucket = bucket;
    this.intervalMs = intervalMs;
    this.initialDelayMs = initialDelayMs;
    this._initialTimer = null;
    this._intervalTimer = null;
    this._running = false;
    this.status = {
      enabled: Boolean(bucket),
      bucket: bucket?.bucket || null,
      lastCheckedAt: null,
      lastChangedAt: null,
      lastResult: null,
      lastFile: null,
      lastError: null,
      recordCount: 0,
      stateHash: null
    };
  }

  getStatus() {
    return { ...this.status };
  }

  async collectRecords() {
    if (typeof this.store.listKeys !== "function") {
      throw new Error(`Storage adapter '${this.store.name}' does not support listKeys()`);
    }
    const records = {};
    for (const prefix of BACKUP_PREFIXES) {
      const keys = await this.store.listKeys(prefix);
      for (const k of keys) {
        const val = await this.store.getJson(k);
        if (val !== null) records[k] = val;
      }
    }
    return records;
  }

  async runOnce(trigger = "scheduled") {
    if (!this.bucket) {
      return { ok: false, skipped: true, reason: "Backup bucket not configured" };
    }
    if (this._running) {
      return { ok: false, skipped: true, reason: "Backup already in progress" };
    }
    this._running = true;
    const nowIso = new Date().toISOString();
    const stamp = nowIso.replace(/[:.]/g, "-");
    try {
      const records = await this.collectRecords();
      const count = Object.keys(records).length;
      const { perKey, stateHash } = hashRecords(records);
      const prevManifest = await this.bucket.getJson("backups/manifest.json");

      this.status.lastCheckedAt = nowIso;
      this.status.recordCount = count;
      this.status.stateHash = stateHash;
      this.status.lastError = null;

      if (prevManifest && prevManifest.stateHash === stateHash) {
        this.status.lastResult = "unchanged";
        return {
          ok: true,
          changed: false,
          trigger,
          count,
          stateHash
        };
      }

      let fileKey = "";
      let addedCount = 0;
      let updatedCount = 0;
      let deletedCount = 0;

      if (!prevManifest) {
        fileKey = `backups/base-${stamp}.json`;
        await this.bucket.putJson(fileKey, {
          version: 1,
          type: "base",
          exportedAt: nowIso,
          storage: this.store.name,
          stateHash,
          count,
          records
        });
        addedCount = count;
      } else {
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
        fileKey = `backups/deltas/delta-${stamp}.json`;
        await this.bucket.putJson(fileKey, {
          version: 1,
          type: "delta",
          exportedAt: nowIso,
          storage: this.store.name,
          baseHash: prevManifest.stateHash,
          stateHash,
          summary: { added: addedCount, updated: updatedCount, deleted: deletedCount },
          added,
          updated,
          deleted
        });
      }

      await this.bucket.putJson("backups/latest.json", {
        version: 1,
        type: "latest",
        exportedAt: nowIso,
        storage: this.store.name,
        stateHash,
        count,
        records
      });

      await this.bucket.putJson("backups/manifest.json", {
        version: 1,
        stateHash,
        storage: this.store.name,
        count,
        lastChangedAt: nowIso,
        lastFile: fileKey,
        perKey
      });

      this.status.lastChangedAt = nowIso;
      this.status.lastFile = fileKey;
      this.status.lastResult = prevManifest ? "delta" : "base";

      return {
        ok: true,
        changed: true,
        trigger,
        fileKey,
        addedCount,
        updatedCount,
        deletedCount,
        count,
        stateHash
      };
    } catch (err) {
      this.status.lastCheckedAt = nowIso;
      this.status.lastResult = "error";
      this.status.lastError = err?.message || String(err);
      return { ok: false, error: this.status.lastError };
    } finally {
      this._running = false;
    }
  }

  async restoreLatest() {
    if (!this.bucket) {
      throw new Error("Backup bucket not configured");
    }
    const latest = await this.bucket.getJson("backups/latest.json");
    if (!latest || !latest.records || typeof latest.records !== "object") {
      throw new Error("No backups/latest.json found in bucket");
    }
    let restored = 0;
    for (const [k, v] of Object.entries(latest.records)) {
      if (!BACKUP_PREFIXES.some((p) => k.startsWith(p))) continue;
      if (!v || typeof v !== "object") continue;
      await this.store.putJson(k, v);
      restored++;
    }
    return {
      ok: true,
      restored,
      exportedAt: latest.exportedAt || null,
      stateHash: latest.stateHash || null
    };
  }

  start() {
    if (!this.bucket) return;
    this.stop();
    this._initialTimer = setTimeout(() => {
      this.runOnce("startup").then((r) => {
        console.log("[backup-scheduler]", JSON.stringify(r));
      });
    }, this.initialDelayMs);
    this._initialTimer.unref?.();

    this._intervalTimer = setInterval(() => {
      this.runOnce("daily").then((r) => {
        console.log("[backup-scheduler]", JSON.stringify(r));
      });
    }, this.intervalMs);
    this._intervalTimer.unref?.();
  }

  stop() {
    if (this._initialTimer) clearTimeout(this._initialTimer);
    if (this._intervalTimer) clearInterval(this._intervalTimer);
    this._initialTimer = null;
    this._intervalTimer = null;
  }
}
