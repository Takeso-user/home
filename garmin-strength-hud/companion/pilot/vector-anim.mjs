// Style B Pilot: Commercial-grade 60fps Vector Articulated Mannequin + Gym Equipment Engine
// Renders crisp dark-theme Strength HUD exercise animations via HTML5 Canvas / SVG-ready math
// Zero external dependencies; identical vector data can drive Web Canvas, SwiftUI Canvas, and Compose Canvas.

function lerp(a, b, t) {
  return a + (b - a) * t;
}

function lerpPt(p1, p2, t) {
  return [lerp(p1[0], p2[0], t), lerp(p1[1], p2[1], t)];
}

// Smooth athletic rep tempo: brief pause at start, controlled concentric, hold at peak, smooth eccentric
function repPhase(timeSec, periodSec = 2.8) {
  const u = ((timeSec % periodSec) + periodSec) % periodSec / periodSec;
  // 0.00..0.10 hold start (0)
  // 0.10..0.46 move to peak (0 -> 1)
  // 0.46..0.60 hold peak (1)
  // 0.60..0.96 return to start (1 -> 0)
  // 0.96..1.00 hold start (0)
  if (u < 0.10) return 0;
  if (u < 0.46) {
    const x = (u - 0.10) / 0.36;
    return 0.5 - 0.5 * Math.cos(Math.PI * x);
  }
  if (u < 0.60) return 1;
  if (u < 0.96) {
    const x = (u - 0.60) / 0.36;
    return 0.5 + 0.5 * Math.cos(Math.PI * x);
  }
  return 0;
}

// Tapered anatomical limb segment (capsule with thicker proximal end & athletic silhouette)
function drawTaperedLimb(ctx, a, b, rA, rB, fill, stroke = null, glow = false) {
  const dx = b[0] - a[0];
  const dy = b[1] - a[1];
  const len = Math.hypot(dx, dy) || 1;
  const nx = -dy / len;
  const ny = dx / len;
  const ang = Math.atan2(dy, dx);

  ctx.save();
  if (glow) {
    ctx.shadowColor = "rgba(255, 68, 85, 0.55)";
    ctx.shadowBlur = 14;
  }
  ctx.beginPath();
  ctx.arc(a[0], a[1], rA, ang + Math.PI / 2, ang - Math.PI / 2, false);
  ctx.arc(b[0], b[1], rB, ang - Math.PI / 2, ang + Math.PI / 2, false);
  ctx.closePath();
  ctx.fillStyle = fill;
  ctx.fill();
  if (stroke) {
    ctx.strokeStyle = stroke;
    ctx.lineWidth = 1.4;
    ctx.stroke();
  }
  ctx.restore();
}

