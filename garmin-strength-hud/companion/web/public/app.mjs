import { KG_TO_LB, parseFitWorkoutBytes, parseTextWorkout, WEB_CATALOG } from "./importer.mjs";

const STORAGE_KEY = "strength_hud_web_v2";
const MAX_WATCH_BYTES = 7800;

const I18N = {
  en: {
    tagline: "Web Companion · Zero-Install Garmin Sync",
    sync_heading: "Pair & Sync Garmin Watch",
    sync_desc: "On your Garmin watch press MENU → Pair Watch, scan the QR code or enter the 6-char code once — then press Sync Plan on your watch anytime.",
    btn_pair_watch: "Pair Watch",
    btn_publish: "Push Plans to Watch",
    btn_watch_logs: "Watch History",
    btn_share_plan: "Share Link",
    btn_import: "Import Text / .FIT / JSON",
    btn_export: "Download JSON",
    pro_title: "Strength HUD Watch — Lifetime Pro",
    pro_desc: "Unlock unlimited custom plans & cloud sync forever for your paired watch (100% free companions).",
    pro_cta: "Unlock Lifetime Pro",
    logs_heading: "Watch Workout History",
    btn_export_csv: "CSV",
    legacy_summary: "Alternative: Sync via Connect IQ Settings code (without pairing)",
    btn_legacy_code: "Generate Connect IQ Settings Code",
    push_ok: "✓ Plans saved for your paired watch! On your watch press MENU → Sync Plan.",
    push_need_pair: "Pair your watch above first (MENU → Pair Watch on watch), or use the Connect IQ Settings code below.",
    share_ok: "✓ Share link ready — send it to a friend or coach:",
    your_code: "CONNECT IQ SETTINGS CODE",
    btn_copy: "Copy",
    share_link_label: "Share link:",
    step_1: "Open Garmin Connect IQ app on your phone → Strength HUD → Settings.",
    step_2: 'Enter the 6-character code into "Cloud Sync Code" and tap Save.',
    step_3: "On your watch, press MENU → Sync Plan. Your workouts are cached offline!",
    workouts_heading: "My Workouts",
    btn_new_workout: "+ New",
    editor_heading: "Workout Editor",
    btn_duplicate: "Duplicate",
    btn_delete: "Delete",
    field_title: "Title",
    field_warmup: "Warm-up (min)",
    field_transition: "Transition (sec)",
    field_cooldown: "Cool-down (min)",
    exercises_heading: "Exercises",
    btn_add_exercise: "+ Add Exercise",
    link_support: "Support & Setup",
    link_privacy: "Privacy Policy",
    modal_catalog: "Exercise Library",
    btn_create_add: "+ Add Custom",
    modal_import: "Import Workout",
    import_hint: "Paste from Notes, Telegram, Strong, Hevy, or ChatGPT (e.g. Bench Press 4x10 60kg, A1. Lateral Raise 3x15 8kg, Plank 3x60s):",
    btn_import_text: "Import Text",
    btn_import_file: "Upload .FIT / .JSON",
    garmin_bm_title: "Export from Garmin Connect Web (zero passwords):",
    garmin_bm_desc: "Open your workout on connect.garmin.com, copy the exercise list text, and paste above — or upload any downloaded .FIT workout file."
  },
  ru: {
    tagline: "Веб-компаньон · Синхронизация Garmin без установки",
    sync_heading: "Привязка и синхронизация часов",
    sync_desc: "На часах Garmin нажмите MENU → Привязать часы, отсканируйте QR-код или введите 6 знаков 1 раз — дальше просто жмите «Синхр. план» на часах.",
    btn_pair_watch: "Привязать часы",
    btn_publish: "Отправить планы на часы",
    btn_watch_logs: "История с часов",
    btn_share_plan: "Поделиться ссылкой",
    btn_import: "Импорт текста / .FIT / JSON",
    btn_export: "Скачать JSON",
    pro_title: "Strength HUD на часы — Lifetime Pro",
    pro_desc: "Безлимитные кастомные программы и облачная синхронизация навсегда для привязанных часов (компаньоны 100% бесплатны).",
    pro_cta: "Открыть Lifetime Pro",
    logs_heading: "История тренировок с часов",
    btn_export_csv: "CSV",
    legacy_summary: "Альтернатива: резервный код для настроек Connect IQ (без привязки)",
    btn_legacy_code: "Создать код для настроек Connect IQ",
    push_ok: "✓ Планы отправлены на ваши часы! На часах нажмите MENU → Синхр. план.",
    push_need_pair: "Сначала привяжите часы выше (на часах MENU → Привязать часы) или откройте резервный способ ниже.",
    share_ok: "✓ Ссылка для обмена готова — отправьте другу или тренеру:",
    your_code: "КОД ДЛЯ НАСТРОЕК CONNECT IQ",
    btn_copy: "Копировать",
    share_link_label: "Ссылка для обмена:",
    step_1: "Откройте приложение Garmin Connect IQ на телефоне → Strength HUD → Настройки.",
    step_2: "Введите 6-значный код в поле «Код облач. синхр.» и нажмите Сохранить.",
    step_3: "На часах нажмите MENU → Синхр. план. Планы сохранятся оффлайн!",
    workouts_heading: "Мои тренировки",
    btn_new_workout: "+ Новая",
    editor_heading: "Редактор тренировки",
    btn_duplicate: "Дублировать",
    btn_delete: "Удалить",
    field_title: "Название",
    field_warmup: "Разминка (мин)",
    field_transition: "Переход (сек)",
    field_cooldown: "Заминка (мин)",
    exercises_heading: "Упражнения",
    btn_add_exercise: "+ Добавить упр.",
    link_support: "Помощь и настройка",
    link_privacy: "Политика конфиденциальности",
    modal_catalog: "Каталог упражнений",
    btn_create_add: "+ Добавить своё",
    modal_import: "Импорт тренировки",
    import_hint: "Вставьте план из Заметок, Telegram, Strong, Hevy или ChatGPT (напр. Жим 4x10 60кг, A1. Махи 3x15 8кг, Планка 3x60с):",
    btn_import_text: "Импортировать текст",
    btn_import_file: "Загрузить .FIT / .JSON",
    garmin_bm_title: "Перенос из Garmin Connect Web (без паролей):",
    garmin_bm_desc: "Откройте тренировку на connect.garmin.com, скопируйте список упражнений и вставьте выше — или загрузите .FIT файл."
  },
  pl: {
    tagline: "Web Companion · Synchronizacja Garmin bez instalacji",
    sync_heading: "Parowanie i synchronizacja zegarka",
    sync_desc: "Na zegarku Garmin naciśnij MENU → Paruj zegarek, zeskanuj kod QR lub wpisz 6 znaków raz — potem klikaj Synchr. plan na zegarku.",
    btn_pair_watch: "Paruj zegarek",
    btn_publish: "Wyślij plany na zegarek",
    btn_watch_logs: "Historia z zegarka",
    btn_share_plan: "Udostępnij link",
    btn_import: "Import tekstu / .FIT / JSON",
    btn_export: "Pobierz JSON",
    pro_title: "Strength HUD Zegarek — Lifetime Pro",
    pro_desc: "Odblokuj nielimitowane własne plany i synchronizację na zawsze dla sparowanego zegarka (aplikacje towarzyszące 100% darmowe).",
    pro_cta: "Odblokuj Lifetime Pro",
    logs_heading: "Historia treningów z zegarka",
    btn_export_csv: "CSV",
    legacy_summary: "Alternatywa: kod zapasowy do ustawień Connect IQ (bez parowania)",
    btn_legacy_code: "Generuj kod do ustawień Connect IQ",
    push_ok: "✓ Plany wysłane na Twój zegarek! Naciśnij na zegarku MENU → Synchr. plan.",
    push_need_pair: "Najpierw sparuj zegarek powyżej (MENU → Paruj zegarek) lub użyj kodu zapasowego poniżej.",
    share_ok: "✓ Link gotowy — wyślij znajomemu lub trenerowi:",
    your_code: "KOD DO USTAWIEŃ CONNECT IQ",
    btn_copy: "Kopiuj",
    share_link_label: "Link udostępniania:",
    step_1: "Otwórz Garmin Connect IQ na telefonie → Strength HUD → Ustawienia.",
    step_2: "Wpisz 6-znakowy kod w polu „Kod synchr. chmury” i zapisz.",
    step_3: "Na zegarku naciśnij MENU → Synchr. plan. Plany zapiszą się offline!",
    workouts_heading: "Moje treningi",
    btn_new_workout: "+ Nowy",
    editor_heading: "Edytor treningu",
    btn_duplicate: "Duplikuj",
    btn_delete: "Usuń",
    field_title: "Nazwa",
    field_warmup: "Rozgrzewka (min)",
    field_transition: "Przejście (sek)",
    field_cooldown: "Schłodzenie (min)",
    exercises_heading: "Ćwiczenia",
    btn_add_exercise: "+ Dodaj ćwicz.",
    link_support: "Pomoc i konfiguracja",
    link_privacy: "Polityka prywatności",
    modal_catalog: "Katalog ćwiczeń",
    btn_create_add: "+ Dodaj własne",
    modal_import: "Import treningu",
    import_hint: "Wklej plan z Notatek, Telegrama, Strong, Hevy lub ChatGPT (np. Wyciskanie 4x10 60kg, Deska 3x60s):",
    btn_import_text: "Importuj tekst",
    btn_import_file: "Wczytaj .FIT / .JSON",
    garmin_bm_title: "Przeniesienie z Garmin Connect Web (bez haseł):",
    garmin_bm_desc: "Otwórz trening na connect.garmin.com, skopiuj listę ćwiczeń i wklej powyżej — lub wgraj plik .FIT."
  }
};

