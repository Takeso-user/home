import test from "node:test";
import assert from "node:assert/strict";
import crypto from "node:crypto";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";

import { createAppServer } from "../src/server.mjs";
import { FileStorageAdapter, MemoryStorageAdapter, R2StorageAdapter } from "../src/storage.mjs";
import { MAX_WATCH_BYTES, validateAndNormalizeBundle } from "../src/schema.mjs";
import { parseFitWorkoutBytes, parseTextWorkout } from "../public/importer.mjs";

async function startTestServer(opts = {}) {
  const storage = opts.storage || new MemoryStorageAdapter();
  const server = createAppServer({ storage, ...opts });
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const { port } = server.address();
  const baseUrl = `http://127.0.0.1:${port}`;
  return {
    baseUrl,
    storage,
    close: () => new Promise((resolve) => server.close(resolve))
  };
}

function sampleBundle() {
  return {
    version: 2,
    defaultRestSec: 90,
    transitionRestSec: 90,
    catalog: [
      { id: "bench_press", name: "Barbell Bench Press", group: "Chest", weight: 60 },
      { id: "plank", name: "Plank Hold", group: "Core", weight: 0, bw: true, timed: true, targetSec: 60 }
    ],
    workouts: [
      {
        id: "push_a",
        title: "Push A",
        warmupSec: 300,
        cooldownSec: 0,
        transitionRestSec: 90,
        exercises: [
          { id: "bench_press", name: "Barbell Bench Press", group: "Chest", sets: 4, warmupSets: 1, reps: 10, weight: 60, restSec: 120 },
          { id: "plank", name: "Plank Hold", group: "Core", sets: 3, reps: 1, weight: 0, restSec: 45, bw: true, timed: true, targetSec: 60, ss: "A" }
        ]
      }
    ]
  };
}

test("1. GET /health reports service & storage metadata", async () => {
  const srv = await startTestServer();
  try {
    const res = await fetch(`${srv.baseUrl}/health`);
    assert.equal(res.status, 200);
    const data = await res.json();
    assert.equal(data.ok, true);
    assert.equal(data.service, "strength-hud-sync");
    assert.equal(data.storage, "memory");
  } finally {
    await srv.close();
  }
});

test("2. POST /v1/sync-bundle -> GET /v1/sync-bundle/:code matches Watch SyncService.mc contract (< 7800 B)", async () => {
  const srv = await startTestServer();
  try {
    const postRes = await fetch(`${srv.baseUrl}/v1/sync-bundle`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(sampleBundle())
    });
    assert.equal(postRes.status, 200);
    const created = await postRes.json();
    assert.match(created.code, /^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}$/);
    assert.ok(created.editToken.length >= 16);
    assert.equal(created.workoutCount, 1);
    assert.ok(created.byteSize > 0 && created.byteSize <= MAX_WATCH_BYTES);

    // Watch endpoint returns compact v2 bundle directly
    const watchRes = await fetch(`${srv.baseUrl}/v1/sync-bundle/${created.code}`);
    assert.equal(watchRes.status, 200);
    const watchRaw = await watchRes.text();
    assert.ok(Buffer.byteLength(watchRaw, "utf8") <= MAX_WATCH_BYTES);
    const watchBundle = JSON.parse(watchRaw);
    assert.equal(watchBundle.version, 2);
    assert.equal(watchBundle.workouts.length, 1);
    assert.equal(watchBundle.workouts[0].exercises[0].warmupSets, 1);
    assert.equal(watchBundle.workouts[0].exercises[1].timed, true);
    assert.equal(watchBundle.workouts[0].exercises[1].ss, "A");

    // Share endpoint returns full bundle for Web / iOS / Android import
    const shareRes = await fetch(`${srv.baseUrl}/v1/share/${created.code}`);
    assert.equal(shareRes.status, 200);
    const shared = await shareRes.json();
    assert.equal(shared.code, created.code);
    assert.equal(shared.bundle.workouts[0].title, "Push A");

    // Unknown code returns 404
    const missingRes = await fetch(`${srv.baseUrl}/v1/sync-bundle/ZZZZZZ`);
    assert.equal(missingRes.status, 404);
  } finally {
    await srv.close();
  }
});