// Sculpted torso polygon between pelvis and shoulders
function drawTorso(ctx, hip, shoulder, wHip, wShldr, fill, highlightSide = null, phase = 0) {
  const dx = shoulder[0] - hip[0];
  const dy = shoulder[1] - hip[1];
  const len = Math.hypot(dx, dy) || 1;
  const nx = -dy / len;
  const ny = dx / len;

  const hL = [hip[0] + nx * wHip, hip[1] + ny * wHip];
  const hR = [hip[0] - nx * wHip, hip[1] - ny * wHip];
  const sL = [shoulder[0] + nx * wShldr, shoulder[1] + ny * wShldr];
  const sR = [shoulder[0] - nx * wShldr, shoulder[1] - ny * wShldr];

  ctx.save();
  ctx.beginPath();
  ctx.moveTo(hL[0], hL[1]);
  ctx.quadraticCurveTo(lerp(hL[0], sL[0], 0.55), lerp(hL[1], sL[1], 0.55), sL[0], sL[1]);
  ctx.quadraticCurveTo(shoulder[0] + dx * 0.08, shoulder[1] + dy * 0.08, sR[0], sR[1]);
  ctx.quadraticCurveTo(lerp(sR[0], hR[0], 0.45), lerp(sR[1], hR[1], 0.45), hR[0], hR[1]);
  ctx.closePath();
  ctx.fillStyle = fill;
  ctx.fill();
  ctx.strokeStyle = "#475569";
  ctx.lineWidth = 1.4;
  ctx.stroke();

  // Optional active muscle accent overlay on chest or lats/back
  // Note: for hip->shoulder pointing UP (dy < 0), (nx, ny) = (-dy/len, dx/len) points RIGHT (+X).
  // For Seated Row (athlete facing LEFT): back is on RIGHT (+nx = sL/hL).
  // For Bench Press (head LEFT, lying on back): chest is UP (-ny -> sR/hR since dx < 0 => ny < 0 => -ny > 0, wait: dx < 0 => ny = dx/len < 0 so +ny is UP = sL/hL!).
  if (highlightSide === "back" || highlightSide === "chest") {
    ctx.save();
    ctx.shadowColor = `rgba(255, 68, 85, ${0.35 + 0.45 * phase})`;
    ctx.shadowBlur = 12 + 8 * phase;
    const isChest = highlightSide === "chest";
    const startFrac = isChest ? 0.56 : 0.34;
    const midFrac = isChest ? 0.84 : 0.72;
    const bulge = isChest ? 5 : 4;
    ctx.beginPath();
    ctx.moveTo(lerp(hL[0], sL[0], startFrac), lerp(hL[1], sL[1], startFrac));
    ctx.quadraticCurveTo(
      lerp(hL[0], sL[0], midFrac) + nx * bulge,
      lerp(hL[1], sL[1], midFrac) + ny * bulge,
      sL[0] - nx * 1,
      sL[1] - ny * 1
    );
    ctx.lineTo(lerp(sL[0], sR[0], 0.42), lerp(sL[1], sR[1], 0.42));
    ctx.quadraticCurveTo(
      lerp(hip[0], shoulder[0], 0.62) + nx * 2,
      lerp(hip[1], shoulder[1], 0.62) + ny * 2,
      lerp(hL[0], sL[0], startFrac),
      lerp(hL[1], sL[1], startFrac)
    );
    ctx.closePath();
    ctx.fillStyle = `rgba(255, 68, 85, ${0.76 + 0.24 * phase})`;
    ctx.fill();
    ctx.restore();
  }
  ctx.restore();
}

function drawHead(ctx, center, r = 15) {
  ctx.save();
  const g = ctx.createRadialGradient(center[0] - 4, center[1] - 4, 2, center[0], center[1], r);
  g.addColorStop(0, "#E2E8F0");
  g.addColorStop(1, "#94A3B8");
  ctx.beginPath();
  ctx.arc(center[0], center[1], r, 0, Math.PI * 2);
  ctx.fillStyle = g;
  ctx.fill();
  ctx.strokeStyle = "#475569";
  ctx.lineWidth = 1.4;
  ctx.stroke();
  ctx.restore();
}

function drawMotionArrow(ctx, x1, y1, x2, y2, phase) {
  ctx.save();
  const alpha = 0.28 + 0.42 * Math.sin(phase * Math.PI);
  ctx.strokeStyle = `rgba(0, 187, 255, ${alpha})`;
  ctx.fillStyle = `rgba(0, 187, 255, ${alpha})`;
  ctx.lineWidth = 2.2;
  ctx.setLineDash([5, 5]);
  ctx.beginPath();
  ctx.moveTo(x1, y1);
  ctx.lineTo(x2, y2);
  ctx.stroke();
  ctx.setLineDash([]);

  const drawHeadAt = (px, py, ang) => {
    ctx.beginPath();
    ctx.moveTo(px, py);
    ctx.lineTo(px - Math.cos(ang - 0.45) * 8, py - Math.sin(ang - 0.45) * 8);
    ctx.lineTo(px - Math.cos(ang + 0.45) * 8, py - Math.sin(ang + 0.45) * 8);
    ctx.closePath();
    ctx.fill();
  };
  const ang = Math.atan2(y2 - y1, x2 - x1);
  drawHeadAt(x2, y2, ang);
  drawHeadAt(x1, y1, ang + Math.PI);
  ctx.restore();
}