function defaultWorkouts() {
  return [
    {
      id: "full_body",
      title: "Full Body A",
      warmupSec: 300,
      cooldownSec: 0,
      transitionRestSec: 90,
      exercises: [
        { id: "leg_press", name: "Leg Press", group: "Legs", sets: 3, warmupSets: 1, reps: 12, weight: 100, restSec: 90, uni: false, bw: false, timed: false, targetSec: 0, ss: "" },
        { id: "bench_press", name: "Barbell Bench Press", group: "Chest", sets: 3, warmupSets: 1, reps: 10, weight: 60, restSec: 90, uni: false, bw: false, timed: false, targetSec: 0, ss: "" },
        { id: "lat_pulldown", name: "Lat Pulldown", group: "Back", sets: 3, warmupSets: 0, reps: 12, weight: 50, restSec: 90, uni: false, bw: false, timed: false, targetSec: 0, ss: "" },
        { id: "plank", name: "Plank Hold", group: "Core", sets: 3, warmupSets: 0, reps: 1, weight: 0, restSec: 60, uni: false, bw: true, timed: true, targetSec: 60, ss: "" }
      ]
    },
    {
      id: "push_day",
      title: "Push: Chest/Shldr",
      warmupSec: 0,
      cooldownSec: 0,
      transitionRestSec: 90,
      exercises: [
        { id: "bench_press", name: "Barbell Bench Press", group: "Chest", sets: 4, warmupSets: 1, reps: 8, weight: 60, restSec: 120, uni: false, bw: false, timed: false, targetSec: 0, ss: "" },
        { id: "lateral_raise", name: "Lateral Raise", group: "Shoulders", sets: 3, warmupSets: 0, reps: 15, weight: 8, restSec: 60, uni: false, bw: false, timed: false, targetSec: 0, ss: "A" },
        { id: "triceps_pushdown", name: "Triceps Pushdown", group: "Arms", sets: 3, warmupSets: 0, reps: 15, weight: 25, restSec: 75, uni: false, bw: false, timed: false, targetSec: 0, ss: "A" }
      ]
    }
  ];
}