test("3. Sync Code update preserves code only with matching editToken", async () => {
  const srv = await startTestServer();
  try {
    const r1 = await fetch(`${srv.baseUrl}/v1/sync-bundle`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(sampleBundle())
    });
    const c1 = await r1.json();

    // Update with valid editToken keeps the exact same 6-char code
    const updatedBundle = sampleBundle();
    updatedBundle.workouts[0].title = "Push A v2";
    const r2 = await fetch(`${srv.baseUrl}/v1/sync-bundle`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Edit-Token": c1.editToken
      },
      body: JSON.stringify({ ...updatedBundle, code: c1.code })
    });
    assert.equal(r2.status, 200);
    const c2 = await r2.json();
    assert.equal(c2.code, c1.code);

    const watchRes = await fetch(`${srv.baseUrl}/v1/sync-bundle/${c1.code}`);
    const watchData = await watchRes.json();
    assert.equal(watchData.workouts[0].title, "Push A v2");

    // Wrong editToken must NOT overwrite existing code — mints a fresh code instead
    const r3 = await fetch(`${srv.baseUrl}/v1/sync-bundle`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Edit-Token": "wrong-token" },
      body: JSON.stringify({ ...updatedBundle, code: c1.code })
    });
    const c3 = await r3.json();
    assert.notEqual(c3.code, c1.code);
  } finally {
    await srv.close();
  }
});

test("4. Schema validation handles legacy v1 days{}, catalog auto-trimming, and invalid bodies", () => {
  const bad = validateAndNormalizeBundle({ version: 2, workouts: [] });
  assert.equal(bad.ok, false);

  const legacy = validateAndNormalizeBundle({
    version: 1,
    catalog: [{ id: "bp", name: "Bench", weight: 55 }],
    days: {
      1: { title: "Day 1", exercises: [{ id: "bp", sets: 4, targetReps: 10 }] }
    }
  });
  assert.equal(legacy.ok, true);
  assert.equal(legacy.watchBundle.workouts[0].title, "Day 1");
  assert.equal(legacy.watchBundle.workouts[0].exercises[0].weight, 55);

  // Stress test with 60 catalog entries + 6 workouts: watchBundle must trim catalog to stay <= 7800 B
  const bigCatalog = Array.from({ length: 60 }, (_, i) => ({
    id: `ex_${i}`,
    name: `Exercise Number ${i} Long`,
    group: "Full Body",
    weight: 20 + i
  }));
  const workouts = Array.from({ length: 4 }, (_, w) => ({
    id: `plan_${w}`,
    title: `Workout Plan ${w}`,
    exercises: Array.from({ length: 5 }, (_, e) => ({
      id: `ex_${e}`,
      name: `Exercise ${e}`,
      group: "Chest",
      sets: 3,
      reps: 10,
      weight: 40,
      restSec: 90
    }))
  }));
  const trimmed = validateAndNormalizeBundle({ version: 2, catalog: bigCatalog, workouts });
  assert.equal(trimmed.ok, true);
  assert.ok(trimmed.byteSize <= MAX_WATCH_BYTES);
  assert.equal(trimmed.shareBundle.catalog.length, 60);
});

test("5. Optional Firebase Auth /v1/user/backup enforces Bearer token and persists user backup", async () => {
  const srv = await startTestServer({
    tokenVerifier: async (token) => (token === "valid-firebase-jwt" ? { uid: "uid_user_42" } : null)
  });
  try {
    // Missing auth -> 401
    const unauth = await fetch(`${srv.baseUrl}/v1/user/backup`);
    assert.equal(unauth.status, 401);

    // Save backup with valid Bearer token
    const saveRes = await fetch(`${srv.baseUrl}/v1/user/backup`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: "Bearer valid-firebase-jwt"
      },
      body: JSON.stringify({ plans: sampleBundle().workouts, logsCount: 12 })
    });
    assert.equal(saveRes.status, 200);

    // Fetch backup back
    const getRes = await fetch(`${srv.baseUrl}/v1/user/backup`, {
      headers: { Authorization: "Bearer valid-firebase-jwt" }
    });
    assert.equal(getRes.status, 200);
    const data = await getRes.json();
    assert.equal(data.uid, "uid_user_42");
    assert.equal(data.payload.logsCount, 12);
  } finally {
    await srv.close();
  }
});

