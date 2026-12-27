// Shared browser & Node.js workout importer: Text (EN/RU/PL), binary Garmin .FIT (Msg 26 & 27), JSON v2/v1.

export const KG_TO_LB = 2.20462;

export const WEB_CATALOG = [
  // CHEST (15)
  { id: "bench_press", name: "Barbell Bench Press", nameRu: "Жим штанги лёжа", namePl: "Wyciskanie sztangi leżąc", group: "Chest", weight: 60 },
  { id: "incline_bench", name: "Incline Barbell Press", nameRu: "Жим штанги накл.", namePl: "Wyciskanie sztangi skos", group: "Chest", weight: 50 },
  { id: "decline_bench", name: "Decline Bench Press", nameRu: "Жим вниз головой", namePl: "Wyciskanie głową w dół", group: "Chest", weight: 55 },
  { id: "db_bench_press", name: "Dumbbell Bench Press", nameRu: "Жим гантелей лёжа", namePl: "Wyciskanie hantli leżąc", group: "Chest", weight: 22 },
  { id: "incline_db_press", name: "Incline DB Press", nameRu: "Жим гант. накл.", namePl: "Wyciskanie hantli skos", group: "Chest", weight: 20 },
  { id: "chest_press", name: "Chest Press Mach.", nameRu: "Жим в тренажёре", namePl: "Wyciskanie na maszynie", group: "Chest", weight: 45 },
  { id: "incline_chest_mach", name: "Incline Chest Mach.", nameRu: "Накл. жим тренажёр", namePl: "Maszyna skos góra", group: "Chest", weight: 40 },
  { id: "pec_deck", name: "Pec Deck Fly", nameRu: "Бабочка (грудь)", namePl: "Rozpiętki na maszynie", group: "Chest", weight: 35 },
  { id: "cable_crossover", name: "Cable Crossover", nameRu: "Сведения в кроссовере", namePl: "Rozpiętki w bramie", group: "Chest", weight: 15 },
  { id: "low_cable_fly", name: "Low-to-High Cable Fly", nameRu: "Сведения снизу вверх", namePl: "Rozpiętki z dołu", group: "Chest", weight: 10 },
  { id: "db_fly", name: "Dumbbell Fly", nameRu: "Разводка гантелей", namePl: "Rozpiętki z hantlami", group: "Chest", weight: 12 },
  { id: "pushups", name: "Push-Ups", nameRu: "Отжимания", namePl: "Pompki", group: "Chest", weight: 0, bw: true },
  { id: "chest_dips", name: "Chest Dips", nameRu: "Брусья (грудь)", namePl: "Pompki na poręczach", group: "Chest", weight: 0, bw: true },
  { id: "smith_bench", name: "Smith Bench Press", nameRu: "Жим в Смите", namePl: "Wyciskanie na Smithie", group: "Chest", weight: 50 },
  { id: "db_pullover", name: "Dumbbell Pullover", nameRu: "Пуловер с гантелью", namePl: "Przenoszenie hantla", group: "Chest", weight: 18 },

  // BACK (17)
  { id: "lat_pulldown", name: "Lat Pulldown", nameRu: "Тяга верх. блока", namePl: "Ściąganie drążka", group: "Back", weight: 50 },
  { id: "close_grip_pulldown", name: "Close-Grip Pulldown", nameRu: "Тяга блока узко", namePl: "Ściąganie wąsko", group: "Back", weight: 45 },
  { id: "seated_row", name: "Seated Cable Row", nameRu: "Тяга нижн. блока", namePl: "Wiosłowanie wyciągiem", group: "Back", weight: 45 },
  { id: "db_one_arm_row", name: "1-Arm DB Row", nameRu: "Тяга гант. 1 р.", namePl: "Wiosłowanie 1 ręką", group: "Back", weight: 20, uni: true },
  { id: "incline_db_row", name: "Chest-Supported DB Row", nameRu: "Тяга гант. накл.", namePl: "Wiosłowanie na ławce", group: "Back", weight: 18 },
  { id: "barbell_row", name: "Barbell Row", nameRu: "Тяга штанги в накл.", namePl: "Wiosłowanie sztangą", group: "Back", weight: 50 },
  { id: "t_bar_row", name: "T-Bar Row", nameRu: "Тяга Т-грифа", namePl: "Wiosłowanie półsztangą", group: "Back", weight: 40 },
  { id: "machine_row", name: "Hammer Row Mach.", nameRu: "Тяга в Хаммере", namePl: "Wiosłowanie maszyną", group: "Back", weight: 45 },
  { id: "pullups", name: "Pull-Ups", nameRu: "Подтягивания", namePl: "Podciąganie nachwytem", group: "Back", weight: 0, bw: true },
  { id: "chinups", name: "Chin-Ups", nameRu: "Подтягивания обрат.", namePl: "Podciąganie podchwytem", group: "Back", weight: 0, bw: true },
  { id: "assisted_pullup", name: "Assisted Pull-Up", nameRu: "Гравитрон (спина)", namePl: "Podciąganie z asystą", group: "Back", weight: 25 },
  { id: "straight_arm_pulldown", name: "Straight-Arm Pulldown", nameRu: "Пуловер в блоке", namePl: "Ściąganie prostymi rękoma", group: "Back", weight: 25 },
  { id: "face_pull", name: "Face Pull", nameRu: "Тяга к лицу", namePl: "Face Pull", group: "Back", weight: 20 },
  { id: "deadlift", name: "Conventional Deadlift", nameRu: "Становая тяга", namePl: "Martwy ciąg", group: "Back", weight: 80 },
  { id: "rack_pull", name: "Rack Pull", nameRu: "Тяга с плинтов", namePl: "Rack Pull", group: "Back", weight: 90 },
  { id: "shrugs_db", name: "Dumbbell Shrugs", nameRu: "Шраги с гантелями", namePl: "Szrugsy z hantlami", group: "Back", weight: 24 },
  { id: "dead_hang", name: "Dead Hang", nameRu: "Вис на турнике", namePl: "Zwis na drążku", group: "Back", weight: 0, bw: true, timed: true, targetSec: 45 },

  // SHOULDERS (14)
  { id: "ohp_barbell", name: "Overhead Barbell Press", nameRu: "Армейский жим", namePl: "Wyciskanie żołnierskie", group: "Shoulders", weight: 40 },
  { id: "ohp_db", name: "DB Shoulder Press", nameRu: "Жим гант. сидя", namePl: "Wyciskanie hantli siedząc", group: "Shoulders", weight: 16 },
  { id: "shoulder_press_mach", name: "Shoulder Press Mach.", nameRu: "Жим на плечи трен.", namePl: "Wyciskanie na barki", group: "Shoulders", weight: 35 },
  { id: "arnold_press", name: "Arnold Press", nameRu: "Жим Арнольда", namePl: "Wyciskanie Arnolda", group: "Shoulders", weight: 14 },
  { id: "lateral_raise", name: "DB Lateral Raise", nameRu: "Махи в стороны", namePl: "Wznosy bokiem", group: "Shoulders", weight: 8 },
  { id: "cable_lateral_raise", name: "Cable Lateral Raise", nameRu: "Махи в блоке 1 р.", namePl: "Wznosy wyciągiem", group: "Shoulders", weight: 7.5, uni: true },
  { id: "machine_lateral_raise", name: "Lateral Raise Mach.", nameRu: "Махи в тренажёре", namePl: "Wznosy na maszynie", group: "Shoulders", weight: 25 },
  { id: "front_raise", name: "Front Raise", nameRu: "Подъём перед собой", namePl: "Wznosy przodem", group: "Shoulders", weight: 8 },
  { id: "rear_delt_fly", name: "Rear Delt Machine", nameRu: "Обратная бабочка", namePl: "Odwrotny butterfly", group: "Shoulders", weight: 25 },
  { id: "bent_over_rear_delt", name: "Bent-Over Rear Delt", nameRu: "Махи в наклоне", namePl: "Wznosy w opadzie", group: "Shoulders", weight: 8 },
  { id: "upright_row", name: "Upright Row", nameRu: "Тяга к подбородку", namePl: "Podciąganie sztangi", group: "Shoulders", weight: 30 },
  { id: "landmine_press", name: "Landmine Press", nameRu: "Жим Лэндмайн 1 р.", namePl: "Wyciskanie Landmine", group: "Shoulders", weight: 20, uni: true },
  { id: "lu_raise", name: "Lu Raise", nameRu: "Махи Лю", namePl: "Wznosy Lu", group: "Shoulders", weight: 6 },
  { id: "barbell_shrug", name: "Barbell Shrugs", nameRu: "Шраги со штангой", namePl: "Szrugsy ze sztangą", group: "Shoulders", weight: 60 },

  // ARMS (17)
  { id: "barbell_curl", name: "Barbell Curl", nameRu: "Штанга на бицепс", namePl: "Uginanie ze sztangą", group: "Arms", weight: 25 },
  { id: "ez_bar_curl", name: "EZ-Bar Curl", nameRu: "EZ-гриф на бицепс", namePl: "Uginanie łamaną", group: "Arms", weight: 25 },
  { id: "db_curl", name: "Dumbbell Curl", nameRu: "Гантели на бицепс", namePl: "Uginanie z hantlami", group: "Arms", weight: 12 },
  { id: "incline_db_curl", name: "Incline DB Curl", nameRu: "Бицепс на накл. скамье", namePl: "Uginanie na skosie", group: "Arms", weight: 10 },
  { id: "hammer_curl", name: "Hammer Curl", nameRu: "Молотки", namePl: "Uginanie młotkowe", group: "Arms", weight: 12 },
  { id: "preacher_curl", name: "Preacher Curl", nameRu: "Скамья Скотта", namePl: "Modlitewnik", group: "Arms", weight: 25 },
  { id: "cable_curl", name: "Cable Biceps Curl", nameRu: "Бицепс в блоке", namePl: "Uginanie na wyciągu", group: "Arms", weight: 20 },
  { id: "concentration_curl", name: "Concentration Curl", nameRu: "Концентрир. бицепс", namePl: "Uginanie w podporze", group: "Arms", weight: 10, uni: true },
  { id: "triceps_pushdown", name: "Triceps Pushdown", nameRu: "Трицепс в блоке", namePl: "Prostowanie na wyciągu", group: "Arms", weight: 25 },
  { id: "rope_pushdown", name: "Rope Triceps Pushdown", nameRu: "Трицепс с канатом", namePl: "Prostowanie ze sznurem", group: "Arms", weight: 20 },
  { id: "overhead_triceps", name: "OH Rope Extension", nameRu: "Трицепс из-за головы", namePl: "Wyprost zza głowy", group: "Arms", weight: 20 },
  { id: "skullcrusher", name: "Skullcrusher", nameRu: "Французский жим", namePl: "Wyciskanie francuskie", group: "Arms", weight: 25 },
  { id: "close_grip_bench", name: "Close-Grip Bench", nameRu: "Жим узким хватом", namePl: "Wyciskanie wąsko", group: "Arms", weight: 50 },
  { id: "dips", name: "Triceps Dips", nameRu: "Брусья (трицепс)", namePl: "Dipy na triceps", group: "Arms", weight: 0, bw: true },
  { id: "dip_machine", name: "Seated Dip Machine", nameRu: "Тренажёр брусья", namePl: "Maszyna na triceps", group: "Arms", weight: 45 },
  { id: "db_kickback", name: "Triceps Kickback", nameRu: "Разгиб. в наклоне", namePl: "Wyrzut hantla w tył", group: "Arms", weight: 8, uni: true },
  { id: "wrist_curl", name: "Forearm Wrist Curl", nameRu: "Сгибание запястий", namePl: "Uginanie nadgarstków", group: "Arms", weight: 15 },

  // LEGS (18)
  { id: "barbell_squat", name: "Barbell Back Squat", nameRu: "Приседания со штангой", namePl: "Przysiad ze sztangą", group: "Legs", weight: 70 },
  { id: "front_squat", name: "Front Squat", nameRu: "Фронтальный присед", namePl: "Przysiad przedni", group: "Legs", weight: 50 },
  { id: "goblet_squat", name: "Goblet Squat", nameRu: "Гоблет присед", namePl: "Przysiad Goblet", group: "Legs", weight: 20 },
  { id: "hack_squat", name: "Hack Squat", nameRu: "Гакк-присед", namePl: "Hack przysiad", group: "Legs", weight: 60 },
  { id: "leg_press", name: "Leg Press", nameRu: "Жим ногами", namePl: "Suwnica (wypychanie)", group: "Legs", weight: 100 },
  { id: "rdl", name: "Romanian Deadlift", nameRu: "Румынская тяга", namePl: "Rumuński martwy ciąg", group: "Legs", weight: 60 },
  { id: "db_rdl", name: "Dumbbell RDL", nameRu: "Румынская с гант.", namePl: "RDL z hantlami", group: "Legs", weight: 20 },
  { id: "leg_extension", name: "Leg Extension", nameRu: "Разгибание ног", namePl: "Wyprost nóg maszyną", group: "Legs", weight: 40 },
  { id: "leg_curl", name: "Seated Leg Curl", nameRu: "Сгибание ног сидя", namePl: "Uginanie nóg siedząc", group: "Legs", weight: 35 },
  { id: "lying_leg_curl", name: "Lying Leg Curl", nameRu: "Сгибание ног лёжа", namePl: "Uginanie nóg leżąc", group: "Legs", weight: 30 },
  { id: "bulgarian_squat", name: "Bulgarian Split Squat", nameRu: "Болгарские выпады", namePl: "Przysiad bułgarski", group: "Legs", weight: 14, uni: true },
  { id: "walking_lunge", name: "Walking Lunges", nameRu: "Выпады в ходьбе", namePl: "Wykroki chodzone", group: "Legs", weight: 14 },
  { id: "hip_thrust", name: "Barbell Hip Thrust", nameRu: "Ягодичный мост", namePl: "Hip Thrust sztangą", group: "Legs", weight: 70 },
  { id: "hip_abduction", name: "Hip Abduction Mach.", nameRu: "Разведение ног", namePl: "Odwodzenie nóg", group: "Legs", weight: 40 },
  { id: "hip_adduction", name: "Hip Adduction Mach.", nameRu: "Сведение ног", namePl: "Przywodzenie nóg", group: "Legs", weight: 40 },
  { id: "calf_raise", name: "Standing Calf Raise", nameRu: "Икры стоя", namePl: "Wspięcia na palce", group: "Legs", weight: 40 },
  { id: "seated_calf_raise", name: "Seated Calf Raise", nameRu: "Икры сидя", namePl: "Wspięcia siedząc", group: "Legs", weight: 30 },
  { id: "wall_sit", name: "Wall Sit", nameRu: "Стульчик у стены", namePl: "Krzesełko przy ścianie", group: "Legs", weight: 0, bw: true, timed: true, targetSec: 60 },

  // CORE (12)
  { id: "plank", name: "Plank Hold", nameRu: "Планка", namePl: "Deska (Plank)", group: "Core", weight: 0, bw: true, timed: true, targetSec: 60 },
  { id: "side_plank", name: "Side Plank", nameRu: "Боковая планка", namePl: "Deska boczna", group: "Core", weight: 0, uni: true, bw: true, timed: true, targetSec: 45 },
  { id: "ab_crunch", name: "Ab Crunch Machine", nameRu: "Пресс тренажёр", namePl: "Maszyna na brzuch", group: "Core", weight: 35 },
  { id: "cable_crunch", name: "Cable Rope Crunch", nameRu: "Скручивания в блоке", namePl: "Allahy na wyciągu", group: "Core", weight: 30 },
  { id: "hanging_leg_raise", name: "Hanging Leg Raise", nameRu: "Подъём ног в висе", namePl: "Unoszenie nóg w zwisie", group: "Core", weight: 0, bw: true },
  { id: "captains_chair", name: "Captain's Chair Knee", nameRu: "Подъём коленей", namePl: "Unoszenie kolan", group: "Core", weight: 0, bw: true },
  { id: "ab_wheel", name: "Ab Wheel Rollout", nameRu: "Ролик для пресса", namePl: "Kółko na brzuch", group: "Core", weight: 0, bw: true },
  { id: "russian_twist", name: "Russian Twist", nameRu: "Русские скручивания", namePl: "Russian Twist", group: "Core", weight: 8 },
  { id: "pallof_press", name: "Pallof Press", nameRu: "Жим Паллофа", namePl: "Pallof Press", group: "Core", weight: 15, uni: true },
  { id: "back_extension", name: "Back Extension", nameRu: "Гиперэкстензия", namePl: "Wyprost tułowia", group: "Core", weight: 10 },
  { id: "hollow_hold", name: "Hollow Body Hold", nameRu: "Лодочка (статика)", namePl: "Hollow Body", group: "Core", weight: 0, bw: true, timed: true, targetSec: 45 },
  { id: "dead_bug", name: "Dead Bug", nameRu: "Мёртвый жук", namePl: "Martwy robak", group: "Core", weight: 0, bw: true },

  // FULL BODY (9)
  { id: "burpee", name: "Burpees", nameRu: "Бёрпи", namePl: "Burpees", group: "Full Body", weight: 0, bw: true },
  { id: "kb_swing", name: "Kettlebell Swing", nameRu: "Махи гирей", namePl: "Swing kettlebell", group: "Full Body", weight: 16 },
  { id: "db_thruster", name: "Dumbbell Thrusters", nameRu: "Трастеры с гант.", namePl: "Thrusters z hantlami", group: "Full Body", weight: 16 },
  { id: "medball_slam", name: "Med Ball Slam", nameRu: "Броски медбола", namePl: "Rzuty piłką lekarską", group: "Full Body", weight: 10 },
  { id: "farmers_walk", name: "Farmer's Walk", nameRu: "Прогулка фермера", namePl: "Spacer farmera", group: "Full Body", weight: 24, timed: true, targetSec: 45 },
  { id: "battle_ropes", name: "Battle Ropes", nameRu: "Канаты", namePl: "Liny treningowe", group: "Full Body", weight: 0, bw: true, timed: true, targetSec: 30 },
  { id: "sled_push", name: "Sled Push", nameRu: "Толкание саней", namePl: "Pchanie sanek", group: "Full Body", weight: 60, timed: true, targetSec: 30 },
  { id: "box_jump", name: "Box Jumps", nameRu: "Запрыгивания на тумбу", namePl: "Skoki na skrzynię", group: "Full Body", weight: 0, bw: true },
  { id: "clean_and_press", name: "Clean & Press", nameRu: "Взятие и жим", namePl: "Zarzut i wyciskanie", group: "Full Body", weight: 40 }
];