function drawFloor(ctx, W, y) {
  ctx.save();
  ctx.strokeStyle = "#2A3342";
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(36, y);
  ctx.lineTo(W - 36, y);
  ctx.stroke();
  ctx.restore();
}

function drawWeightPlate(ctx, cx, cy, r = 30) {
  ctx.save();
  // Outer plate
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.fillStyle = "#2B3544";
  ctx.fill();
  ctx.strokeStyle = "#64748B";
  ctx.lineWidth = 2;
  ctx.stroke();
  // Cyan accent ring
  ctx.beginPath();
  ctx.arc(cx, cy, r * 0.72, 0, Math.PI * 2);
  ctx.strokeStyle = "#00BBFF";
  ctx.lineWidth = 3;
  ctx.stroke();
  // Inner hub
  ctx.beginPath();
  ctx.arc(cx, cy, r * 0.24, 0, Math.PI * 2);
  ctx.fillStyle = "#94A3B8";
  ctx.fill();
  ctx.strokeStyle = "#1E293B";
  ctx.lineWidth = 1.5;
  ctx.stroke();
  ctx.restore();
}

// ============================================================
// 1. SEATED CABLE ROW (Тяга нижнего блока)
// ============================================================
function drawSeatedRow(ctx, W, H, t) {
  const floorY = 330;
  drawFloor(ctx, W, floorY);

  // Cable Tower (left side)
  ctx.save();
  ctx.fillStyle = "#252F3D";
  ctx.strokeStyle = "#475569";
  ctx.lineWidth = 1.6;
  // Base bar
  ctx.fillRect(62, floorY - 12, 92, 12);
  ctx.strokeRect(62, floorY - 12, 92, 12);
  // Upright posts
  ctx.fillRect(68, 86, 12, floorY - 98);
  ctx.strokeRect(68, 86, 12, floorY - 98);
  ctx.fillRect(104, 86, 10, floorY - 98);
  ctx.strokeRect(104, 86, 10, floorY - 98);
  // Top cap
  ctx.fillRect(64, 82, 54, 10);
  ctx.strokeRect(64, 82, 54, 10);

  // Moving weight stack (lifts up with t!)
  const stackLift = t * 52;
  const stackTopY = 252 - stackLift;
  for (let i = 0; i < 6; i++) {
    ctx.fillStyle = i < 4 ? "#3B4A60" : "#2D3849";
    ctx.fillRect(79, stackTopY + i * 10, 26, 8);
    ctx.strokeRect(79, stackTopY + i * 10, 26, 8);
  }
  // Pulley housing
  const pulleyX = 114;
  const pulleyY = 216;
  ctx.beginPath();
  ctx.arc(pulleyX, pulleyY, 10, 0, Math.PI * 2);
  ctx.fillStyle = "#334155";
  ctx.fill();
  ctx.stroke();

  // Footplate
  ctx.beginPath();
  ctx.moveTo(148, floorY - 10);
  ctx.lineTo(132, floorY - 48);
  ctx.lineTo(142, floorY - 52);
  ctx.lineTo(158, floorY - 10);
  ctx.closePath();
  ctx.fillStyle = "#334155";
  ctx.fill();
  ctx.stroke();

  // Horizontal bench
  ctx.fillStyle = "#2A3444";
  ctx.beginPath();
  ctx.roundRect(210, 266, 134, 16, 6);
  ctx.fill();
  ctx.stroke();
  ctx.fillRect(226, 282, 10, floorY - 282);
  ctx.strokeRect(226, 282, 10, floorY - 282);
  ctx.fillRect(318, 282, 10, floorY - 282);
  ctx.strokeRect(318, 282, 10, floorY - 282);
  ctx.restore();

  // Athlete skeleton (side view facing left)
  const hip = [268, 254];
  const knee = [208, 250];
  const ankle = [156, 304];
  const shoulder = lerpPt([268, 178], [282, 176], t); // slight chest-proud retraction
  const head = [shoulder[0] - 4, shoulder[1] - 34];
  const hand = lerpPt([196, 216], [262, 224], t);
  const elbow = lerpPt([236, 206], [308, 222], t);

  // Vertical cable inside tower + taut horizontal cyan cable
  ctx.save();
  ctx.strokeStyle = "#64748B";
  ctx.lineWidth = 2;
  ctx.beginPath();
  ctx.moveTo(92, stackTopY);
  ctx.lineTo(92, 94);
  ctx.lineTo(114, 94);
  ctx.lineTo(pulleyX, pulleyY);
  ctx.stroke();

  // Active bright cyan cable
  ctx.strokeStyle = "#00BBFF";
  ctx.shadowColor = "rgba(0, 187, 255, 0.7)";
  ctx.shadowBlur = 8;
  ctx.lineWidth = 3;
  ctx.beginPath();
  ctx.moveTo(pulleyX, pulleyY);
  ctx.lineTo(hand[0] - 10, hand[1]);
  ctx.stroke();
  ctx.restore();

  // V-bar handle
  ctx.save();
  ctx.strokeStyle = "#CBD5E1";
  ctx.lineWidth = 4;
  ctx.lineCap = "round";
  ctx.beginPath();
  ctx.moveTo(hand[0] - 10, hand[1]);
  ctx.lineTo(hand[0], hand[1] - 12);
  ctx.lineTo(hand[0], hand[1] + 12);
  ctx.closePath();
  ctx.stroke();
  ctx.restore();

  // Motion cue arrow above handle
  drawMotionArrow(ctx, 192, 190, 256, 190, t);

  // Far-side leg (dimmed for depth)
  drawTaperedLimb(ctx, [hip[0] - 4, hip[1] - 2], [knee[0] - 5, knee[1] - 3], 14, 10, "#64748B");
  drawTaperedLimb(ctx, [knee[0] - 5, knee[1] - 3], [ankle[0] - 4, ankle[1] - 4], 9.5, 6.5, "#64748B");

  // Torso (with animated coral-red back/lats highlight!)
  drawTorso(ctx, hip, shoulder, 16, 20, "#CBD5E1", "back", t);

  // Shorts
  drawTaperedLimb(ctx, [hip[0] + 4, hip[1]], lerpPt(hip, knee, 0.45), 17, 15, "#1E293B", "#334155");

  // Near leg
  drawTaperedLimb(ctx, lerpPt(hip, knee, 0.35), knee, 14.5, 11, "#CBD5E1", "#475569");
  drawTaperedLimb(ctx, knee, ankle, 10.5, 7, "#CBD5E1", "#475569");
  // Shoe
  drawTaperedLimb(ctx, ankle, [ankle[0] - 14, ankle[1] - 14], 8, 6, "#1E293B", "#475569");

  // Head
  drawHead(ctx, head, 15.5);

  // Near Arm (amber synergist highlight on biceps/rear-delt)
  drawTaperedLimb(ctx, shoulder, elbow, 11, 8.5, "#F5B041", "#92400E");
  drawTaperedLimb(ctx, elbow, hand, 8, 5.5, "#CBD5E1", "#475569");
  // Hand grip dot
  ctx.beginPath();
  ctx.arc(hand[0], hand[1], 6, 0, Math.PI * 2);
  ctx.fillStyle = "#E2E8F0";
  ctx.fill();
}