test("6. Cloudflare R2 SigV4 signer & FileStorageAdapter atomic roundtrip", async () => {
  const r2 = new R2StorageAdapter({
    accountId: "acc123",
    accessKeyId: "AKIA_TEST",
    secretAccessKey: "SECRET_TEST",
    bucket: "strengthhud-sync"
  });
  const signed = r2.signRequest(
    "PUT",
    "bundles/K7M2P9",
    Buffer.from('{"ok":true}'),
    "application/json",
    new Date("2026-12-25T12:00:00.000Z")
  );
  assert.equal(signed.url, "https://acc123.r2.cloudflarestorage.com/strengthhud-sync/bundles/K7M2P9");
  assert.equal(signed.headers["x-amz-date"], "20261225T120000Z");
  assert.match(signed.headers.Authorization, /^AWS4-HMAC-SHA256 Credential=AKIA_TEST\/20261225\/auto\/s3\/aws4_request/);
  assert.match(signed.headers.Authorization, /Signature=[0-9a-f]{64}$/);

  const tmpDir = await fs.mkdtemp(path.join(os.tmpdir(), "shud-fs-"));
  try {
    const fsStore = new FileStorageAdapter(tmpDir);
    assert.equal(await fsStore.getJson("bundles/MISSING"), null);
    await fsStore.putJson("bundles/K7M2P9", { code: "K7M2P9", count: 3 });
    const loaded = await fsStore.getJson("bundles/K7M2P9");
    assert.deepEqual(loaded, { code: "K7M2P9", count: 3 });
  } finally {
    await fs.rm(tmpDir, { recursive: true, force: true });
  }
});

test("7. Web importer parses EN/RU/PL text plans and binary Garmin .FIT workouts", () => {
  const text = `
Push & Core
Warmup 5 min
1. Bench Press 4x10 60kg rest 120s
2. 1-Arm DB Row 3x12 45lb
A1. Lateral Raise 3х15 8 кг
A2. Push-Ups 3x20 BW
Plank Hold 3x60s
Cooldown 10m
  `;
  const plan = parseTextWorkout(text);
  assert.equal(plan.title, "Push & Core");
  assert.equal(plan.warmupSec, 300);
  assert.equal(plan.cooldownSec, 600);
  assert.equal(plan.exercises.length, 5);
  assert.equal(plan.exercises[0].restSec, 120);
  assert.equal(plan.exercises[1].uni, true);
  assert.ok(Math.abs(plan.exercises[1].weight - 20.4) < 0.3);
  assert.equal(plan.exercises[2].ss, "A");
  assert.equal(plan.exercises[3].bw, true);
  assert.equal(plan.exercises[4].timed, true);
  assert.equal(plan.exercises[4].targetSec, 60);

  // Build minimal valid binary Garmin .FIT file (Msg 26 + Msg 27)
  const body = [];
  const pushBytes = (...arr) => body.push(...arr);
  const pushStr = (s, len) => {
    const b = Array.from(Buffer.from(s, "utf8")).slice(0, len - 1);
    while (b.length < len) b.push(0);
    body.push(...b);
  };
  const pushU32 = (v) => body.push(v & 0xff, (v >>> 8) & 0xff, (v >>> 16) & 0xff, (v >>> 24) & 0xff);

  // Local 0 = Global 26 (workout)
  pushBytes(0x40, 0, 0, 26, 0, 1, 8, 16, 0x07);
  pushBytes(0x00);
  pushStr("FIT Web Legs", 16);

  // Local 1 = Global 27 (workout_step)
  pushBytes(0x41, 0, 0, 27, 0, 4, 0, 16, 0x07, 1, 1, 0x00, 2, 4, 0x86, 7, 1, 0x00);
  // Step 1: Warmup 5 min
  pushBytes(0x01); pushStr("Warmup", 16); pushBytes(0); pushU32(300_000); pushBytes(2);
  // Step 2: Barbell Squat 8 reps
  pushBytes(0x01); pushStr("Barbell Squat", 16); pushBytes(29); pushU32(8); pushBytes(0);
  // Step 3: Rest 120s
  pushBytes(0x01); pushStr("Rest", 16); pushBytes(0); pushU32(120_000); pushBytes(1);

  const sz = body.length;
  const header = [14, 0x20, 0, 0x08, sz & 0xff, (sz >>> 8) & 0xff, (sz >>> 16) & 0xff, (sz >>> 24) & 0xff, 0x2e, 0x46, 0x49, 0x54, 0, 0];
  const fitBytes = new Uint8Array([...header, ...body, 0, 0]);

  const fitPlan = parseFitWorkoutBytes(fitBytes);
  assert.equal(fitPlan.title, "FIT Web Legs");
  assert.equal(fitPlan.warmupSec, 300);
  assert.equal(fitPlan.exercises.length, 1);
  assert.equal(fitPlan.exercises[0].name, "Barbell Squat");
  assert.equal(fitPlan.exercises[0].reps, 8);
  assert.equal(fitPlan.exercises[0].restSec, 120);
});

