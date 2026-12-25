import crypto from "node:crypto";

const JWKS_URL = "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

let cachedKeys = null;
let cachedUntilMs = 0;

function base64UrlDecode(str) {
  const padded = str.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - (str.length % 4)) % 4);
  return Buffer.from(padded, "base64");
}

async function fetchJwks() {
  const now = Date.now();
  if (cachedKeys && now < cachedUntilMs) {
    return cachedKeys;
  }
  const res = await fetch(JWKS_URL);
  if (!res.ok) {
    throw new Error(`Failed to fetch Firebase JWKS: ${res.status}`);
  }
  const body = await res.json();
  const map = new Map();
  for (const jwk of body.keys || []) {
    if (jwk.kid) {
      map.set(jwk.kid, crypto.createPublicKey({ key: jwk, format: "jwk" }));
    }
  }
  cachedKeys = map;
  cachedUntilMs = now + 3600 * 1000;
  return map;
}

/**
 * Verifies a Firebase Auth ID token (RS256) using Google's public JWKS and native node:crypto.
 * Returns `{ uid, email }` or `null` if invalid/unconfigured.
 */
export async function verifyFirebaseToken(authHeader, projectId, customVerifier = null) {
  if (!authHeader || !authHeader.startsWith("Bearer ")) return null;
  const token = authHeader.slice(7).trim();
  if (!token) return null;

  if (customVerifier) {
    return await customVerifier(token);
  }
  if (!projectId) return null;

  const parts = token.split(".");
  if (parts.length !== 3) return null;

  try {
    const header = JSON.parse(base64UrlDecode(parts[0]).toString("utf8"));
    const payload = JSON.parse(base64UrlDecode(parts[1]).toString("utf8"));
    if (header.alg !== "RS256" || !header.kid) return null;

    const nowSec = Math.floor(Date.now() / 1000);
    if (payload.aud !== projectId) return null;
    if (payload.iss !== `https://securetoken.google.com/${projectId}`) return null;
    if (!payload.sub || typeof payload.sub !== "string") return null;
    if (typeof payload.exp !== "number" || payload.exp < nowSec) return null;

    const keys = await fetchJwks();
    const pubKey = keys.get(header.kid);
    if (!pubKey) return null;

    const verified = crypto.verify(
      "RSA-SHA256",
      Buffer.from(`${parts[0]}.${parts[1]}`, "utf8"),
      pubKey,
      base64UrlDecode(parts[2])
    );
    if (!verified) return null;

    return { uid: payload.sub, email: payload.email || null };
  } catch {
    return null;
  }
}