let state = loadState();
let activeIdx = 0;

function loadState() {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed.workouts) && parsed.workouts.length > 0) {
        return {
          lang: parsed.lang || "en",
          unit: parsed.unit || "kg",
          code: parsed.code || "",
          editToken: parsed.editToken || "",
          workspaceId: parsed.workspaceId || "",
          workspaceToken: parsed.workspaceToken || "",
          watchId: parsed.watchId || "",
          isPro: Boolean(parsed.isPro),
          workouts: parsed.workouts
        };
      }
    }
  } catch {}
  return { lang: "en", unit: "kg", code: "", editToken: "", workouts: defaultWorkouts() };
}

function saveState() {
  localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  updateByteBudget();
}

function kgToDisp(kg) {
  if (state.unit === "lb") return Math.round(kg * KG_TO_LB * 2) / 2;
  return Math.round(kg * 10) / 10;
}

function dispToKg(val) {
  const n = Number(val) || 0;
  if (n <= 0) return 0;
  if (state.unit === "lb") return Math.round((n / KG_TO_LB) * 10) / 10;
  return Math.round(n * 10) / 10;
}

function buildPayload() {
  return {
    version: 2,
    defaultRestSec: 90,
    transitionRestSec: 90,
    catalog: WEB_CATALOG.slice(0, 20).map((c) => ({
      id: c.id,
      name: localizedCatName(c),
      group: c.group,
      weight: c.weight,
      uni: Boolean(c.uni),
      bw: Boolean(c.bw),
      timed: Boolean(c.timed),
      targetSec: c.targetSec || 0
    })),
    workouts: state.workouts
  };
}

function localizedCatName(c) {
  if (state.lang === "ru" && c.nameRu) return c.nameRu;
  if (state.lang === "pl" && c.namePl) return c.namePl;
  return c.name;
}

function updateByteBudget() {
  const bytes = new TextEncoder().encode(JSON.stringify(buildPayload())).length;
  const badge = document.getElementById("byteBudget");
  badge.textContent = `${bytes} / ${MAX_WATCH_BYTES} B`;
  badge.classList.toggle("warn", bytes > MAX_WATCH_BYTES);
}

function applyI18n() {
  const dict = I18N[state.lang] || I18N.en;
  document.querySelectorAll("[data-i18n]").forEach((el) => {
    const key = el.getAttribute("data-i18n");
    if (dict[key]) el.textContent = dict[key];
  });
  document.querySelectorAll("#langSwitch button").forEach((b) => {
    b.classList.toggle("active", b.dataset.lang === state.lang);
  });
  document.querySelectorAll("#unitSwitch button").forEach((b) => {
    b.classList.toggle("active", b.dataset.unit === state.unit);
  });
}