// ============================================================
// 2. BARBELL BENCH PRESS (Жим штанги лёжа)
// ============================================================
function drawBenchPress(ctx, W, H, t) {
  const floorY = 330;
  drawFloor(ctx, W, floorY);

  // Bench + Rack upright on left
  ctx.save();
  ctx.fillStyle = "#252F3D";
  ctx.strokeStyle = "#475569";
  ctx.lineWidth = 1.6;
  // Rack upright
  ctx.fillRect(68, 164, 12, floorY - 164);
  ctx.strokeRect(68, 164, 12, floorY - 164);
  ctx.fillRect(48, floorY - 12, 54, 12);
  ctx.strokeRect(48, floorY - 12, 54, 12);
  // J-cup
  ctx.strokeStyle = "#94A3B8";
  ctx.lineWidth = 3;
  ctx.beginPath();
  ctx.moveTo(68, 162);
  ctx.lineTo(68, 184);
  ctx.lineTo(84, 184);
  ctx.stroke();

  // Bench pad
  ctx.fillStyle = "#2A3444";
  ctx.strokeStyle = "#475569";
  ctx.lineWidth = 1.6;
  ctx.beginPath();
  ctx.roundRect(80, 260, 198, 18, 6);
  ctx.fill();
  ctx.stroke();
  // Bench front leg
  ctx.fillRect(246, 278, 12, floorY - 278);
  ctx.strokeRect(246, 278, 12, floorY - 278);
  ctx.restore();

  // Athlete lying supine on bench (head left, feet right)
  const head = [108, 244];
  const shoulder = [148, 246];
  const hip = [232, 248];
  const knee = [302, 252];
  const ankle = [304, 322];

  // Barbell moves straight down (t=0 top lockout -> t=1 touching chest)
  const barX = 166;
  const barY = lerp(136, 224, t);
  const hand = [barX, barY];
  const elbow = lerpPt([156, 190], [160, 274], t);

  // Motion cue arrow next to barbell
  drawMotionArrow(ctx, 214, 136, 214, 222, t);

  // Far leg (dimmed)
  drawTaperedLimb(ctx, [hip[0] + 4, hip[1] - 2], [knee[0] + 6, knee[1] - 2], 14, 10, "#64748B");
  drawTaperedLimb(ctx, [knee[0] + 6, knee[1] - 2], [ankle[0] + 6, ankle[1]], 9.5, 6.5, "#64748B");

  // Torso (chest highlighted in coral-red!)
  drawTorso(ctx, hip, shoulder, 15, 19, "#CBD5E1", "chest", t);

  // Shorts
  drawTaperedLimb(ctx, [hip[0] - 4, hip[1]], lerpPt(hip, knee, 0.45), 16.5, 14.5, "#1E293B", "#334155");

  // Near leg
  drawTaperedLimb(ctx, lerpPt(hip, knee, 0.35), knee, 14, 10.5, "#CBD5E1", "#475569");
  drawTaperedLimb(ctx, knee, ankle, 10, 7, "#CBD5E1", "#475569");
  drawTaperedLimb(ctx, ankle, [ankle[0] + 22, ankle[1]], 7, 5, "#1E293B", "#475569");

  // Head
  drawHead(ctx, head, 15);

  // Near arm (amber triceps/front delt)
  drawTaperedLimb(ctx, shoulder, elbow, 10.5, 8.5, "#F5B041", "#92400E");
  drawTaperedLimb(ctx, elbow, hand, 8, 5.5, "#CBD5E1", "#475569");

  // Barbell plate (side view) centered on hand
  drawWeightPlate(ctx, barX, barY, 32);
}