test("8. Static PWA and store-compliant /privacy & /support routes serve cleanly", async () => {
  const srv = await startTestServer();
  try {
    const routes = [
      { url: "/", mime: "text/html", contains: 'data-lang="de"' },
      { url: "/privacy", mime: "text/html", contains: "pl.sergiuszmalcew.strengthhud" },
      { url: "/support", mime: "text/html", contains: "Pair Watch" },
      { url: "/manifest.webmanifest", mime: "application/manifest+json", contains: "Strength HUD" },
      { url: "/sw.js", mime: "application/javascript", contains: "CACHE_NAME" }
    ];
    for (const r of routes) {
      const res = await fetch(`${srv.baseUrl}${r.url}`);
      assert.equal(res.status, 200, `Expected 200 for ${r.url}`);
      assert.ok(res.headers.get("content-type").includes(r.mime), `MIME mismatch for ${r.url}`);
      const text = await res.text();
      assert.ok(text.includes(r.contains), `Expected '${r.contains}' in ${r.url}`);
    }
  } finally {
    await srv.close();
  }
});

test("9. Watch-First Hardware Pairing lifecycle (pair/start -> pair/claim -> workspace/plans -> watch/sync)", async () => {
  const srv = await startTestServer();
  try {
    const watchId = "garmin_hw_sha1_998877665544";

    // Step 1: Watch requests 6-char pairing code
    const startRes = await fetch(`${srv.baseUrl}/v1/watch/pair/start`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ watchId })
    });
    assert.equal(startRes.status, 200);
    const startData = await startRes.json();
    assert.match(startData.pairCode, /^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}$/);
    assert.equal(startData.paired, false);
    assert.equal(startData.license.pro, false);

    // Step 2: Companion claims pairCode -> gets workspaceId & editToken
    const claimRes = await fetch(`${srv.baseUrl}/v1/watch/pair/claim`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ pairCode: startData.pairCode })
    });
    assert.equal(claimRes.status, 200);
    const claimed = await claimRes.json();
    assert.equal(claimed.watchId, watchId);
    assert.ok(claimed.workspaceId.startsWith("ws_"));
    assert.ok(claimed.editToken.length >= 16);

    // Step 3: Companion pushes workouts to workspace (unauthorized rejected, authorized accepted)
    const unauthPush = await fetch(`${srv.baseUrl}/v1/workspace/${claimed.workspaceId}/plans`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Edit-Token": "bad-token" },
      body: JSON.stringify(sampleBundle())
    });
    assert.equal(unauthPush.status, 401);

    const pushRes = await fetch(`${srv.baseUrl}/v1/workspace/${claimed.workspaceId}/plans`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Edit-Token": claimed.editToken },
      body: JSON.stringify(sampleBundle())
    });
    assert.equal(pushRes.status, 200);

    // Step 4: Watch pulls plans by hardware watchId (zero manual sync code!)
    const watchSyncRes = await fetch(`${srv.baseUrl}/v1/watch/sync?watchId=${watchId}`);
    assert.equal(watchSyncRes.status, 200);
    const watchPayload = await watchSyncRes.json();
    assert.equal(watchPayload.version, 2);
    assert.equal(watchPayload.workouts[0].title, "Push A");
    assert.equal(watchPayload.license.pro, false);
  } finally {
    await srv.close();
  }
});