function renderWorkoutsList() {
  const list = document.getElementById("workoutsList");
  list.innerHTML = "";
  state.workouts.forEach((w, idx) => {
    const el = document.createElement("div");
    el.className = `workout-item${idx === activeIdx ? " active" : ""}`;
    el.innerHTML = `
      <div class="w-title">${escapeHtml(w.title)}</div>
      <div class="w-meta">${w.exercises.length} ex · W ${Math.floor((w.warmupSec || 0) / 60)}m · C ${Math.floor((w.cooldownSec || 0) / 60)}m</div>
    `;
    el.addEventListener("click", () => {
      activeIdx = idx;
      renderAll();
    });
    list.appendChild(el);
  });
}

function renderEditor() {
  const panel = document.getElementById("editorPanel");
  const w = state.workouts[activeIdx];
  if (!w) {
    panel.classList.add("hidden");
    return;
  }
  panel.classList.remove("hidden");

  document.getElementById("edTitle").value = w.title;
  document.getElementById("edWarmupMin").value = Math.floor((w.warmupSec || 0) / 60);
  document.getElementById("edTransitionSec").value = w.transitionRestSec || 0;
  document.getElementById("edCooldownMin").value = Math.floor((w.cooldownSec || 0) / 60);

  const exContainer = document.getElementById("exercisesList");
  exContainer.innerHTML = "";

  w.exercises.forEach((ex, i) => {
    const card = document.createElement("div");
    card.className = "ex-card";
    const unitLbl = state.unit;
    const goalLabel = ex.timed ? "Sec" : "Reps";
    const goalVal = ex.timed ? (ex.targetSec || 45) : ex.reps;

    card.innerHTML = `
      <div class="ex-top">
        <input type="text" class="ex-name" value="${escapeHtml(ex.name)}" maxlength="26" />
        <div class="row-gap">
          <button class="btn-mini ex-up" ${i === 0 ? "disabled" : ""}>↑</button>
          <button class="btn-mini ex-dn" ${i === w.exercises.length - 1 ? "disabled" : ""}>↓</button>
          <button class="btn-mini danger ex-del">✕</button>
        </div>
      </div>
      <div class="ex-nums">
        <label>Sets<input type="number" class="ex-sets" min="1" max="20" value="${ex.sets}" /></label>
        <label>WU<input type="number" class="ex-wu" min="0" max="5" value="${ex.warmupSets || 0}" /></label>
        <label>${goalLabel}<input type="number" class="ex-goal" min="1" max="600" value="${goalVal}" /></label>
        <label>Wt (${unitLbl})<input type="number" class="ex-wt" min="0" max="500" step="0.5" value="${ex.bw ? 0 : kgToDisp(ex.weight || 0)}" ${ex.bw ? "disabled" : ""} /></label>
        <label>Rest (s)<input type="number" class="ex-rest" min="0" max="600" step="15" value="${ex.restSec}" /></label>
      </div>
      <div class="ex-flags">
        <label><input type="checkbox" class="ex-bw" ${ex.bw ? "checked" : ""} /> BW</label>
        <label><input type="checkbox" class="ex-uni" ${ex.uni ? "checked" : ""} /> 2 Arms</label>
        <label><input type="checkbox" class="ex-timed" ${ex.timed ? "checked" : ""} /> Timed</label>
        <label>SS
          <select class="ex-ss">
            <option value="" ${!ex.ss ? "selected" : ""}>-</option>
            <option value="A" ${ex.ss === "A" ? "selected" : ""}>A</option>
            <option value="B" ${ex.ss === "B" ? "selected" : ""}>B</option>
            <option value="C" ${ex.ss === "C" ? "selected" : ""}>C</option>
          </select>
        </label>
      </div>
    `;

    card.querySelector(".ex-name").addEventListener("input", (e) => { ex.name = e.target.value; saveState(); });
    card.querySelector(".ex-sets").addEventListener("input", (e) => { ex.sets = Math.max(1, Number(e.target.value) || 1); saveState(); });
    card.querySelector(".ex-wu").addEventListener("input", (e) => { ex.warmupSets = Math.max(0, Number(e.target.value) || 0); saveState(); });
    card.querySelector(".ex-goal").addEventListener("input", (e) => {
      const v = Math.max(1, Number(e.target.value) || 1);
      if (ex.timed) ex.targetSec = v; else ex.reps = v;
      saveState();
    });
    card.querySelector(".ex-wt").addEventListener("input", (e) => { ex.weight = dispToKg(e.target.value); saveState(); });
    card.querySelector(".ex-rest").addEventListener("input", (e) => { ex.restSec = Math.max(0, Number(e.target.value) || 0); saveState(); });
    card.querySelector(".ex-bw").addEventListener("change", (e) => { ex.bw = e.target.checked; if (ex.bw) ex.weight = 0; saveState(); renderEditor(); });
    card.querySelector(".ex-uni").addEventListener("change", (e) => { ex.uni = e.target.checked; saveState(); });
    card.querySelector(".ex-timed").addEventListener("change", (e) => {
      ex.timed = e.target.checked;
      if (ex.timed && !ex.targetSec) ex.targetSec = 45;
      saveState();
      renderEditor();
    });
    card.querySelector(".ex-ss").addEventListener("change", (e) => { ex.ss = e.target.value; saveState(); });

    card.querySelector(".ex-up").addEventListener("click", () => {
      if (i > 0) {
        [w.exercises[i - 1], w.exercises[i]] = [w.exercises[i], w.exercises[i - 1]];
        saveState();
        renderEditor();
      }
    });
    card.querySelector(".ex-dn").addEventListener("click", () => {
      if (i < w.exercises.length - 1) {
        [w.exercises[i + 1], w.exercises[i]] = [w.exercises[i], w.exercises[i + 1]];
        saveState();
        renderEditor();
      }
    });
    card.querySelector(".ex-del").addEventListener("click", () => {
      w.exercises.splice(i, 1);
      saveState();
      renderAll();
    });

    exContainer.appendChild(card);
  });
}

