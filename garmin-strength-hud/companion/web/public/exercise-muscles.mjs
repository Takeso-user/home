// Anatomical primary & secondary muscle mappings for all 102 built-in Strength HUD exercises
// IDs match BuiltInCatalog.swift (iOS), BuiltInCatalog.kt (Android), and importer.mjs (Web) 1-to-1.

export const MUSCLE_LABELS = {
  chest:       { en: "Chest",        ru: "Грудь",             pl: "Klatka",          de: "Brust",           es: "Pecho",            fr: "Pectoraux" },
  lats:        { en: "Lats",         ru: "Широчайшие",        pl: "Najszersze",      de: "Latissimus",      es: "Dorsales",         fr: "Dorsaux" },
  traps_upper: { en: "Upper Traps",  ru: "Верх трапеции",     pl: "Kaptury (góra)",  de: "Oberer Trapez",   es: "Trapecio sup.",    fr: "Trapèzes sup." },
  traps_mid:   { en: "Mid Back",     ru: "Середина спины",    pl: "Środek pleców",   de: "Mittl. Rücken",   es: "Espalda media",    fr: "Milieu du dos" },
  lower_back:  { en: "Lower Back",   ru: "Поясница",          pl: "Prostowniki",     de: "Unterer Rücken",  es: "Lumbar",           fr: "Lombaires" },
  delts_front: { en: "Front Delts",  ru: "Передние дельты",   pl: "Barki (przód)",   de: "Vord. Schulter",  es: "Deltoides ant.",   fr: "Deltoïdes ant." },
  delts_side:  { en: "Side Delts",   ru: "Средние дельты",    pl: "Barki (bok)",     de: "Seitl. Schulter", es: "Deltoides lat.",   fr: "Deltoïdes lat." },
  delts_rear:  { en: "Rear Delts",   ru: "Задние дельты",     pl: "Barki (tył)",     de: "Hint. Schulter",  es: "Deltoides post.",  fr: "Deltoïdes post." },
  biceps:      { en: "Biceps",       ru: "Бицепс",            pl: "Biceps",          de: "Bizeps",          es: "Bíceps",           fr: "Biceps" },
  triceps:     { en: "Triceps",      ru: "Трицепс",           pl: "Triceps",         de: "Trizeps",         es: "Tríceps",          fr: "Triceps" },
  forearms:    { en: "Forearms",     ru: "Предплечья",        pl: "Przedramiona",    de: "Unterarme",       es: "Antebrazos",       fr: "Avant-bras" },
  abs:         { en: "Abs",          ru: "Пресс",             pl: "Brzuch",          de: "Bauch",           es: "Abdominales",      fr: "Abdominaux" },
  obliques:    { en: "Obliques",     ru: "Косые пресса",      pl: "Skośne brzucha",  de: "Schräge Bauchm.", es: "Oblicuos",         fr: "Obliques" },
  quads:       { en: "Quads",        ru: "Квадрицепс",        pl: "Czworogłowe",     de: "Quadrizeps",      es: "Cuádriceps",       fr: "Quadriceps" },
  hamstrings:  { en: "Hamstrings",   ru: "Бицепс бедра",      pl: "Dwugłowe uda",    de: "Beinbeuger",      es: "Isquiotibiales",   fr: "Ischio-jambiers" },
  glutes:      { en: "Glutes",       ru: "Ягодицы",           pl: "Pośladki",        de: "Gesäß",           es: "Glúteos",          fr: "Fessiers" },
  adductors:   { en: "Adductors",    ru: "Приводящие",        pl: "Przywodziciele",  de: "Adduktoren",      es: "Aductores",        fr: "Adducteurs" },
  abductors:   { en: "Abductors",    ru: "Отводящие",         pl: "Odwodziciele",    de: "Abduktoren",      es: "Abductores",       fr: "Abducteurs" },
  calves:      { en: "Calves",       ru: "Икры",              pl: "Łydki",           de: "Waden",           es: "Gemelos",          fr: "Mollets" }
};

