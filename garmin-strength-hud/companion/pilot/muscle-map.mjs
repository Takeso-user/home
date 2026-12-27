// Commercial-grade Anatomical Vector Muscle Map (Front + Back, 20 distinct muscle zones)
// Designed for Strength HUD dark UI (#14181F surface, #FF4455 primary, #FFAA00 secondary).
// Reusable across Web (SVG), and easily exportable/portable to iOS/Android.

export const MUSCLE_LABELS = {
  chest:       { en: "Chest",        ru: "Грудь",             pl: "Klatka" },
  lats:        { en: "Lats",         ru: "Широчайшие",        pl: "Najszersze" },
  traps_upper: { en: "Upper Traps",  ru: "Верх трапеции",     pl: "Kaptury (góra)" },
  traps_mid:   { en: "Mid Back",     ru: "Середина спины",    pl: "Środek pleców" },
  lower_back:  { en: "Lower Back",   ru: "Поясница",          pl: "Prostowniki" },
  delts_front: { en: "Front Delts",  ru: "Передние дельты",   pl: "Barki (przód)" },
  delts_side:  { en: "Side Delts",   ru: "Средние дельты",    pl: "Barki (bok)" },
  delts_rear:  { en: "Rear Delts",   ru: "Задние дельты",     pl: "Barki (tył)" },
  biceps:      { en: "Biceps",       ru: "Бицепс",            pl: "Biceps" },
  triceps:     { en: "Triceps",      ru: "Трицепс",           pl: "Triceps" },
  forearms:    { en: "Forearms",     ru: "Предплечья",        pl: "Przedramiona" },
  abs:         { en: "Abs",          ru: "Пресс",             pl: "Brzuch" },
  obliques:    { en: "Obliques",     ru: "Косые пресса",      pl: "Skośne brzucha" },
  quads:       { en: "Quads",        ru: "Квадрицепс",        pl: "Czworogłowe" },
  hamstrings:  { en: "Hamstrings",   ru: "Бицепс бедра",      pl: "Dwugłowe uda" },
  glutes:      { en: "Glutes",       ru: "Ягодицы",           pl: "Pośladki" },
  adductors:   { en: "Adductors",    ru: "Приводящие",        pl: "Przywodziciele" },
  abductors:   { en: "Abductors",    ru: "Отводящие",         pl: "Odwodziciele" },
  calves:      { en: "Calves",       ru: "Икры",              pl: "Łydki" }
};

export const PILOT_MUSCLE_MAP = {
  seated_row: {
    primary: ["lats", "traps_mid"],
    secondary: ["biceps", "delts_rear", "forearms", "lower_back"]
  },
  bench_press: {
    primary: ["chest"],
    secondary: ["delts_front", "triceps"]
  },
  barbell_squat: {
    primary: ["quads", "glutes"],
    secondary: ["hamstrings", "lower_back", "abs", "adductors"]
  }
};

// Base silhouette paths drawn in local coordinates where x=0 is the body centerline,
// y=0..300 spans head-to-toe. Each left-side shape is mirrored across x=0 for exact symmetry.

const FRONT_SILHOUETTE = `
  M 0,14
  C 10,14 14,22 14,32 C 14,41 9.5,47 7,49
  L 8,56 C 14,58 22,60 28,63
  C 35,66 39,72 41,82 L 45,112 L 50,146 L 54,162
  C 55,168 51,173 47,172 C 44,171 42,166 41,160
  L 35,134 L 30,104 L 26,95
  C 25,112 22,128 21,142 C 22,152 24,160 25,172
  C 26,192 24,212 20,228 C 22,244 21,264 17,280
  L 19,292 C 20,296 16,299 11,299 C 7,299 5,295 6,290
  L 8,278 C 6,260 5,244 6,228 C 4,210 2,190 2,174
  L 0,170
  L -2,174 C -2,190 -4,210 -6,228 C -5,244 -6,260 -8,278
  L -6,290 C -5,295 -7,299 -11,299 C -16,299 -20,296 -19,292
  L -17,280 C -21,264 -22,244 -20,228 C -24,212 -26,192 -25,172
  C -24,160 -22,152 -21,142 C -22,128 -25,112 -26,95
  L -30,104 L -35,134 L -41,160
  C -42,166 -44,171 -47,172 C -51,173 -55,168 -54,162
  L -50,146 L -45,112 L -41,82
  C -39,72 -35,66 -28,63 C -22,60 -14,58 -8,56
  L -7,49 C -9.5,47 -14,41 -14,32 C -14,22 -10,14 0,14 Z
`;

const BACK_SILHOUETTE = FRONT_SILHOUETTE;