function renderCatalog(filterText = "") {
  const grid = document.getElementById("catalogGrid");
  grid.innerHTML = "";
  const q = filterText.trim().toLowerCase();
  WEB_CATALOG.filter((c) => {
    if (!q) return true;
    return c.name.toLowerCase().includes(q) || localizedCatName(c).toLowerCase().includes(q) || c.group.toLowerCase().includes(q);
  }).forEach((c) => {
    const btn = document.createElement("button");
    btn.className = "cat-btn";
    btn.innerHTML = `<strong>${escapeHtml(localizedCatName(c))}</strong><small>${escapeHtml(c.group)}</small>`;
    btn.addEventListener("click", () => {
      const w = state.workouts[activeIdx];
      if (!w) return;
      w.exercises.push({
        id: c.id,
        name: localizedCatName(c).slice(0, 26),
        group: c.group,
        sets: 3,
        warmupSets: 0,
        reps: c.timed ? 1 : 12,
        weight: c.weight || 0,
        restSec: 90,
        uni: Boolean(c.uni),
        bw: Boolean(c.bw),
        timed: Boolean(c.timed),
        targetSec: c.targetSec || 0,
        ss: ""
      });
      saveState();
      document.getElementById("catalogModal").close();
      renderAll();
    });
    grid.appendChild(btn);
  });
}

function renderAll() {
  applyI18n();
  renderWorkoutsList();
  renderEditor();
  updateByteBudget();
  renderPairStatus();
  if (state.code && !state.watchId) {
    showSyncCodeResult(state.code, `${location.origin}/?share=${state.code}`);
  }
}

function showPushConfirm(message, shareUrl = "") {
  const box = document.getElementById("pushConfirmBox");
  const txt = document.getElementById("pushConfirmText");
  const shareRow = document.getElementById("shareInlineRow");
  const anchor = document.getElementById("shareLinkAnchor");
  box.classList.remove("hidden");
  txt.textContent = message;
  if (shareUrl) {
    shareRow.classList.remove("hidden");
    anchor.href = shareUrl;
    anchor.textContent = shareUrl;
  } else {
    shareRow.classList.add("hidden");
  }
}

function showSyncCodeResult(code, shareUrl) {
  const box = document.getElementById("syncResultBox");
  box.classList.remove("hidden");
  document.getElementById("syncCodeDisplay").textContent = code;
  const anchor = document.getElementById("shareLinkAnchor");
  if (anchor && shareUrl) {
    anchor.href = shareUrl;
    anchor.textContent = shareUrl;
  }
}