// ============================================================
// 3. BARBELL BACK SQUAT (Приседания со штангой)
// ============================================================
function drawBarbellSquat(ctx, W, H, t) {
  const floorY = 334;
  drawFloor(ctx, W, floorY);

  // Anchored foot on floor (side view facing left)
  const ankle = [208, floorY - 12];
  const toe = [180, floorY - 6];

  // Joint trajectory from standing (t=0) to parallel squat (t=1)
  const knee = lerpPt([204, 250], [164, 260], t);
  const hip = lerpPt([216, 178], [244, 256], t);
  const shoulder = lerpPt([208, 104], [190, 184], t);
  const head = [shoulder[0] - 6, shoulder[1] - 32];

  // Barbell sits cleanly across upper back / rear traps, moving vertically over mid-foot
  const bar = [shoulder[0] + 2, shoulder[1] - 8];
  const elbow = [shoulder[0] + 18, shoulder[1] + 26];
  const hand = [bar[0] + 6, bar[1] + 6];

  // Vertical bar-path guide cue
  drawMotionArrow(ctx, 134, 98, 134, 178, t);

  // Far leg (dimmed for depth)
  drawTaperedLimb(ctx, [hip[0] - 7, hip[1] - 2], [knee[0] - 8, knee[1] - 2], 14, 10, "#64748B");
  drawTaperedLimb(ctx, [knee[0] - 8, knee[1] - 2], [ankle[0] - 8, ankle[1] - 1], 9.5, 6.5, "#64748B");

  // Torso (neutral straight back)
  drawTorso(ctx, hip, shoulder, 16, 19, "#CBD5E1", null, t);

  // Near Quad / Glute active coral-red highlight!
  drawTaperedLimb(ctx, hip, knee, 16.5, 11.5, `rgba(255, 68, 85, ${0.78 + 0.22 * t})`, "#B91C1C", true);
  // Shorts over upper hip/glute
  drawTaperedLimb(ctx, hip, lerpPt(hip, knee, 0.32), 17, 15.5, "#1E293B", "#334155");

  // Shin & Foot
  drawTaperedLimb(ctx, knee, ankle, 10.5, 7, "#CBD5E1", "#475569");
  drawTaperedLimb(ctx, ankle, toe, 7.5, 5.5, "#1E293B", "#475569");

  // Head
  drawHead(ctx, head, 15.5);

  // Arm holding barbell
  drawTaperedLimb(ctx, shoulder, elbow, 9.5, 7.5, "#CBD5E1", "#475569");
  drawTaperedLimb(ctx, elbow, hand, 7.5, 5.5, "#CBD5E1", "#475569");

  // Barbell plate
  drawWeightPlate(ctx, bar[0], bar[1], 30);
}