test("10. Watch Cloud Workout Log upload migrates on claim and serves Web/App history", async () => {
  const srv = await startTestServer();
  try {
    const watchId = "garmin_hw_log_1122334455";
    const sampleLog = {
      logId: "log_1798225000_1",
      planId: "push_a",
      title: "Push A",
      startedAt: 1798222000,
      durSec: 3000,
      totalSets: 12,
      totalReps: 120,
      totalVolKg: 4800
    };

    // Watch uploads log even before pairing
    const logRes = await fetch(`${srv.baseUrl}/v1/watch/log`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ watchId, log: sampleLog })
    });
    assert.equal(logRes.status, 200);

    // Claim via direct BLE watchId -> pre-pairing log automatically migrates into workspace
    const claimRes = await fetch(`${srv.baseUrl}/v1/watch/pair/claim`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ watchId })
    });
    const claimed = await claimRes.json();

    // Fetch workspace logs with editToken
    const logsRes = await fetch(`${srv.baseUrl}/v1/workspace/${claimed.workspaceId}/logs`, {
      headers: { "X-Edit-Token": claimed.editToken }
    });
    assert.equal(logsRes.status, 200);
    const logsData = await logsRes.json();
    assert.equal(logsData.logs.length, 1);
    assert.equal(logsData.logs[0].logId, "log_1798225000_1");
    assert.equal(logsData.logs[0].totalVolKg, 4800);
  } finally {
    await srv.close();
  }
});

test("11. Billing Webhook HMAC-SHA256 activates & revokes watch-side Lifetime Pro", async () => {
  const secret = "whsec_test_strengthhud_2026";
  const srv = await startTestServer({
    billingWebhookSecret: secret,
    proCheckoutUrl: "https://checkout.example.com/pro"
  });
  try {
    const watchId = "garmin_hw_pro_5566778899";

    // Tampered signature must fail 401
    const bodyStr = JSON.stringify({
      meta: { event_name: "order_created", custom_data: { watchId } },
      data: { id: "ord_101" }
    });
    const badRes = await fetch(`${srv.baseUrl}/v1/billing/webhook`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Signature": "deadbeef" },
      body: bodyStr
    });
    assert.equal(badRes.status, 401);

    // Valid HMAC-SHA256 signature unlocks Lifetime Pro permanently for watchId
    const sig = crypto.createHmac("sha256", secret).update(bodyStr).digest("hex");
    const okRes = await fetch(`${srv.baseUrl}/v1/billing/webhook`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Signature": sig },
      body: bodyStr
    });
    assert.equal(okRes.status, 200);
    const okData = await okRes.json();
    assert.equal(okData.pro, true);
    assert.equal(okData.plan, "lifetime");

    // License endpoint reflects Pro
    const licRes = await fetch(`${srv.baseUrl}/v1/watch/license?watchId=${watchId}`);
    assert.equal(licRes.status, 200);
    const licData = await licRes.json();
    assert.equal(licData.pro, true);

    // Refund webhook revokes Pro
    const refundBody = JSON.stringify({
      meta: { event_name: "order_refunded", custom_data: { watchId } },
      data: { id: "ord_101" }
    });
    const refundSig = crypto.createHmac("sha256", secret).update(refundBody).digest("hex");
    const refRes = await fetch(`${srv.baseUrl}/v1/billing/webhook`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Signature": refundSig },
      body: refundBody
    });
    assert.equal(refRes.status, 200);
    const afterLic = await (await fetch(`${srv.baseUrl}/v1/watch/license?watchId=${watchId}`)).json();
    assert.equal(afterLic.pro, false);

    // /v1/config exposes Web Checkout URL
    const cfg = await (await fetch(`${srv.baseUrl}/v1/config`)).json();
    assert.equal(cfg.checkoutUrl, "https://checkout.example.com/pro");

    // Short QR URL /p/:code redirects 302 to /?pair=:code
    const qrRedirect = await fetch(`${srv.baseUrl}/p/3z2mtt`, { redirect: "manual" });
    assert.equal(qrRedirect.status, 302);
    assert.equal(qrRedirect.headers.get("location"), "/?pair=3Z2MTT");
  } finally {
    await srv.close();
  }
});