function escapeHtml(s) {
  return String(s || "").replace(/[&<>"']/g, (ch) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[ch]));
}

// --- Event Wiring ---

document.querySelectorAll("#langSwitch button").forEach((btn) => {
  btn.addEventListener("click", () => {
    state.lang = btn.dataset.lang;
    saveState();
    renderAll();
  });
});

document.querySelectorAll("#unitSwitch button").forEach((btn) => {
  btn.addEventListener("click", () => {
    state.unit = btn.dataset.unit;
    saveState();
    renderAll();
  });
});

document.getElementById("edTitle").addEventListener("input", (e) => {
  if (state.workouts[activeIdx]) {
    state.workouts[activeIdx].title = e.target.value;
    saveState();
    renderWorkoutsList();
  }
});
document.getElementById("edWarmupMin").addEventListener("input", (e) => {
  if (state.workouts[activeIdx]) {
    state.workouts[activeIdx].warmupSec = Math.max(0, Number(e.target.value) || 0) * 60;
    saveState();
    renderWorkoutsList();
  }
});
document.getElementById("edTransitionSec").addEventListener("input", (e) => {
  if (state.workouts[activeIdx]) {
    state.workouts[activeIdx].transitionRestSec = Math.max(0, Number(e.target.value) || 0);
    saveState();
  }
});
document.getElementById("edCooldownMin").addEventListener("input", (e) => {
  if (state.workouts[activeIdx]) {
    state.workouts[activeIdx].cooldownSec = Math.max(0, Number(e.target.value) || 0) * 60;
    saveState();
    renderWorkoutsList();
  }
});

document.getElementById("btnNewWorkout").addEventListener("click", () => {
  state.workouts.push({
    id: `w_${Date.now().toString(36)}`,
    title: `Workout ${state.workouts.length + 1}`,
    warmupSec: 0,
    cooldownSec: 0,
    transitionRestSec: 90,
    exercises: [
      { id: "bench_press", name: "Barbell Bench Press", group: "Chest", sets: 3, warmupSets: 0, reps: 10, weight: 60, restSec: 90, uni: false, bw: false, timed: false, targetSec: 0, ss: "" }
    ]
  });
  activeIdx = state.workouts.length - 1;
  saveState();
  renderAll();
});

document.getElementById("btnDupWorkout").addEventListener("click", () => {
  const cur = state.workouts[activeIdx];
  if (!cur) return;
  const copy = JSON.parse(JSON.stringify(cur));
  copy.id = `w_${Date.now().toString(36)}`;
  copy.title = `${cur.title} Copy`.slice(0, 26);
  state.workouts.push(copy);
  activeIdx = state.workouts.length - 1;
  saveState();
  renderAll();
});

document.getElementById("btnDelWorkout").addEventListener("click", () => {
  if (state.workouts.length <= 1) return;
  state.workouts.splice(activeIdx, 1);
  activeIdx = Math.max(0, activeIdx - 1);
  saveState();
  renderAll();
});

// Catalog Modal
const catalogModal = document.getElementById("catalogModal");
document.getElementById("btnAddEx").addEventListener("click", () => {
  document.getElementById("catalogSearch").value = "";
  renderCatalog("");
  catalogModal.showModal();
});
document.getElementById("btnCloseCatalog").addEventListener("click", () => catalogModal.close());
document.getElementById("catalogSearch").addEventListener("input", (e) => renderCatalog(e.target.value));
document.getElementById("btnAddCustomEx").addEventListener("click", () => {
  const input = document.getElementById("customExName");
  const name = input.value.trim();
  if (!name || !state.workouts[activeIdx]) return;
  state.workouts[activeIdx].exercises.push({
    id: `cust_${Date.now().toString(36)}`,
    name: name.slice(0, 26),
    group: "Gym",
    sets: 3,
    warmupSets: 0,
    reps: 12,
    weight: 20,
    restSec: 90,
    uni: false,
    bw: false,
    timed: false,
    targetSec: 0,
    ss: ""
  });
  input.value = "";
  saveState();
  catalogModal.close();
  renderAll();
});

// Import Modal
const importModal = document.getElementById("importModal");
const importErr = document.getElementById("importError");
document.getElementById("btnImportOpen").addEventListener("click", () => {
  importErr.classList.add("hidden");
  importModal.showModal();
});
document.getElementById("btnCloseImport").addEventListener("click", () => importModal.close());

document.getElementById("btnParseText").addEventListener("click", () => {
  try {
    const plan = parseTextWorkout(document.getElementById("importTextArea").value);
    state.workouts.push(plan);
    activeIdx = state.workouts.length - 1;
    saveState();
    importModal.close();
    renderAll();
  } catch (err) {
    importErr.textContent = err.message;
    importErr.classList.remove("hidden");
  }
});

document.getElementById("importFileInput").addEventListener("change", async (e) => {
  const file = e.target.files?.[0];
  if (!file) return;
  try {
    if (file.name.toLowerCase().endsWith(".fit")) {
      const buf = new Uint8Array(await file.arrayBuffer());
      const plan = parseFitWorkoutBytes(buf);
      state.workouts.push(plan);
      activeIdx = state.workouts.length - 1;
    } else {
      const text = await file.text();
      const parsed = JSON.parse(text);
      const list = Array.isArray(parsed.workouts) ? parsed.workouts : [];
      if (list.length === 0) throw new Error("No workouts[] found in JSON");
      state.workouts.push(...list);
      activeIdx = state.workouts.length - 1;
    }
    saveState();
    importModal.close();
    renderAll();
  } catch (err) {
    importErr.textContent = err.message;
    importErr.classList.remove("hidden");
  }
  e.target.value = "";
});

// Download JSON
document.getElementById("btnExportJson").addEventListener("click", () => {
  const blob = new Blob([JSON.stringify(buildPayload(), null, 2)], { type: "application/json" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = "strength-hud-schedule.json";
  a.click();
});

// Publish & Push Plans (pushes to paired Watch Workspace if paired + updates Share Sync Code)
let cachedCheckoutUrl = "";
let cachedLogs = [];

async function loadWebConfig() {
  try {
    const res = await fetch("/v1/config");
    if (res.ok) {
      const cfg = await res.json();
      cachedCheckoutUrl = cfg.checkoutUrl || "";
      renderPairStatus();
    }
  } catch {}
}

function renderPairStatus() {
  const statusBox = document.getElementById("pairStatusBox");
  const logsBtn = document.getElementById("btnLoadLogs");
  const proBox = document.getElementById("proUnlockBox");
  const proLink = document.getElementById("proCheckoutLink");
  const legacyDetails = document.getElementById("legacySyncDetails");

  if (state.watchId && state.workspaceId) {
    statusBox.classList.remove("hidden");
    legacyDetails?.classList.add("hidden");
    const shortId = `${state.watchId.slice(0, 6)}…${state.watchId.slice(-4)}`;
    const lbl = {
      en: state.isPro ? `✓ Paired Watch ${shortId} · PRO Lifetime` : `✓ Paired Watch ${shortId} · Trial (3 custom runs)`,
      ru: state.isPro ? `✓ Часы привязаны (${shortId}) · PRO Навсегда` : `✓ Часы привязаны (${shortId}) · Триал (3 кастомных запуска)`,
      pl: state.isPro ? `✓ Zegarek sparowany (${shortId}) · PRO Na zawsze` : `✓ Zegarek sparowany (${shortId}) · Trial (3 własne sesje)`
    }[state.lang] || `✓ Paired Watch ${shortId}`;
    statusBox.textContent = lbl;
    logsBtn.classList.remove("hidden");
    if (!state.isPro && cachedCheckoutUrl) {
      proBox.classList.remove("hidden");
      const sep = cachedCheckoutUrl.includes("?") ? "&" : "?";
      proLink.href = `${cachedCheckoutUrl}${sep}checkout[custom][watchId]=${encodeURIComponent(state.watchId)}`;
    } else {
      proBox.classList.add("hidden");
    }
  } else {
    statusBox.classList.add("hidden");
    logsBtn.classList.add("hidden");
    proBox.classList.add("hidden");
    legacyDetails?.classList.remove("hidden");
  }
}

async function claimPairCode(rawCode) {
  const cleanCode = String(rawCode || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
  if (cleanCode.length < 6) {
    alert("Enter the 6-character code shown on your Garmin watch.");
    return;
  }
  const btn = document.getElementById("btnClaimPair");
  btn.disabled = true;
  try {
    const res = await fetch("/v1/watch/pair/claim", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        ...(state.workspaceToken ? { "X-Edit-Token": state.workspaceToken } : {})
      },
      body: JSON.stringify({
        pairCode: cleanCode,
        workspaceId: state.workspaceId || undefined,
        editToken: state.workspaceToken || undefined
      })
    });
    const data = await res.json();
    if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);
    state.workspaceId = data.workspaceId;
    state.workspaceToken = data.editToken;
    state.watchId = data.watchId;
    state.isPro = Boolean(data.license?.pro);
    document.getElementById("pairCodeInput").value = "";
    saveState();
    renderPairStatus();
    await pushPlansToPairedWorkspace();
    showPushConfirm((I18N[state.lang] || I18N.en).push_ok);
  } catch (err) {
    alert(`Pairing failed: ${err.message}`);
  } finally {
    btn.disabled = false;
  }
}

document.getElementById("btnClaimPair").addEventListener("click", () => {
  claimPairCode(document.getElementById("pairCodeInput").value);
});

async function pushPlansToPairedWorkspace() {
  if (!state.workspaceId || !state.workspaceToken) return null;
  const res = await fetch(`/v1/workspace/${encodeURIComponent(state.workspaceId)}/plans`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Edit-Token": state.workspaceToken
    },
    body: JSON.stringify(buildPayload())
  });
  const data = await res.json();
  if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);
  return data;
}