const RENDERERS = {
  seated_row: drawSeatedRow,
  bench_press: drawBenchPress,
  barbell_squat: drawBarbellSquat
};

/**
 * Mounts a crisp HiDPI 60fps vector exercise animation onto a <canvas>.
 */
export function mountVectorExercise(canvas, exerciseId, opts = {}) {
  const drawFn = RENDERERS[exerciseId];
  if (!drawFn) return () => {};

  const ctx = canvas.getContext("2d");
  const W = 400;
  const H = 400;
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  canvas.width = W * dpr;
  canvas.height = H * dpr;
  ctx.scale(dpr, dpr);

  let rafId = 0;
  const startMs = performance.now();
  const periodSec = opts.periodSec || 2.8;

  function frame(nowMs) {
    const sec = (nowMs - startMs) / 1000;
    const t = repPhase(sec, periodSec);

    ctx.clearRect(0, 0, W, H);
    ctx.fillStyle = "#14181F";
    ctx.fillRect(0, 0, W, H);

    // Subtle radial studio vignette
    const vg = ctx.createRadialGradient(W / 2, H / 2, 40, W / 2, H / 2, 230);
    vg.addColorStop(0, "rgba(0, 187, 255, 0.04)");
    vg.addColorStop(1, "rgba(10, 12, 15, 0.25)");
    ctx.fillStyle = vg;
    ctx.fillRect(0, 0, W, H);

    drawFn(ctx, W, H, t);
    rafId = requestAnimationFrame(frame);
  }

  rafId = requestAnimationFrame(frame);
  return () => cancelAnimationFrame(rafId);
}