test("12. Admin QA Tester License API enforces X-Admin-Key and toggles Pro for test watchId", async () => {
  const adminKey = "qa_secret_admin_key_2026";
  const srv = await startTestServer({ adminApiKey: adminKey });
  try {
    const watchId = "garmin_qa_watch_77778888";

    // Wrong admin key -> 401
    const unauth = await fetch(`${srv.baseUrl}/v1/admin/license`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Admin-Key": "wrong" },
      body: JSON.stringify({ watchId, pro: true })
    });
    assert.equal(unauth.status, 401);

    // Valid admin key grants QA Tester Pro
    const grant = await fetch(`${srv.baseUrl}/v1/admin/license`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Admin-Key": adminKey },
      body: JSON.stringify({ watchId, pro: true, plan: "qa_tester", note: "Developer Fenix 7X" })
    });
    assert.equal(grant.status, 200);
    const grantData = await grant.json();
    assert.equal(grantData.pro, true);
    assert.equal(grantData.plan, "qa_tester");

    // Watch license check returns Pro
    const lic1 = await (await fetch(`${srv.baseUrl}/v1/watch/license?watchId=${watchId}`)).json();
    assert.equal(lic1.pro, true);
    assert.equal(lic1.plan, "qa_tester");

    // Revoke back to free to re-test trial flow
    const revoke = await fetch(`${srv.baseUrl}/v1/admin/license`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Admin-Key": adminKey },
      body: JSON.stringify({ watchId, pro: false })
    });
    assert.equal(revoke.status, 200);
    const lic2 = await (await fetch(`${srv.baseUrl}/v1/watch/license?watchId=${watchId}`)).json();
    assert.equal(lic2.pro, false);
  } finally {
    await srv.close();
  }
});

test("13. Workspace GET plans + Admin backup & restore snapshot roundtrip", async () => {
  const adminKey = "backup_admin_secret_2026";
  const srv1 = await startTestServer({ adminApiKey: adminKey });
  let snapshot;
  let workspaceId;
  let editToken;
  try {
    // Pair watch & push plans
    const pairStart = await (await fetch(`${srv1.baseUrl}/v1/watch/pair/start`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ watchId: "garmin_backup_watch_99" })
    })).json();
    const claim = await (await fetch(`${srv1.baseUrl}/v1/watch/pair/claim`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ pairCode: pairStart.pairCode })
    })).json();
    workspaceId = claim.workspaceId;
    editToken = claim.editToken;

    const pushRes = await fetch(`${srv1.baseUrl}/v1/workspace/${workspaceId}/plans`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Edit-Token": editToken },
      body: JSON.stringify({
        version: 2,
        workouts: [{ id: "d1", title: "Day 1: Back", exercises: [{ id: "row", name: "Row", sets: 4, reps: 12, weight: 50, restSec: 90 }] }]
      })
    });
    assert.equal(pushRes.status, 200);

    // GET /v1/workspace/:id/plans returns saved plans
    const pullRes = await fetch(`${srv1.baseUrl}/v1/workspace/${workspaceId}/plans`, {
      headers: { "X-Edit-Token": editToken }
    });
    assert.equal(pullRes.status, 200);
    const pulled = await pullRes.json();
    assert.equal(pulled.bundle.workouts.length, 1);
    assert.equal(pulled.bundle.workouts[0].title, "Day 1: Back");

    // Unauthorized backup -> 401
    const unauth = await fetch(`${srv1.baseUrl}/v1/admin/backup`, {
      headers: { "X-Admin-Key": "nope" }
    });
    assert.equal(unauth.status, 401);

    // Authorized backup exports workspace + watch link
    const bakRes = await fetch(`${srv1.baseUrl}/v1/admin/backup`, {
      headers: { "X-Admin-Key": adminKey }
    });
    assert.equal(bakRes.status, 200);
    snapshot = await bakRes.json();
    assert.equal(snapshot.ok, true);
    assert.ok(snapshot.count >= 2);
    assert.ok(snapshot.records[`workspaces/${workspaceId}`]);
    assert.ok(snapshot.records["watches/garmin_backup_watch_99"]);
  } finally {
    await srv1.close();
  }

  // Restore snapshot into a brand-new server instance (simulates Railway -> Firestore migration)
  const srv2 = await startTestServer({ adminApiKey: adminKey });
  try {
    const restRes = await fetch(`${srv2.baseUrl}/v1/admin/restore`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Admin-Key": adminKey },
      body: JSON.stringify({ records: snapshot.records })
    });
    assert.equal(restRes.status, 200);
    const restData = await restRes.json();
    assert.equal(restData.restored, snapshot.count);

    // Verify restored plans are immediately readable by watch & web
    const pull2 = await (await fetch(`${srv2.baseUrl}/v1/workspace/${workspaceId}/plans`, {
      headers: { "X-Edit-Token": editToken }
    })).json();
    assert.equal(pull2.bundle.workouts[0].title, "Day 1: Back");
  } finally {
    await srv2.close();
  }
});

