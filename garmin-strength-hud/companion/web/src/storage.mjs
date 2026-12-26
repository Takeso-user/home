import crypto from "node:crypto";
import fs from "node:fs/promises";
import path from "node:path";

function sha256Hex(data) {
  return crypto.createHash("sha256").update(data).digest("hex");
}

function hmacSha256(key, data) {
  return crypto.createHmac("sha256", key).update(data).digest();
}

/**
 * Zero-dependency AWS Signature V4 S3 client for Cloudflare R2.
 */
export class R2StorageAdapter {
  constructor({ accountId, accessKeyId, secretAccessKey, bucket, endpoint }) {
    this.accountId = accountId;
    this.accessKeyId = accessKeyId;
    this.secretAccessKey = secretAccessKey;
    this.bucket = bucket;
    this.host = endpoint || `${accountId}.r2.cloudflarestorage.com`;
    this.region = "auto";
    this.service = "s3";
    this.name = "r2";
  }

  signRequest(method, key, bodyBuf = Buffer.alloc(0), contentType = "application/json", now = new Date()) {
    const amzDate = now.toISOString().replace(/[:-]|\.\d{3}/g, "");
    const dateStamp = amzDate.slice(0, 8);
    const encodedKey = key.split("/").map(encodeURIComponent).join("/");
    const canonicalUri = `/${this.bucket}/${encodedKey}`;
    const payloadHash = sha256Hex(bodyBuf);

    const headers = {
      host: this.host,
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

    const credentialScope = `${dateStamp}/${this.region}/${this.service}/aws4_request`;
    const stringToSign = [
      "AWS4-HMAC-SHA256",
      amzDate,
      credentialScope,
      sha256Hex(canonicalRequest)
    ].join("\n");

    const kDate = hmacSha256(`AWS4${this.secretAccessKey}`, dateStamp);
    const kRegion = hmacSha256(kDate, this.region);
    const kService = hmacSha256(kRegion, this.service);
    const kSigning = hmacSha256(kService, "aws4_request");
    const signature = crypto.createHmac("sha256", kSigning).update(stringToSign).digest("hex");

    const authorization =
      `AWS4-HMAC-SHA256 Credential=${this.accessKeyId}/${credentialScope}, ` +
      `SignedHeaders=${signedHeaders}, Signature=${signature}`;

    return {
      url: `https://${this.host}${canonicalUri}`,
      headers: { ...headers, Authorization: authorization }
    };
  }

  async putJson(key, obj) {
    const body = Buffer.from(JSON.stringify(obj), "utf8");
    const signed = this.signRequest("PUT", key, body, "application/json");
    const res = await fetch(signed.url, { method: "PUT", headers: signed.headers, body });
    if (!res.ok) {
      throw new Error(`R2 PUT ${key} failed: ${res.status}`);
    }
  }

  async getJson(key) {
    const signed = this.signRequest("GET", key);
    const res = await fetch(signed.url, { method: "GET", headers: signed.headers });
    if (res.status === 404) return null;
    if (!res.ok) {
      throw new Error(`R2 GET ${key} failed: ${res.status}`);
    }
    return await res.json();
  }
}

/**
 * Atomic local filesystem storage adapter (Railway persistent Volume / local dev).
 */
export class FileStorageAdapter {
  constructor(baseDir) {
    this.baseDir = baseDir;
    this.name = "fs";
  }

  resolvePath(key) {
    const safeKey = key.replace(/[^a-zA-Z0-9/_-]/g, "_");
    return path.join(this.baseDir, `${safeKey}.json`);
  }

  async putJson(key, obj) {
    const target = this.resolvePath(key);
    await fs.mkdir(path.dirname(target), { recursive: true });
    const tmp = `${target}.${crypto.randomBytes(4).toString("hex")}.tmp`;
    await fs.writeFile(tmp, JSON.stringify(obj), "utf8");
    await fs.rename(tmp, target);
  }