document.getElementById("btnLoadLogs").addEventListener("click", async () => {
  if (!state.workspaceId || !state.workspaceToken) return;
  const box = document.getElementById("watchLogsBox");
  const list = document.getElementById("watchLogsList");
  try {
    const res = await fetch(`/v1/workspace/${encodeURIComponent(state.workspaceId)}/logs`, {
      headers: { "X-Edit-Token": state.workspaceToken }
    });
    const data = await res.json();
    if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);
    cachedLogs = Array.isArray(data.logs) ? data.logs : [];
    const matchedWatch = (data.watches || []).find((w) => w.watchId === state.watchId);
    if (matchedWatch) {
      state.isPro = Boolean(matchedWatch.pro);
      saveState();
      renderPairStatus();
    }
    box.classList.remove("hidden");
    list.innerHTML = "";
    if (cachedLogs.length === 0) {
      list.innerHTML = `<div class="muted">No cloud workout logs received yet. Finish a workout on your watch!</div>`;
      return;
    }
    cachedLogs.forEach((log) => {
      const row = document.createElement("div");
      row.className = "log-row";
      const vol = state.unit === "lb" ? `${Math.round((log.totalVolKg || 0) * KG_TO_LB)} lb` : `${Math.round(log.totalVolKg || 0)} kg`;
      row.innerHTML = `<strong>${escapeHtml(log.title || log.planId)}</strong><span>${log.totalSets || 0} sets · ${vol}</span>`;
      list.appendChild(row);
    });
  } catch (err) {
    alert(`Failed to load logs: ${err.message}`);
  }
});