test("14. Incremental backup creates base, skips unchanged runs, and writes delta-only on changes", async () => {
  const { runIncrementalBackup } = await import("../scripts/backup-sync.mjs");
  const adminKey = "inc_backup_secret_2026";
  const srv = await startTestServer({ adminApiKey: adminKey });
  const tmpBackupDir = await fs.mkdtemp(path.join(os.tmpdir(), "shud-inc-bak-"));
  try {
    // Seed 1 watch + workspace
    const pairStart = await (await fetch(`${srv.baseUrl}/v1/watch/pair/start`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ watchId: "garmin_inc_watch_1" })
    })).json();
    const claim = await (await fetch(`${srv.baseUrl}/v1/watch/pair/claim`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ pairCode: pairStart.pairCode })
    })).json();

    // Run 1: creates base-*.json + latest.json + manifest.json
    const r1 = await runIncrementalBackup({ baseUrl: srv.baseUrl, adminKey, backupDir: tmpBackupDir });
    assert.equal(r1.changed, true);
    assert.ok(path.basename(r1.outFile).startsWith("base-"));

    // Run 2 (no changes): skipped! No delta created
    const r2 = await runIncrementalBackup({ baseUrl: srv.baseUrl, adminKey, backupDir: tmpBackupDir });
    assert.equal(r2.changed, false);

    // Push a workout -> Run 3 creates deltas/delta-*.json with ONLY the updated workspace
    await fetch(`${srv.baseUrl}/v1/workspace/${claim.workspaceId}/plans`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Edit-Token": claim.editToken },
      body: JSON.stringify({
        version: 2,
        workouts: [{ id: "d1", title: "Updated Plan", exercises: [{ id: "bp", name: "Bench", sets: 3, reps: 10, weight: 60, restSec: 90 }] }]
      })
    });
    const r3 = await runIncrementalBackup({ baseUrl: srv.baseUrl, adminKey, backupDir: tmpBackupDir });
    assert.equal(r3.changed, true);
    assert.ok(path.basename(r3.outFile).startsWith("delta-"));
    assert.equal(r3.updatedCount, 1);
    assert.equal(r3.addedCount, 0);
    const delta = JSON.parse(await fs.readFile(r3.outFile, "utf8"));
    assert.equal(delta.type, "delta");
    assert.deepEqual(Object.keys(delta.updated), [`workspaces/${claim.workspaceId}`]);
  } finally {
    await srv.close();
    await fs.rm(tmpBackupDir, { recursive: true, force: true });
  }
});