function slugify(str) {
  const s = str.toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "");
  return (s || "custom_ex").slice(0, 24);
}

function matchCatalog(name) {
  const q = name.toLowerCase();
  return WEB_CATALOG.find(
    (c) =>
      c.name.toLowerCase().includes(q) ||
      q.includes(c.name.toLowerCase()) ||
      (c.nameRu && c.nameRu.toLowerCase().includes(q)) ||
      (c.namePl && c.namePl.toLowerCase().includes(q))
  );
}

export function parseTextWorkout(rawText, defaultTitle = "Imported Workout", defaultRestSec = 90) {
  const lines = String(rawText || "")
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter(Boolean);
  if (lines.length === 0) throw new Error("Input is empty");

  let title = defaultTitle;
  let warmupSec = 0;
  let cooldownSec = 0;
  const exercises = [];

  lines.forEach((line, idx) => {
    const lower = line.toLowerCase();
    if (
      idx === 0 &&
      !/[xх×]/i.test(line) &&
      line.length <= 40 &&
      !/(warmup|warm-up|размин|rozgrz)/i.test(lower)
    ) {
      title = line.replace(/^[#:*\-\s]+|[#:*\-\s]+$/g, "");
      return;
    }

    if (/(warmup|warm-up|размин|rozgrz)/i.test(lower)) {
      const m = lower.match(/(\d+)\s*(m|min|мин)/);
      if (m) {
        warmupSec = Number(m[1]) * 60;
        return;
      }
    }
    if (/(cooldown|cool-down|замин|schłod)/i.test(lower)) {
      const m = lower.match(/(\d+)\s*(m|min|мин)/);
      if (m) {
        cooldownSec = Number(m[1]) * 60;
        return;
      }
    }

    let work = line.replace(/^[•\-*\s]+/, "");
    let ss = "";
    const ssPrefix = work.match(/^([A-Za-z])\d+[.):]\s*/);
    const ssTag = work.match(/\bSS\s*([A-Za-z])\b/i);
    if (ssPrefix) {
      ss = ssPrefix[1].toUpperCase();
      work = work.slice(ssPrefix[0].length);
    } else if (ssTag) {
      ss = ssTag[1].toUpperCase();
      work = work.replace(ssTag[0], "").trim();
    } else {
      work = work.replace(/^\d+[.)]\s*/, "");
    }

    const sr = work.match(/(\d{1,2})\s*[xх×]\s*(\d{1,3})\s*(s|sec|сек)?/i);
    if (!sr) return;

    const sets = Number(sr[1]) || 3;
    const countVal = Number(sr[2]) || 10;
    const timed = Boolean(sr[3]);

    const namePart = work.slice(0, sr.index).replace(/[\s:\-–—|,(]+$/, "").trim() || "Exercise";
    let bw = /(bw|bodyweight|собств|własny)/i.test(lower);
    let weight = 0;

    if (!bw) {
      const kgM = lower.match(/(\d+(?:[.,]\d+)?)\s*(kg|кг)/);
      const lbM = lower.match(/(\d+(?:[.,]\d+)?)\s*(lb|lbs)/);
      if (kgM) {
        weight = Number(kgM[1].replace(",", ".")) || 0;
      } else if (lbM) {
        weight = Math.round(((Number(lbM[1].replace(",", ".")) || 0) / KG_TO_LB) * 10) / 10;
      }
    }

    let restSec = defaultRestSec;
    const restM = lower.match(/(?:rest|отд(?:ых)?|przerwa)\s*[:=]?\s*(\d+)\s*(?:s|sec|сек|с)?/);
    if (restM) {
      const r = Number(restM[1]);
      restSec = r <= 10 ? r * 60 : r;
    }

    const uni = /(1-arm|1 arm|2 arms|одной рук|1 р\.|1 ręk)/i.test(lower);
    const cat = matchCatalog(namePart);
    if (weight === 0 && !bw && cat) {
      bw = Boolean(cat.bw);
      weight = cat.weight || 0;
    }

    exercises.push({
      id: cat?.id || slugify(namePart),
      name: namePart.slice(0, 26),
      group: cat?.group || "Gym",
      sets,
      warmupSets: 0,
      reps: timed ? 1 : countVal,
      weight: bw ? 0 : weight,
      restSec,
      uni: uni || Boolean(cat?.uni),
      bw,
      timed: timed || Boolean(cat?.timed),
      targetSec: timed ? countVal : cat?.targetSec || 0,
      ss
    });
  });

  if (exercises.length === 0) throw new Error("No exercises detected");
  return {
    id: `w_${Date.now().toString(36)}`,
    title: title || defaultTitle,
    warmupSec,
    cooldownSec,
    transitionRestSec: 90,
    exercises
  };
}

/**
 * Pure JS binary Garmin .FIT Workout parser (Global Messages 26 & 27).
 */
export function parseFitWorkoutBytes(uint8Array) {
  const bytes = uint8Array instanceof Uint8Array ? uint8Array : new Uint8Array(uint8Array);
  if (bytes.length < 14) throw new Error("Invalid FIT file");
  const headerSize = bytes[0];
  if (headerSize < 12 || bytes.length <= headerSize) throw new Error("Invalid FIT header");
  if (bytes[8] !== 0x2e || bytes[9] !== 0x46 || bytes[10] !== 0x49 || bytes[11] !== 0x54) {
    throw new Error("Missing .FIT signature");
  }

  const dataSize = bytes[4] | (bytes[5] << 8) | (bytes[6] << 16) | (bytes[7] << 24);
  const dataEnd = Math.min(bytes.length, headerSize + dataSize);
  const decoder = new TextDecoder("utf-8");

  const decodeStr = (slice) => {
    const z = slice.indexOf(0);
    const view = z >= 0 ? slice.subarray(0, z) : slice;
    return view.length ? decoder.decode(view).trim() : "";
  };
  const decodeU32 = (slice, be) =>
    be
      ? (((slice[0] << 24) >>> 0) + (slice[1] << 16) + (slice[2] << 8) + slice[3])
      : (((slice[3] << 24) >>> 0) + (slice[2] << 16) + (slice[1] << 8) + slice[0]);

  let pos = headerSize;
  const localDefs = new Map();
  let workoutTitle = "Garmin FIT Workout";
  const steps = [];

  while (pos < dataEnd) {
    const header = bytes[pos++];
    if ((header & 0x80) !== 0) break;
    const isDef = (header & 0x40) !== 0;
    const hasDev = (header & 0x20) !== 0;
    const localType = header & 0x0f;

    if (isDef) {
      if (pos + 5 > dataEnd) break;
      const bigEndian = bytes[pos + 1] === 1;
      const globalNum = bigEndian
        ? (bytes[pos + 2] << 8) | bytes[pos + 3]
        : bytes[pos + 2] | (bytes[pos + 3] << 8);
      const numFields = bytes[pos + 4];
      pos += 5;
      const fields = [];
      for (let i = 0; i < numFields && pos + 3 <= dataEnd; i++) {
        fields.push({ num: bytes[pos], size: bytes[pos + 1], baseType: bytes[pos + 2] });
        pos += 3;
      }
      if (hasDev && pos < dataEnd) {
        const devCount = bytes[pos];
        pos += 1 + devCount * 3;
      }
      localDefs.set(localType, { globalNum, bigEndian, fields });
    } else {
      const def = localDefs.get(localType);
      if (!def) break;
      const step = { name: "", notes: "", durationType: 0, durationValue: 0, intensity: 0, targetType: 0 };
      let wktName = "";

      for (const f of def.fields) {
        if (pos + f.size > dataEnd) {
          pos = dataEnd;
          break;
        }
        const slice = bytes.subarray(pos, pos + f.size);
        pos += f.size;

        if (def.globalNum === 26 && f.num === 8) {
          wktName = decodeStr(slice);
        } else if (def.globalNum === 27) {
          if (f.num === 0) step.name = decodeStr(slice);
          else if (f.num === 1) step.durationType = slice[0] || 0;
          else if (f.num === 2 && slice.length >= 4) step.durationValue = decodeU32(slice, def.bigEndian);
          else if (f.num === 3) step.targetType = slice[0] || 0;
          else if (f.num === 7) step.intensity = slice[0] || 0;
          else if (f.num === 8) step.notes = decodeStr(slice);
        }
      }

      if (def.globalNum === 26 && wktName) workoutTitle = wktName;
      else if (def.globalNum === 27) steps.push(step);
    }
  }

  let warmupSec = 0;
  let cooldownSec = 0;
  const exercises = [];

  for (const s of steps) {
    if (s.intensity === 2 && s.durationType === 0) {
      warmupSec += Math.floor(s.durationValue / 1000);
      continue;
    }
    if (s.intensity === 3 && s.durationType === 0) {
      cooldownSec += Math.floor(s.durationValue / 1000);
      continue;
    }
    if (s.durationType === 6) {
      if (exercises.length > 0) {
        exercises[exercises.length - 1].sets = Math.max(2, Math.min(10, s.targetType > 1 ? s.targetType : 3));
      }
      continue;
    }
    if (s.intensity === 1) {
      if (exercises.length > 0 && s.durationType === 0 && s.durationValue > 0) {
        exercises[exercises.length - 1].restSec = Math.max(15, Math.floor(s.durationValue / 1000));
      }
      continue;
    }

    const rawName = s.name || s.notes || "Strength Exercise";
    const isReps = s.durationType === 29;
    const isTimed = s.durationType === 0 && s.durationValue > 0;
    const cat = matchCatalog(rawName);
    exercises.push({
      id: cat?.id || slugify(rawName),
      name: rawName.slice(0, 26),
      group: cat?.group || "Gym",
      sets: 3,
      warmupSets: 0,
      reps: isTimed ? 1 : isReps ? Math.max(1, s.durationValue) : 12,
      weight: cat?.weight || 0,
      restSec: 90,
      uni: Boolean(cat?.uni),
      bw: Boolean(cat?.bw),
      timed: isTimed,
      targetSec: isTimed ? Math.max(10, Math.floor(s.durationValue / 1000)) : 0,
      ss: ""
    });
  }

  if (exercises.length === 0) throw new Error("No exercises found in FIT file");
  return {
    id: `fit_${Date.now().toString(36)}`,
    title: workoutTitle.slice(0, 26),
    warmupSec,
    cooldownSec,
    transitionRestSec: 90,
    exercises
  };
}