// One-sided (right half, x >= 0) anatomical muscle shapes.
// Rendered both as-is and with scale(-1, 1) around x=0 for perfect symmetry!
const FRONT_MUSCLES_HALF = {
  traps_upper: [
    "M 6,52 C 11,55 18,59 24,62 C 19,65 13,65 7,62 Z"
  ],
  chest: [
    "M 1.5,67 C 9,66 19,67 24,71 C 25,79 23,88 18,93 C 12,95 5,94 1.5,90 Z"
  ],
  delts_front: [
    "M 24,65 C 30,66 34,71 35,79 C 33,85 28,87 25,84 C 24,77 24,70 24,65 Z"
  ],
  delts_side: [
    "M 31,66 C 37,69 40,76 40,86 C 37,89 34,87 34,81 C 34,74 33,69 31,66 Z"
  ],
  biceps: [
    "M 28,88 C 33,87 37,91 38,101 C 38,110 35,118 32,120 C 29,117 28,108 28,98 Z"
  ],
  forearms: [
    "M 34,121 C 39,120 43,127 45,140 C 46,149 45,155 42,156 C 39,154 37,145 35,134 Z"
  ],
  abs: [
    // 4 sculpted rectus abdominis segments on the right half
    "M 1.5,96 L 10.5,97 C 11,102 10.5,107 9.5,109 L 1.5,109 Z",
    "M 1.5,111.5 L 10,111.5 C 10.5,117 10,122 9,124.5 L 1.5,124.5 Z",
    "M 1.5,127 L 9.2,127 C 9.5,133 9,138 8,140.5 L 1.5,140.5 Z",
    "M 1.5,143 L 8,143 C 7.5,151 5.5,158 1.5,161 Z"
  ],
  obliques: [
    "M 12,97 C 17,96 22,95 23,103 C 22,115 20,129 20,141 C 18,148 14,151 11,147 C 11,134 12,115 12,97 Z"
  ],
  abductors: [
    "M 21,152 C 24,158 25,169 24,180 C 21,179 19,172 19,163 Z"
  ],
  adductors: [
    "M 3,174 C 6,174 10,179 10,192 C 9,205 7,214 5,216 C 3.5,204 3,188 3,174 Z"
  ],
  quads: [
    // Vastus lateralis + rectus femoris + vastus medialis teardrop
    "M 11,168 C 17,169 23,176 23,194 C 22,208 19,218 16,221 C 13,217 11,203 11,185 Z",
    "M 8,175 C 12,175 15,186 15,204 C 14,216 11,222 8,220 C 7,210 7,192 8,175 Z"
  ],
  calves: [
    "M 16,236 C 20,242 20,256 17,269 C 15,264 15,250 16,236 Z",
    "M 8,238 C 11,241 11,254 9,264 C 7,258 7,246 8,238 Z"
  ]
};

const BACK_MUSCLES_HALF = {
  traps_upper: [
    "M 1,49 C 8,51 17,57 25,62 C 21,67 13,70 1,68 Z"
  ],
  traps_mid: [
    "M 1.5,70 C 10,70 18,72 20,78 C 18,88 12,98 1.5,104 Z"
  ],
  delts_rear: [
    "M 23,66 C 30,66 36,71 37,81 C 34,86 28,87 24,82 C 23,76 23,70 23,66 Z"
  ],
  delts_side: [
    "M 33,68 C 38,71 41,78 40,86 C 37,87 35,84 35,78 Z"
  ],
  lats: [
    "M 19,82 C 24,84 26,92 25,104 C 23,116 20,127 16,133 C 11,126 10,115 11,105 C 14,98 17,90 19,82 Z"
  ],
  lower_back: [
    "M 1.5,108 C 7,108 11,115 12,128 C 12,139 9,147 1.5,148 Z"
  ],
  triceps: [
    "M 28,87 C 34,86 39,92 40,104 C 40,113 37,120 33,121 C 30,115 28,104 28,87 Z"
  ],
  forearms: [
    "M 35,122 C 40,121 44,129 46,142 C 47,151 45,156 42,157 C 39,153 37,143 35,132 Z"
  ],
  glutes: [
    "M 1.5,150 C 11,149 20,154 22,164 C 23,174 19,183 11,184 C 5,184 1.5,179 1.5,171 Z"
  ],
  abductors: [
    "M 19,153 C 23,157 25,166 24,175 C 21,173 20,164 19,153 Z"
  ],
  hamstrings: [
    "M 5,186 C 12,186 20,185 21,196 C 20,211 17,223 13,227 C 8,225 5,213 5,198 Z"
  ],
  calves: [
    "M 8,234 C 14,233 20,240 19,254 C 18,263 14,268 11,267 C 8,262 7,248 8,234 Z"
  ]
};

function renderHalfGroup(musclesObj, primarySet, secondarySet, mirror = false) {
  const parts = [];
  for (const [id, paths] of Object.entries(musclesObj)) {
    const role = primarySet.has(id)
      ? "primary"
      : secondarySet.has(id)
        ? "secondary"
        : "base";
    const fill =
      role === "primary"
        ? "url(#musclePrimaryGrad)"
        : role === "secondary"
          ? "url(#muscleSecondaryGrad)"
          : "#232B38";
    const stroke =
      role === "primary"
        ? "#FF6B78"
        : role === "secondary"
          ? "#FFC247"
          : "#303B4D";
    const strokeW = role === "base" ? "0.7" : "0.9";
    const filter = role === "primary" ? ' filter="url(#primaryGlow)"' : "";
    for (const d of paths) {
      parts.push(
        `<path data-muscle="${id}" data-role="${role}" d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${strokeW}" stroke-linejoin="round"${filter}/>`
      );
    }
  }
  const transform = mirror ? ' transform="scale(-1, 1)"' : "";
  return `<g${transform}>${parts.join("")}</g>`;
}