test("15. Server-side S3 incremental backup scheduler, /health status, and restore-latest", async () => {
  const { S3BucketClient } = await import("../src/backupScheduler.mjs");
  // Verify virtual-host S3 SigV4 URL construction for Railway Buckets
  const s3 = new S3BucketClient({
    endpoint: "https://t3.storageapi.dev",
    bucket: "strength-hud-backups-test",
    region: "auto",
    accessKeyId: "AKIA_TEST",
    secretAccessKey: "SECRET_TEST"
  });
  const signed = s3.signRequest("PUT", "backups/latest.json", Buffer.from("{}"));
  assert.equal(signed.url, "https://strength-hud-backups-test.t3.storageapi.dev/backups/latest.json");
  assert.equal(signed.headers.host, "strength-hud-backups-test.t3.storageapi.dev");
  assert.ok(signed.headers.Authorization.startsWith("AWS4-HMAC-SHA256 Credential=AKIA_TEST/"));

  // In-memory S3 bucket mock
  const bucketMap = new Map();
  const mockBucket = {
    bucket: "strength-hud-backups-mock",
    async putJson(key, obj) { bucketMap.set(key, JSON.stringify(obj)); },
    async getJson(key) { return bucketMap.has(key) ? JSON.parse(bucketMap.get(key)) : null; }
  };

  const adminKey = "s3_backup_admin_2026";
  const srv = await startTestServer({ adminApiKey: adminKey, backupBucket: mockBucket });
  try {
    // Seed a paired watch + plan
    const ps = await (await fetch(`${srv.baseUrl}/v1/watch/pair/start`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ watchId: "garmin_s3_watch_42" })
    })).json();
    const cl = await (await fetch(`${srv.baseUrl}/v1/watch/pair/claim`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ pairCode: ps.pairCode })
    })).json();
    await fetch(`${srv.baseUrl}/v1/workspace/${cl.workspaceId}/plans`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Edit-Token": cl.editToken },
      body: JSON.stringify({
        version: 2,
        workouts: [{ id: "d1", title: "S3 Day 1", exercises: [{ id: "sq", name: "Squat", sets: 4, reps: 8, weight: 100, restSec: 120 }] }]
      })
    });

    // Trigger 1: creates base-*.json + latest.json + manifest.json
    const run1 = await (await fetch(`${srv.baseUrl}/v1/admin/backup/run`, {
      method: "POST",
      headers: { "X-Admin-Key": adminKey }
    })).json();
    assert.equal(run1.ok, true);
    assert.equal(run1.changed, true);
    assert.ok(run1.fileKey.startsWith("backups/base-"));

    // Trigger 2 (no changes): unchanged, zero new files in bucket
    const sizeBefore = bucketMap.size;
    const run2 = await (await fetch(`${srv.baseUrl}/v1/admin/backup/run`, {
      method: "POST",
      headers: { "X-Admin-Key": adminKey }
    })).json();
    assert.equal(run2.ok, true);
    assert.equal(run2.changed, false);
    assert.equal(bucketMap.size, sizeBefore);

    // /health reports backup status
    const health = await (await fetch(`${srv.baseUrl}/health`)).json();
    assert.equal(health.backup.enabled, true);
    assert.equal(health.backup.bucket, "strength-hud-backups-mock");
    assert.equal(health.backup.lastResult, "unchanged");

    // Restore directly from S3 latest.json into a fresh server
    const srv2 = await startTestServer({ adminApiKey: adminKey, backupBucket: mockBucket });
    try {
      const rest = await (await fetch(`${srv2.baseUrl}/v1/admin/backup/restore-latest`, {
        method: "POST",
        headers: { "X-Admin-Key": adminKey }
      })).json();
      assert.equal(rest.ok, true);
      assert.ok(rest.restored >= 2);
      const pulled = await (await fetch(`${srv2.baseUrl}/v1/workspace/${cl.workspaceId}/plans`, {
        headers: { "X-Edit-Token": cl.editToken }
      })).json();
      assert.equal(pulled.bundle.workouts[0].title, "S3 Day 1");
    } finally {
      await srv2.close();
    }
  } finally {
    await srv.close();
  }
});

test("16. Adaptive Coach goal & watch biometric log fields roundtrip cleanly", async () => {
  const srv = await startTestServer();
  try {
    const ps = await (await fetch(`${srv.baseUrl}/v1/watch/pair/start`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ watchId: "garmin_coach_watch_46" })
    })).json();
    const cl = await (await fetch(`${srv.baseUrl}/v1/watch/pair/claim`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ pairCode: ps.pairCode })
    })).json();

    // Push plans with explicit Adaptive Coach goal
    const pushRes = await fetch(`${srv.baseUrl}/v1/workspace/${cl.workspaceId}/plans`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-Edit-Token": cl.editToken },
      body: JSON.stringify({
        version: 2,
        goal: "fat_loss",
        workouts: [{ id: "d1", title: "1: Back & Arms", exercises: [{ id: "lat", name: "Lat", group: "Back", sets: 4, reps: 15, weight: 50, restSec: 90 }] }]
      })
    });
    assert.equal(pushRes.status, 200);

    // Watch sync receives goal field in < 7800 B payload
    const watchBundle = await (await fetch(`${srv.baseUrl}/v1/watch/sync?watchId=garmin_coach_watch_46`)).json();
    assert.equal(watchBundle.goal, "fat_loss");

    // Watch uploads workout log with biometrics & deload flag
    const logRes = await fetch(`${srv.baseUrl}/v1/watch/log`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        watchId: "garmin_coach_watch_46",
        log: {
          logId: "log_coach_1",
          planId: "d1",
          title: "1: Back & Arms",
          totalSets: 4,
          totalVolKg: 3000,
          deload: false,
          biometrics: { age: 46, wtKg: 92, bb: 76, recH: 4, stress: 28, zone: "green" }
        }
      })
    });
    assert.equal(logRes.status, 200);

    const logsData = await (await fetch(`${srv.baseUrl}/v1/workspace/${cl.workspaceId}/logs`, {
      headers: { "X-Edit-Token": cl.editToken }
    })).json();
    assert.equal(logsData.logs[0].biometrics.age, 46);
    assert.equal(logsData.logs[0].biometrics.zone, "green");
  } finally {
    await srv.close();
  }
});