export const EXERCISE_MUSCLES = {
  // CHEST (15)
  bench_press:        { primary: ["chest"],               secondary: ["delts_front", "triceps"] },
  incline_bench:      { primary: ["chest", "delts_front"], secondary: ["triceps"] },
  decline_bench:      { primary: ["chest"],               secondary: ["triceps", "delts_front"] },
  db_bench_press:     { primary: ["chest"],               secondary: ["delts_front", "triceps"] },
  incline_db_press:   { primary: ["chest", "delts_front"], secondary: ["triceps"] },
  chest_press:        { primary: ["chest"],               secondary: ["triceps", "delts_front"] },
  incline_chest_mach: { primary: ["chest", "delts_front"], secondary: ["triceps"] },
  pec_deck:           { primary: ["chest"],               secondary: ["delts_front"] },
  cable_crossover:    { primary: ["chest"],               secondary: ["delts_front", "abs"] },
  low_cable_fly:      { primary: ["chest", "delts_front"], secondary: ["biceps"] },
  db_fly:             { primary: ["chest"],               secondary: ["delts_front"] },
  pushups:            { primary: ["chest"],               secondary: ["triceps", "delts_front", "abs"] },
  chest_dips:         { primary: ["chest", "triceps"],    secondary: ["delts_front"] },
  smith_bench:        { primary: ["chest"],               secondary: ["delts_front", "triceps"] },
  db_pullover:        { primary: ["chest", "lats"],       secondary: ["triceps", "abs"] },

  // BACK (17)
  lat_pulldown:          { primary: ["lats"],                secondary: ["biceps", "traps_mid", "forearms"] },
  close_grip_pulldown:   { primary: ["lats"],                secondary: ["biceps", "traps_mid", "forearms"] },
  seated_row:            { primary: ["lats", "traps_mid"],   secondary: ["biceps", "delts_rear", "forearms", "lower_back"] },
  db_one_arm_row:        { primary: ["lats", "traps_mid"],   secondary: ["biceps", "delts_rear", "forearms"] },
  incline_db_row:        { primary: ["traps_mid", "lats"],   secondary: ["delts_rear", "biceps"] },
  barbell_row:           { primary: ["lats", "traps_mid"],   secondary: ["lower_back", "biceps", "delts_rear", "forearms"] },
  t_bar_row:             { primary: ["traps_mid", "lats"],   secondary: ["lower_back", "biceps", "delts_rear"] },
  machine_row:           { primary: ["lats", "traps_mid"],   secondary: ["biceps", "delts_rear"] },
  pullups:               { primary: ["lats"],                secondary: ["biceps", "traps_mid", "forearms", "abs"] },
  chinups:               { primary: ["lats", "biceps"],      secondary: ["traps_mid", "forearms", "abs"] },
  assisted_pullup:       { primary: ["lats"],                secondary: ["biceps", "traps_mid"] },
  straight_arm_pulldown: { primary: ["lats"],                secondary: ["triceps", "abs", "delts_rear"] },
  face_pull:             { primary: ["delts_rear", "traps_mid"], secondary: ["traps_upper", "biceps"] },
  deadlift:              { primary: ["lower_back", "glutes", "hamstrings"], secondary: ["lats", "traps_upper", "quads", "forearms"] },
  rack_pull:             { primary: ["lower_back", "traps_upper"], secondary: ["glutes", "hamstrings", "lats", "forearms"] },
  shrugs_db:             { primary: ["traps_upper"],         secondary: ["forearms"] },
  dead_hang:             { primary: ["forearms", "lats"],    secondary: ["traps_upper", "abs"] },

  // SHOULDERS (14)
  ohp_barbell:           { primary: ["delts_front", "delts_side"], secondary: ["triceps", "traps_upper", "abs"] },
  ohp_db:                { primary: ["delts_front", "delts_side"], secondary: ["triceps", "traps_upper"] },
  shoulder_press_mach:   { primary: ["delts_front", "delts_side"], secondary: ["triceps"] },
  arnold_press:          { primary: ["delts_front", "delts_side"], secondary: ["triceps", "traps_upper"] },
  lateral_raise:         { primary: ["delts_side"],          secondary: ["traps_upper", "delts_front"] },
  cable_lateral_raise:   { primary: ["delts_side"],          secondary: ["traps_upper"] },
  machine_lateral_raise: { primary: ["delts_side"],          secondary: ["traps_upper"] },
  front_raise:           { primary: ["delts_front"],         secondary: ["delts_side", "chest"] },
  rear_delt_fly:         { primary: ["delts_rear"],          secondary: ["traps_mid"] },
  bent_over_rear_delt:   { primary: ["delts_rear"],          secondary: ["traps_mid", "lower_back"] },
  upright_row:           { primary: ["delts_side", "traps_upper"], secondary: ["biceps", "delts_front"] },
  landmine_press:        { primary: ["delts_front", "chest"], secondary: ["triceps", "abs", "obliques"] },
  lu_raise:              { primary: ["delts_side", "traps_upper"], secondary: ["delts_front"] },
  barbell_shrug:         { primary: ["traps_upper"],         secondary: ["forearms"] },

  // ARMS (17)
  barbell_curl:       { primary: ["biceps"],   secondary: ["forearms"] },
  ez_bar_curl:        { primary: ["biceps"],   secondary: ["forearms"] },
  db_curl:            { primary: ["biceps"],   secondary: ["forearms"] },
  incline_db_curl:    { primary: ["biceps"],   secondary: ["forearms"] },
  hammer_curl:        { primary: ["biceps", "forearms"], secondary: [] },
  preacher_curl:      { primary: ["biceps"],   secondary: ["forearms"] },
  cable_curl:         { primary: ["biceps"],   secondary: ["forearms"] },
  concentration_curl: { primary: ["biceps"],   secondary: ["forearms"] },
  triceps_pushdown:   { primary: ["triceps"],  secondary: ["forearms"] },
  rope_pushdown:      { primary: ["triceps"],  secondary: ["forearms"] },
  overhead_triceps:   { primary: ["triceps"],  secondary: ["abs"] },
  skullcrusher:       { primary: ["triceps"],  secondary: ["forearms"] },
  close_grip_bench:   { primary: ["triceps", "chest"], secondary: ["delts_front"] },
  dips:               { primary: ["triceps"],  secondary: ["chest", "delts_front"] },
  dip_machine:        { primary: ["triceps"],  secondary: ["chest", "delts_front"] },
  db_kickback:        { primary: ["triceps"],  secondary: ["delts_rear"] },
  wrist_curl:         { primary: ["forearms"], secondary: [] },

  // LEGS (18)
  barbell_squat:     { primary: ["quads", "glutes"],       secondary: ["hamstrings", "lower_back", "abs", "adductors"] },
  front_squat:       { primary: ["quads"],                 secondary: ["glutes", "abs", "traps_upper"] },
  goblet_squat:      { primary: ["quads", "glutes"],       secondary: ["abs", "adductors"] },
  hack_squat:        { primary: ["quads"],                 secondary: ["glutes", "calves"] },
  leg_press:         { primary: ["quads", "glutes"],       secondary: ["hamstrings", "calves"] },
  rdl:               { primary: ["hamstrings", "glutes"],  secondary: ["lower_back", "forearms", "lats"] },
  db_rdl:            { primary: ["hamstrings", "glutes"],  secondary: ["lower_back", "forearms"] },
  leg_extension:     { primary: ["quads"],                 secondary: [] },
  leg_curl:          { primary: ["hamstrings"],            secondary: ["calves"] },
  lying_leg_curl:    { primary: ["hamstrings"],            secondary: ["calves", "glutes"] },
  bulgarian_squat:   { primary: ["quads", "glutes"],       secondary: ["hamstrings", "adductors", "abs"] },
  walking_lunge:     { primary: ["quads", "glutes"],       secondary: ["hamstrings", "calves", "abs"] },
  hip_thrust:        { primary: ["glutes"],                secondary: ["hamstrings", "quads", "abs"] },
  hip_abduction:     { primary: ["abductors", "glutes"],   secondary: [] },
  hip_adduction:     { primary: ["adductors"],             secondary: [] },
  calf_raise:        { primary: ["calves"],                secondary: [] },
  seated_calf_raise: { primary: ["calves"],                secondary: [] },
  wall_sit:          { primary: ["quads"],                 secondary: ["glutes", "calves"] },

  // CORE (12)
  plank:             { primary: ["abs"],                 secondary: ["obliques", "lower_back", "delts_front"] },
  side_plank:        { primary: ["obliques"],            secondary: ["abs", "delts_side", "abductors"] },
  ab_crunch:         { primary: ["abs"],                 secondary: ["obliques"] },
  cable_crunch:      { primary: ["abs"],                 secondary: ["obliques"] },
  hanging_leg_raise: { primary: ["abs"],                 secondary: ["obliques", "forearms", "quads"] },
  captains_chair:    { primary: ["abs"],                 secondary: ["obliques", "quads"] },
  ab_wheel:          { primary: ["abs"],                 secondary: ["lats", "delts_front", "lower_back"] },
  russian_twist:     { primary: ["obliques", "abs"],     secondary: [] },
  pallof_press:      { primary: ["obliques", "abs"],     secondary: ["delts_front"] },
  back_extension:    { primary: ["lower_back", "glutes"], secondary: ["hamstrings"] },
  hollow_hold:       { primary: ["abs"],                 secondary: ["obliques", "quads"] },
  dead_bug:          { primary: ["abs"],                 secondary: ["obliques"] },

  // FULL BODY (9)
  burpee:          { primary: ["quads", "chest", "abs"],       secondary: ["delts_front", "triceps", "glutes", "calves"] },
  kb_swing:        { primary: ["glutes", "hamstrings"],        secondary: ["lower_back", "abs", "delts_front", "forearms"] },
  db_thruster:     { primary: ["quads", "delts_front"],        secondary: ["glutes", "triceps", "abs"] },
  medball_slam:    { primary: ["abs", "lats"],                 secondary: ["delts_front", "triceps", "quads"] },
  farmers_walk:    { primary: ["forearms", "traps_upper"],     secondary: ["abs", "obliques", "quads", "calves"] },
  battle_ropes:    { primary: ["delts_front", "delts_side"],   secondary: ["abs", "forearms", "lats", "quads"] },
  sled_push:       { primary: ["quads", "glutes", "calves"],   secondary: ["abs", "delts_front", "triceps"] },
  box_jump:        { primary: ["quads", "glutes", "calves"],   secondary: ["hamstrings", "abs"] },
  clean_and_press: { primary: ["quads", "glutes", "delts_front"], secondary: ["traps_upper", "triceps", "lower_back", "hamstrings"] }
};

