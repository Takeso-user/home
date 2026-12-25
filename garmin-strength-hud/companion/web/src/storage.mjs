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
}

export function createStorageFromEnv(env = process.env) {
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