  async getJson(key) {
    const target = this.resolvePath(key);
    try {
      const raw = await fs.readFile(target, "utf8");
      return JSON.parse(raw);
    } catch (err) {
      if (err && err.code === "ENOENT") return null;
      throw err;
    }
  }

  async listKeys(prefix = "") {
    const keys = [];
    const walk = async (dir, relBase) => {
      let entries;
      try {
        entries = await fs.readdir(dir, { withFileTypes: true });
      } catch (err) {
        if (err && err.code === "ENOENT") return;
        throw err;
      }
      for (const entry of entries) {
        const full = path.join(dir, entry.name);
        const rel = relBase ? `${relBase}/${entry.name}` : entry.name;
        if (entry.isDirectory()) {
          await walk(full, rel);
        } else if (entry.isFile() && entry.name.endsWith(".json")) {
          const key = rel.slice(0, -5);
          if (!prefix || key.startsWith(prefix)) {
            keys.push(key);
          }
        }
      }
    };
    await walk(this.baseDir, "");
    return keys.sort();
  }
}

/**
 * Zero-dependency Google Cloud Firestore REST API v1 storage adapter.
 * Uses a Firebase Service Account (RS256 JWT -> OAuth2 access token) via node:crypto.
 * Maps logical keys "<collection>/<docId>" to Firestore documents storing exact JSON payloads.
 */
export class FirestoreStorageAdapter {
  constructor({ projectId, clientEmail, privateKey, databaseId = "(default)" }) {
    this.projectId = projectId;
    this.clientEmail = clientEmail;
    this.privateKey = String(privateKey || "").replace(/\\n/g, "\n");
    this.databaseId = databaseId || "(default)";
    this.name = "firestore";
    this._accessToken = "";
    this._tokenExpMs = 0;
  }

  _baseDocsUrl() {
    return `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(this.projectId)}/databases/${encodeURIComponent(this.databaseId)}/documents`;
  }

  _splitKey(key) {
    const idx = key.indexOf("/");
    if (idx === -1) return { col: "kv", doc: key.replace(/[^a-zA-Z0-9._-]/g, "_") };
    const col = key.slice(0, idx).replace(/[^a-zA-Z0-9._-]/g, "_");
    const doc = key.slice(idx + 1).replace(/\//g, "__").replace(/[^a-zA-Z0-9._-]/g, "_");
    return { col, doc };
  }

  async _getAccessToken() {
    const now = Date.now();
    if (this._accessToken && now < this._tokenExpMs - 60_000) {
      return this._accessToken;
    }
    const iat = Math.floor(now / 1000);
    const exp = iat + 3600;
    const b64url = (obj) => Buffer.from(JSON.stringify(obj), "utf8").toString("base64url");
    const header = b64url({ alg: "RS256", typ: "JWT" });
    const claim = b64url({
      iss: this.clientEmail,
      scope: "https://www.googleapis.com/auth/datastore",
      aud: "https://oauth2.googleapis.com/token",
      iat,
      exp
    });
    const sig = crypto.sign("RSA-SHA256", Buffer.from(`${header}.${claim}`, "utf8"), this.privateKey).toString("base64url");
    const assertion = `${header}.${claim}.${sig}`;

    const res = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: `grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=${encodeURIComponent(assertion)}`
    });
    if (!res.ok) {
      throw new Error(`Firestore OAuth token exchange failed: ${res.status}`);
    }
    const data = await res.json();
    this._accessToken = data.access_token;
    this._tokenExpMs = now + (Number(data.expires_in) || 3600) * 1000;
    return this._accessToken;
  }

  async putJson(key, obj) {
    const token = await this._getAccessToken();
    const { col, doc } = this._splitKey(key);
    const url = `${this._baseDocsUrl()}/${encodeURIComponent(col)}/${encodeURIComponent(doc)}`;
    const res = await fetch(url, {
      method: "PATCH",
      headers: {
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json"
      },
      body: JSON.stringify({
        fields: {
          key: { stringValue: key },
          json: { stringValue: JSON.stringify(obj) },
          updatedAt: { stringValue: new Date().toISOString() }
        }
      })
    });
    if (!res.ok) {
      throw new Error(`Firestore PATCH ${key} failed: ${res.status}`);
    }
  }