export function getExerciseMuscles(exerciseId, fallbackGroup = "") {
  if (exerciseId && EXERCISE_MUSCLES[exerciseId]) {
    return EXERCISE_MUSCLES[exerciseId];
  }
  const g = String(fallbackGroup || "").toLowerCase();
  if (g.includes("chest") || g.includes("груд") || g.includes("klat")) return { primary: ["chest"], secondary: ["triceps", "delts_front"] };
  if (g.includes("back") || g.includes("спин") || g.includes("plec")) return { primary: ["lats", "traps_mid"], secondary: ["biceps"] };
  if (g.includes("shldr") || g.includes("shoulder") || g.includes("плеч") || g.includes("bark")) return { primary: ["delts_front", "delts_side"], secondary: ["triceps"] };
  if (g.includes("arm") || g.includes("рук") || g.includes("ram")) return { primary: ["biceps", "triceps"], secondary: ["forearms"] };
  if (g.includes("leg") || g.includes("ног")) return { primary: ["quads", "glutes"], secondary: ["hamstrings"] };
  if (g.includes("core") || g.includes("кор") || g.includes("пресс") || g.includes("brz")) return { primary: ["abs", "obliques"], secondary: ["lower_back"] };
  return { primary: ["quads", "chest", "lats"], secondary: ["abs", "delts_front"] };
}