document.getElementById("btnExportLogsCsv").addEventListener("click", () => {
  const header = "log_id,title,started_at,duration_sec,total_sets,total_reps,total_volume_kg";
  const rows = cachedLogs.map((l) =>
    [l.logId, `"${String(l.title || "").replace(/"/g, '""')}"`, l.startedAt || 0, l.durSec || 0, l.totalSets || 0, l.totalReps || 0, l.totalVolKg || 0].join(",")
  );
  const blob = new Blob([[header, ...rows].join("\n")], { type: "text/csv" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = "strength-hud-watch-history.csv";
  a.click();
});

async function publishShareBundle() {
  const body = {
    ...buildPayload(),
    code: state.code || undefined,
    editToken: state.editToken || undefined
  };
  const res = await fetch("/v1/sync-bundle", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      ...(state.editToken ? { "X-Edit-Token": state.editToken } : {})
    },
    body: JSON.stringify(body)
  });
  const data = await res.json();
  if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);
  state.code = data.code;
  state.editToken = data.editToken;
  saveState();
  return data;
}

document.getElementById("btnPublishSync").addEventListener("click", async () => {
  const btn = document.getElementById("btnPublishSync");
  btn.disabled = true;
  const dict = I18N[state.lang] || I18N.en;
  try {
    if (state.workspaceId && state.workspaceToken) {
      await pushPlansToPairedWorkspace();
      showPushConfirm(dict.push_ok);
    } else {
      showPushConfirm(dict.push_need_pair);
      document.getElementById("pairCodeInput").focus();
    }
  } catch (err) {
    alert(`Sync failed: ${err.message}`);
  } finally {
    btn.disabled = false;
  }
});

document.getElementById("btnShareLink").addEventListener("click", async () => {
  const btn = document.getElementById("btnShareLink");
  btn.disabled = true;
  const dict = I18N[state.lang] || I18N.en;
  try {
    const data = await publishShareBundle();
    showPushConfirm(dict.share_ok, data.shareUrl);
    navigator.clipboard?.writeText(data.shareUrl).catch(() => {});
  } catch (err) {
    alert(`Share failed: ${err.message}`);
  } finally {
    btn.disabled = false;
  }
});

document.getElementById("btnLegacyCode").addEventListener("click", async () => {
  const btn = document.getElementById("btnLegacyCode");
  btn.disabled = true;
  try {
    const data = await publishShareBundle();
    showSyncCodeResult(data.code, data.shareUrl);
  } catch (err) {
    alert(`Sync failed: ${err.message}`);
  } finally {
    btn.disabled = false;
  }
});

document.getElementById("btnCopyCode").addEventListener("click", () => {
  if (state.code) navigator.clipboard?.writeText(state.code);
});
document.getElementById("btnCopyShare").addEventListener("click", () => {
  const href = document.getElementById("shareLinkAnchor").href;
  if (href) navigator.clipboard?.writeText(href);
});

// Auto-import shared workout link (?share=CODE) OR auto-pair from Watch QR (?pair=CODE)
async function checkUrlParams() {
  const params = new URLSearchParams(location.search);
  const pairParam = params.get("pair");
  if (pairParam) {
    history.replaceState({}, "", "/");
    document.getElementById("pairCodeInput").value = pairParam.toUpperCase();
    await claimPairCode(pairParam);
    return;
  }
  const shareCode = params.get("share");
  if (!shareCode) return;
  try {
    const res = await fetch(`/v1/share/${encodeURIComponent(shareCode)}`);
    if (!res.ok) return;
    const data = await res.json();
    if (data?.bundle?.workouts?.length) {
      state.workouts = data.bundle.workouts;
      state.code = "";
      state.editToken = "";
      activeIdx = 0;
      saveState();
      history.replaceState({}, "", "/");
      renderAll();
    }
  } catch {}
}

if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("/sw.js").catch(() => {});
}

renderAll();
renderPairStatus();
loadWebConfig();
checkUrlParams();