  async getJson(key) {
    const token = await this._getAccessToken();
    const { col, doc } = this._splitKey(key);
    const url = `${this._baseDocsUrl()}/${encodeURIComponent(col)}/${encodeURIComponent(doc)}`;
    const res = await fetch(url, {
      method: "GET",
      headers: { Authorization: `Bearer ${token}` }
    });
    if (res.status === 404) return null;
    if (!res.ok) {
      throw new Error(`Firestore GET ${key} failed: ${res.status}`);
    }
    const data = await res.json();
    const raw = data?.fields?.json?.stringValue;
    return raw ? JSON.parse(raw) : null;
  }

  async listKeys(prefix = "") {
    const token = await this._getAccessToken();
    const col = prefix.includes("/") ? prefix.slice(0, prefix.indexOf("/")) : prefix.replace(/\/$/, "");
    if (!col) return [];
    const keys = [];
    let pageToken = "";
    do {
      const qs = pageToken ? `?pageSize=200&pageToken=${encodeURIComponent(pageToken)}` : "?pageSize=200";
      const url = `${this._baseDocsUrl()}/${encodeURIComponent(col)}${qs}`;
      const res = await fetch(url, {
        method: "GET",
        headers: { Authorization: `Bearer ${token}` }
      });
      if (res.status === 404) break;
      if (!res.ok) throw new Error(`Firestore LIST ${col} failed: ${res.status}`);
      const data = await res.json();
      for (const d of data.documents || []) {
        const k = d?.fields?.key?.stringValue;
        if (k && (!prefix || k.startsWith(prefix))) {
          keys.push(k);
        }
      }
      pageToken = data.nextPageToken || "";
    } while (pageToken);
    return keys.sort();
  }
}

/**
 * In-memory storage adapter for fast unit & integration testing.
 */
export class MemoryStorageAdapter {
  constructor() {
    this.map = new Map();
    this.name = "memory";
  }

  async putJson(key, obj) {
    this.map.set(key, JSON.stringify(obj));
  }

  async getJson(key) {
    const raw = this.map.get(key);
    return raw ? JSON.parse(raw) : null;
  }

  async listKeys(prefix = "") {
    return [...this.map.keys()].filter((k) => !prefix || k.startsWith(prefix)).sort();
  }
}

export function createStorageFromEnv(env = process.env) {
  if (env.FIREBASE_SERVICE_ACCOUNT_JSON) {
    const sa = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON);
    if (sa.project_id && sa.client_email && sa.private_key) {
      return new FirestoreStorageAdapter({
        projectId: sa.project_id,
        clientEmail: sa.client_email,
        privateKey: sa.private_key,
        databaseId: env.FIRESTORE_DATABASE_ID || "(default)"
      });
    }
  }
  if (env.FIREBASE_PROJECT_ID && env.FIREBASE_CLIENT_EMAIL && env.FIREBASE_PRIVATE_KEY) {
    return new FirestoreStorageAdapter({
      projectId: env.FIREBASE_PROJECT_ID,
      clientEmail: env.FIREBASE_CLIENT_EMAIL,
      privateKey: env.FIREBASE_PRIVATE_KEY,
      databaseId: env.FIRESTORE_DATABASE_ID || "(default)"
    });
  }
  if (env.R2_ACCOUNT_ID && env.R2_ACCESS_KEY_ID && env.R2_SECRET_ACCESS_KEY && env.R2_BUCKET) {
    return new R2StorageAdapter({
      accountId: env.R2_ACCOUNT_ID,
      accessKeyId: env.R2_ACCESS_KEY_ID,
      secretAccessKey: env.R2_SECRET_ACCESS_KEY,
      bucket: env.R2_BUCKET,
      endpoint: env.R2_ENDPOINT
    });
  }
  const dataDir = env.DATA_DIR || path.resolve(process.cwd(), "data");
  return new FileStorageAdapter(dataDir);
}