/**
 * Generates a crisp commercial-grade SVG muscle diagram (Front + Back view).
 * @param {object} opts
 * @param {string[]} opts.primary - Primary muscle IDs
 * @param {string[]} opts.secondary - Secondary/synergist muscle IDs
 * @param {string} [opts.lang="en"] - "en" | "ru" | "pl"
 * @param {boolean} [opts.showLabels=true] - Show FRONT / BACK captions
 */
export function renderMuscleMapSvg({ primary = [], secondary = [], lang = "en", showLabels = true } = {}) {
  const primarySet = new Set(primary);
  const secondarySet = new Set(secondary);
  const frontLbl = lang === "ru" ? "СПЕРЕДИ" : lang === "pl" ? "PRZÓD" : "FRONT";
  const backLbl  = lang === "ru" ? "СЗАДИ"   : lang === "pl" ? "TYŁ"   : "BACK";

  return `
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 320 330" class="muscle-map-svg" role="img" aria-label="Target Muscles">
  <defs>
    <linearGradient id="bodyBaseGrad" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#283242"/>
      <stop offset="100%" stop-color="#1B222E"/>
    </linearGradient>
    <linearGradient id="musclePrimaryGrad" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FF5C6C"/>
      <stop offset="100%" stop-color="#E6293E"/>
    </linearGradient>
    <linearGradient id="muscleSecondaryGrad" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FFC043"/>
      <stop offset="100%" stop-color="#E68A00"/>
    </linearGradient>
    <filter id="primaryGlow" x="-30%" y="-30%" width="160%" height="160%">
      <feGaussianBlur stdDeviation="2.2" result="blur"/>
      <feMerge>
        <feMergeNode in="blur"/>
        <feMergeNode in="SourceGraphic"/>
      </feMerge>
    </filter>
  </defs>

  <!-- Subtle divider line -->
  <line x1="160" y1="22" x2="160" y2="306" stroke="#222A38" stroke-width="1" stroke-dasharray="3 4"/>

  <!-- FRONT FIGURE -->
  <g transform="translate(82, 4)">
    <path d="${FRONT_SILHOUETTE}" fill="url(#bodyBaseGrad)" stroke="#3C4A60" stroke-width="1.35" stroke-linejoin="round"/>
    <!-- Collarbone & sternum subtle anatomical hints -->
    <path d="M -21,62 Q -10,66 0,65 Q 10,66 21,62" fill="none" stroke="#364357" stroke-width="0.8"/>
    <line x1="0" y1="66" x2="0" y2="160" stroke="#181E28" stroke-width="0.9" opacity="0.65"/>
    <!-- Kneecaps -->
    <ellipse cx="-12.5" cy="226" rx="4.5" ry="5" fill="#1E2532" stroke="#323E52" stroke-width="0.7"/>
    <ellipse cx="12.5" cy="226" rx="4.5" ry="5" fill="#1E2532" stroke="#323E52" stroke-width="0.7"/>
    ${renderHalfGroup(FRONT_MUSCLES_HALF, primarySet, secondarySet, false)}
    ${renderHalfGroup(FRONT_MUSCLES_HALF, primarySet, secondarySet, true)}
    ${showLabels ? `<text x="0" y="319" text-anchor="middle" fill="#6E7E94" font-size="10" font-weight="700" letter-spacing="1.6" font-family="-apple-system,BlinkMacSystemFont,sans-serif">${frontLbl}</text>` : ""}
  </g>

  <!-- BACK FIGURE -->
  <g transform="translate(238, 4)">
    <path d="${BACK_SILHOUETTE}" fill="url(#bodyBaseGrad)" stroke="#3C4A60" stroke-width="1.35" stroke-linejoin="round"/>
    <!-- Spine subtle crease -->
    <line x1="0" y1="54" x2="0" y2="162" stroke="#181E28" stroke-width="1" opacity="0.75"/>
    ${renderHalfGroup(BACK_MUSCLES_HALF, primarySet, secondarySet, false)}
    ${renderHalfGroup(BACK_MUSCLES_HALF, primarySet, secondarySet, true)}
    ${showLabels ? `<text x="0" y="319" text-anchor="middle" fill="#6E7E94" font-size="10" font-weight="700" letter-spacing="1.6" font-family="-apple-system,BlinkMacSystemFont,sans-serif">${backLbl}</text>` : ""}
  </g>
</svg>`.trim();
}

export function renderMuscleLegendHtml({ primary = [], secondary = [], lang = "en" } = {}) {
  const label = (id) => (MUSCLE_LABELS[id]?.[lang] || MUSCLE_LABELS[id]?.en || id);
  const primChips = primary.map((id) => `<span class="m-chip primary">${label(id)}</span>`).join("");
  const secChips  = secondary.map((id) => `<span class="m-chip secondary">${label(id)}</span>`).join("");
  return `<div class="muscle-chips">${primChips}${secChips}</div>`;
}
