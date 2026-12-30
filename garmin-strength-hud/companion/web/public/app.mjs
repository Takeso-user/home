import { KG_TO_LB, parseFitWorkoutBytes, parseTextWorkout, WEB_CATALOG } from "./importer.mjs";
import { getExerciseMuscles } from "./exercise-muscles.mjs";
import { renderMuscleChipsHtml, renderMuscleMapSvg } from "./muscle-map.mjs";

const GROUP_LIST = ["All", "Chest", "Back", "Shoulders", "Arms", "Legs", "Core", "Full Body"];
const GROUP_LABELS = {
  All:         { en: "All",       ru: "Все",        pl: "Wszystkie", de: "Alle",      es: "Todos",      fr: "Tous" },
  Chest:       { en: "Chest",     ru: "Грудь",      pl: "Klatka",    de: "Brust",     es: "Pecho",      fr: "Pectoraux" },
  Back:        { en: "Back",      ru: "Спина",      pl: "Plecy",     de: "Rücken",    es: "Espalda",    fr: "Dos" },
  Shoulders:   { en: "Shoulders", ru: "Плечи",      pl: "Barki",     de: "Schultern", es: "Hombros",    fr: "Épaules" },
  Arms:        { en: "Arms",      ru: "Руки",       pl: "Ramiona",   de: "Arme",      es: "Brazos",     fr: "Bras" },
  Legs:        { en: "Legs",      ru: "Ноги",       pl: "Nogi",      de: "Beine",     es: "Piernas",    fr: "Jambes" },
  Core:        { en: "Core",      ru: "Кор",        pl: "Brzuch",    de: "Core",      es: "Core",       fr: "Abdos" },
  "Full Body": { en: "Full Body", ru: "Фулбоди",    pl: "Całe ciało", de: "Ganzkörper", es: "Cuerpo",  fr: "Corps entier" }
};
const PREVIEW_I18N = {
  en: { anim: "Exercise Animation", muscles: "Target Muscles", add: "+ Add to Workout", close: "Close", noAnim: "Custom exercise" },
  ru: { anim: "Техника выполнения", muscles: "Целевые мышцы", add: "+ Добавить в тренировку", close: "Закрыть", noAnim: "Своё упражнение" },
  pl: { anim: "Animacja techniki", muscles: "Docelowe mięśnie", add: "+ Dodaj do treningu", close: "Zamknij", noAnim: "Własne ćwiczenie" },
  de: { anim: "Übungsanimation", muscles: "Zielmuskeln", add: "+ Zum Training", close: "Schließen", noAnim: "Eigene Übung" },
  es: { anim: "Animación", muscles: "Músculos objetivo", add: "+ Añadir", close: "Cerrar", noAnim: "Ejercicio propio" },
  fr: { anim: "Animation", muscles: "Muscles ciblés", add: "+ Ajouter", close: "Fermer", noAnim: "Exercice perso" }
};
let selectedCatalogGroup = "All";
let previewCatalogItem = null;

function localizedGroup(group) {
  return GROUP_LABELS[group]?.[state.lang] || GROUP_LABELS[group]?.en || group;
}

function exerciseMediaUrl(id) {
  if (!id || String(id).startsWith("cust_")) return "";
  return `/media/exercises/${encodeURIComponent(id)}.webp`;
}

const STORAGE_KEY = "strength_hud_web_v2";
const MAX_WATCH_BYTES = 7800;

const SUPPORTED_LANGS = ["en", "de", "es", "fr", "pl", "ru"];

const I18N = {
  en: {
    tagline: "Web Companion · Zero-Install Garmin Sync",
    sync_heading: "Pair & Sync Garmin Watch",
    sync_desc: "On your Garmin watch hold UP (MENU, 1s) → Pair Watch, scan the QR code or enter the 6-char code once — then press Sync Plan anytime.",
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
    logs_empty: "No cloud workout logs received yet. Finish a workout on your watch!",
    btn_export_csv: "CSV",
    push_ok: "✓ Plans saved for your paired watch! On your watch press MENU → Sync Plan.",
    push_need_pair: "Pair your watch above first (MENU → Pair Watch on watch).",
    share_ok: "✓ Share link ready — send it to a friend or coach:",
    btn_copy: "Copy",
    share_link_label: "Share link:",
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
    ed_sets: "Sets",
    ed_wu: "WU",
    ed_reps: "Reps",
    ed_sec: "Sec",
    ed_wt: "Wt",
    ed_rest: "Rest (s)",
    ed_bw: "BW",
    ed_2arms: "2 Arms",
    ed_timed: "Timed",
    ed_ss: "SS",
    ex_short: "ex",
    sets_short: "sets",
    link_support: "Support & Setup",
    link_privacy: "Privacy Policy",
    link_terms: "Terms & Disclaimer",
    footer_disclaimer: "Not affiliated with Garmin Ltd. Garmin®, Connect IQ™, and fēnix® are trademarks of Garmin Ltd. Fitness tracking is for informational purposes only — not medical advice.",
    fmt_summary: "Supported text syntax (local parser, no AI)",
    fmt_sets: "sets×reps",
    fmt_rest: "rest 90s",
    fmt_ss: "superset",
    fmt_timed: "timer",
    fmt_bw: "bw",
    fmt_warmup: "Warmup 10 min",
    fmt_sample_ru: "RU Sample",
    fmt_sample_en: "EN Sample",
    fmt_full_guide: "Full Guide →",
    toast_json_dl: "✓ JSON downloaded",
    toast_link_copied: "✓ Link copied",
    toast_imported: "✓ Imported:",
    toast_loaded_n: "✓ Loaded workouts:",
    toast_enter_code: "Enter the 6-character code from your Garmin watch",
    toast_pair_fail: "Pairing failed:",
    toast_sync_fail: "Sync failed:",
    toast_share_fail: "Share failed:",
    modal_catalog: "Exercise Library",
    search_placeholder: "Search exercises...",
    custom_ex_placeholder: "Custom exercise name...",
    btn_create_add: "+ Add Custom",
    modal_import: "Import Workout",
    import_hint: "Paste from Notes, Telegram, Strong, Hevy, or ChatGPT (e.g. Bench Press 4x10 60kg, A1. Lateral Raise 3x15 8kg, Plank 3x60s):",
    btn_import_text: "Import Text",
    btn_import_file: "Upload .FIT / .JSON",
    garmin_bm_title: "Export from Garmin Connect Web (zero passwords):",
    garmin_bm_desc: "Open your workout on connect.garmin.com, copy the exercise list text, and paste above — or upload any downloaded .FIT workout file."
  },
  de: {
    tagline: "Web-Companion · Garmin-Sync ohne Installation",
    sync_heading: "Garmin-Uhr koppeln & synchronisieren",
    sync_desc: "Halte auf deiner Garmin-Uhr UP (MENU, 1 Sek.) → Uhr koppeln, scanne den QR-Code oder gib den 6-stelligen Code einmalig ein — danach jederzeit Plan synchr. drücken.",
    btn_pair_watch: "Uhr koppeln",
    btn_publish: "Pläne an Uhr senden",
    btn_watch_logs: "Uhr-Verlauf",
    btn_share_plan: "Link teilen",
    btn_import: "Text / .FIT / JSON importieren",
    btn_export: "JSON herunterladen",
    pro_title: "Strength HUD Uhr — Lifetime Pro",
    pro_desc: "Unbegrenzte eigene Trainingspläne & Cloud-Sync dauerhaft für deine gekoppelte Uhr freischalten (Companions 100 % kostenlos).",
    pro_cta: "Lifetime Pro freischalten",
    logs_heading: "Trainingsverlauf der Uhr",
    logs_empty: "Noch keine Cloud-Trainingsdaten empfangen. Beende ein Training auf deiner Uhr!",
    btn_export_csv: "CSV",
    push_ok: "✓ Pläne für deine gekoppelte Uhr gespeichert! Drücke auf der Uhr MENU → Plan synchr.",
    push_need_pair: "Kopple zuerst oben deine Uhr (auf der Uhr MENU → Uhr koppeln).",
    share_ok: "✓ Freigabe-Link bereit — teile ihn mit Freunden oder deinem Coach:",
    btn_copy: "Kopieren",
    share_link_label: "Freigabe-Link:",
    workouts_heading: "Meine Trainings",
    btn_new_workout: "+ Neu",
    editor_heading: "Trainings-Editor",
    btn_duplicate: "Duplizieren",
    btn_delete: "Löschen",
    field_title: "Titel",
    field_warmup: "Aufwärmen (Min.)",
    field_transition: "Übergang (Sek.)",
    field_cooldown: "Cooldown (Min.)",
    exercises_heading: "Übungen",
    btn_add_exercise: "+ Übung hinzu",
    ed_sets: "Sätze",
    ed_wu: "Aufw.",
    ed_reps: "Wdh.",
    ed_sec: "Sek.",
    ed_wt: "Gew.",
    ed_rest: "Pause (s)",
    ed_bw: "EG",
    ed_2arms: "2 Arme",
    ed_timed: "Zeit",
    ed_ss: "SS",
    ex_short: "Üb.",
    sets_short: "Sätze",
    link_support: "Hilfe & Einrichtung",
    link_privacy: "Datenschutz",
    link_terms: "Nutzungsbedingungen",
    footer_disclaimer: "Nicht mit Garmin Ltd. verbunden. Garmin®, Connect IQ™ und fēnix® sind Marken von Garmin Ltd. Fitness-Tracking dient nur zu Informationszwecken — keine medizinische Beratung.",
    fmt_summary: "Unterstützte Textsyntax (lokaler Parser, ohne KI)",
    fmt_sets: "Sätze×Wdh.",
    fmt_rest: "rest 90s",
    fmt_ss: "Supersatz",
    fmt_timed: "Timer",
    fmt_bw: "bw",
    fmt_warmup: "Warmup 10 min",
    fmt_sample_ru: "RU-Beispiel",
    fmt_sample_en: "EN-Beispiel",
    fmt_full_guide: "Vollständige Anleitung →",
    toast_json_dl: "✓ JSON heruntergeladen",
    toast_link_copied: "✓ Link kopiert",
    toast_imported: "✓ Importiert:",
    toast_loaded_n: "✓ Geladene Trainings:",
    toast_enter_code: "Gib den 6-stelligen Code deiner Garmin-Uhr ein",
    toast_pair_fail: "Kopplung fehlgeschlagen:",
    toast_sync_fail: "Sync fehlgeschlagen:",
    toast_share_fail: "Teilen fehlgeschlagen:",
    modal_catalog: "Übungsbibliothek",
    search_placeholder: "Übungen suchen...",
    custom_ex_placeholder: "Name der eigenen Übung...",
    btn_create_add: "+ Eigene hinzu",
    modal_import: "Training importieren",
    import_hint: "Aus Notizen, Telegram, Strong, Hevy oder ChatGPT einfügen (z. B. Bankdrücken 4x10 60kg, A1. Seitheben 3x15 8kg, Plank 3x60s):",
    btn_import_text: "Text importieren",
    btn_import_file: ".FIT / .JSON hochladen",
    garmin_bm_title: "Aus Garmin Connect Web übernehmen (ohne Passwort):",
    garmin_bm_desc: "Öffne dein Training auf connect.garmin.com, kopiere die Übungsliste und füge sie oben ein — oder lade eine heruntergeladene .FIT-Datei hoch."
  },
  es: {
    tagline: "Web Companion · Sincronización Garmin sin instalar",
    sync_heading: "Vincular y sincronizar reloj Garmin",
    sync_desc: "En tu reloj Garmin mantén pulsado UP (MENU, 1 s) → Vincular reloj, escanea el QR o introduce el código de 6 caracteres una vez — luego pulsa Sincr. plan cuando quieras.",
    btn_pair_watch: "Vincular reloj",
    btn_publish: "Enviar planes al reloj",
    btn_watch_logs: "Historial del reloj",
    btn_share_plan: "Compartir enlace",
    btn_import: "Importar Texto / .FIT / JSON",
    btn_export: "Descargar JSON",
    pro_title: "Strength HUD Reloj — Lifetime Pro",
    pro_desc: "Desbloquea planes personalizados ilimitados y sincronización en la nube para siempre en tu reloj vinculado (companions 100 % gratis).",
    pro_cta: "Desbloquear Lifetime Pro",
    logs_heading: "Historial de entrenamientos",
    logs_empty: "Aún no hay entrenamientos en la nube. ¡Termina una sesión en tu reloj!",
    btn_export_csv: "CSV",
    push_ok: "✓ ¡Planes guardados para tu reloj vinculado! En el reloj pulsa MENU → Sincr. plan.",
    push_need_pair: "Vincula primero tu reloj arriba (MENU → Vincular reloj en el reloj).",
    share_ok: "✓ Enlace listo — envíalo a un amigo o entrenador:",
    btn_copy: "Copiar",
    share_link_label: "Enlace compartido:",
    workouts_heading: "Mis rutinas",
    btn_new_workout: "+ Nueva",
    editor_heading: "Editor de rutina",
    btn_duplicate: "Duplicar",
    btn_delete: "Eliminar",
    field_title: "Título",
    field_warmup: "Calent. (min)",
    field_transition: "Transición (seg)",
    field_cooldown: "Enfriam. (min)",
    exercises_heading: "Ejercicios",
    btn_add_exercise: "+ Añadir ejerc.",
    ed_sets: "Series",
    ed_wu: "Cal.",
    ed_reps: "Reps",
    ed_sec: "Seg",
    ed_wt: "Peso",
    ed_rest: "Desc. (s)",
    ed_bw: "PC",
    ed_2arms: "2 brazos",
    ed_timed: "Tiempo",
    ed_ss: "SS",
    ex_short: "ej.",
    sets_short: "series",
    link_support: "Soporte y configuración",
    link_privacy: "Política de privacidad",
    link_terms: "Términos y aviso legal",
    footer_disclaimer: "Sin afiliación con Garmin Ltd. Garmin®, Connect IQ™ y fēnix® son marcas de Garmin Ltd. El seguimiento deportivo es solo informativo y no constituye consejo médico.",
    fmt_summary: "Sintaxis de texto admitida (analizador local, sin IA)",
    fmt_sets: "series×reps",
    fmt_rest: "rest 90s",
    fmt_ss: "superserie",
    fmt_timed: "tiempo",
    fmt_bw: "bw",
    fmt_warmup: "Warmup 10 min",
    fmt_sample_ru: "Ejemplo RU",
    fmt_sample_en: "Ejemplo EN",
    fmt_full_guide: "Guía completa →",
    toast_json_dl: "✓ JSON descargado",
    toast_link_copied: "✓ Enlace copiado",
    toast_imported: "✓ Importado:",
    toast_loaded_n: "✓ Rutinas cargadas:",
    toast_enter_code: "Introduce el código de 6 caracteres de tu reloj Garmin",
    toast_pair_fail: "Error al vincular:",
    toast_sync_fail: "Error al sincronizar:",
    toast_share_fail: "Error al compartir:",
    modal_catalog: "Biblioteca de ejercicios",
    search_placeholder: "Buscar ejercicios...",
    custom_ex_placeholder: "Nombre del ejercicio propio...",
    btn_create_add: "+ Añadir propio",
    modal_import: "Importar rutina",
    import_hint: "Pega desde Notas, Telegram, Strong, Hevy o ChatGPT (ej. Press banca 4x10 60kg, A1. Elevaciones 3x15 8kg, Plancha 3x60s):",
    btn_import_text: "Importar texto",
    btn_import_file: "Subir .FIT / .JSON",
    garmin_bm_title: "Exportar desde Garmin Connect Web (sin contraseñas):",
    garmin_bm_desc: "Abre tu rutina en connect.garmin.com, copia la lista de ejercicios y pégala arriba — o sube cualquier archivo .FIT descargado."
  },
  fr: {
    tagline: "Web Companion · Synchro Garmin sans installation",
    sync_heading: "Appairer et synchroniser la montre Garmin",
    sync_desc: "Sur votre montre Garmin maintenez UP (MENU, 1 s) → Appairer montre, scannez le QR ou saisissez le code à 6 caractères une fois — puis appuyez sur Synchro plan à tout moment.",
    btn_pair_watch: "Appairer montre",
    btn_publish: "Envoyer les plans",
    btn_watch_logs: "Historique montre",
    btn_share_plan: "Partager le lien",
    btn_import: "Importer Texte / .FIT / JSON",
    btn_export: "Télécharger JSON",
    pro_title: "Strength HUD Montre — Lifetime Pro",
    pro_desc: "Débloquez les séances personnalisées illimitées et la synchro cloud à vie pour votre montre appairée (companions 100 % gratuits).",
    pro_cta: "Débloquer Lifetime Pro",
    logs_heading: "Historique des séances",
    logs_empty: "Aucun historique cloud reçu pour le moment. Terminez une séance sur votre montre !",
    btn_export_csv: "CSV",
    push_ok: "✓ Plans enregistrés pour votre montre ! Sur la montre appuyez sur MENU → Synchro plan.",
    push_need_pair: "Appairez d'abord votre montre ci-dessus (MENU → Appairer montre sur la montre).",
    share_ok: "✓ Lien de partage prêt — envoyez-le à un ami ou coach :",
    btn_copy: "Copier",
    share_link_label: "Lien de partage :",
    workouts_heading: "Mes séances",
    btn_new_workout: "+ Nouvelle",
    editor_heading: "Éditeur de séance",
    btn_duplicate: "Dupliquer",
    btn_delete: "Supprimer",
    field_title: "Titre",
    field_warmup: "Échauff. (min)",
    field_transition: "Transition (sec)",
    field_cooldown: "Retour calme (min)",
    exercises_heading: "Exercices",
    btn_add_exercise: "+ Ajouter exercice",
    ed_sets: "Séries",
    ed_wu: "Éch.",
    ed_reps: "Reps",
    ed_sec: "Sec",
    ed_wt: "Charge",
    ed_rest: "Repos (s)",
    ed_bw: "PDC",
    ed_2arms: "2 bras",
    ed_timed: "Chrono",
    ed_ss: "SS",
    ex_short: "ex.",
    sets_short: "séries",
    link_support: "Aide & Configuration",
    link_privacy: "Confidentialité",
    link_terms: "Conditions & Mentions",
    footer_disclaimer: "Non affilié à Garmin Ltd. Garmin®, Connect IQ™ et fēnix® sont des marques de Garmin Ltd. Le suivi sportif est purement informatif et ne remplace pas un avis médical.",
    fmt_summary: "Syntaxe texte prise en charge (analyseur local, sans IA)",
    fmt_sets: "séries×reps",
    fmt_rest: "rest 90s",
    fmt_ss: "superset",
    fmt_timed: "chrono",
    fmt_bw: "bw",
    fmt_warmup: "Warmup 10 min",
    fmt_sample_ru: "Exemple RU",
    fmt_sample_en: "Exemple EN",
    fmt_full_guide: "Guide complet →",
    toast_json_dl: "✓ JSON téléchargé",
    toast_link_copied: "✓ Lien copié",
    toast_imported: "✓ Importé :",
    toast_loaded_n: "✓ Séances chargées :",
    toast_enter_code: "Saisissez le code à 6 caractères de votre montre Garmin",
    toast_pair_fail: "Échec de l'appairage :",
    toast_sync_fail: "Échec de la synchro :",
    toast_share_fail: "Échec du partage :",
    modal_catalog: "Bibliothèque d'exercices",
    search_placeholder: "Rechercher un exercice...",
    custom_ex_placeholder: "Nom de l'exercice perso...",
    btn_create_add: "+ Ajouter perso",
    modal_import: "Importer une séance",
    import_hint: "Collez depuis Notes, Telegram, Strong, Hevy ou ChatGPT (ex. Développé couché 4x10 60kg, A1. Élévations 3x15 8kg, Planche 3x60s) :",
    btn_import_text: "Importer le texte",
    btn_import_file: "Charger .FIT / .JSON",
    garmin_bm_title: "Exporter depuis Garmin Connect Web (sans mot de passe) :",
    garmin_bm_desc: "Ouvrez votre séance sur connect.garmin.com, copiez la liste des exercices et collez-la ci-dessus — ou importez un fichier .FIT."
  },
  ru: {
    tagline: "Веб-компаньон · Синхронизация Garmin без установки",
    sync_heading: "Привязка и синхронизация часов",
    sync_desc: "На часах Garmin зажмите UP (кнопка MENU, 1 сек) → Привязать часы, отсканируйте QR-код или введите 6 знаков 1 раз — дальше просто жмите «Синхр. план» на часах.",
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
    logs_empty: "Логи с часов ещё не приходили. Завершите тренировку на часах!",
    btn_export_csv: "CSV",
    push_ok: "✓ Планы отправлены на ваши часы! На часах нажмите MENU → Синхр. план.",
    push_need_pair: "Сначала привяжите часы выше (на часах MENU → Привязать часы).",
    share_ok: "✓ Ссылка для обмена готова — отправьте другу или тренеру:",
    btn_copy: "Копировать",
    share_link_label: "Ссылка для обмена:",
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
    ed_sets: "Сеты",
    ed_wu: "Разм.",
    ed_reps: "Повт.",
    ed_sec: "Сек",
    ed_wt: "Вес",
    ed_rest: "Отдых (с)",
    ed_bw: "Собств.",
    ed_2arms: "2 руки",
    ed_timed: "Таймер",
    ed_ss: "СС",
    ex_short: "упр.",
    sets_short: "сетов",
    link_support: "Помощь и настройка",
    link_privacy: "Политика конфиденциальности",
    link_terms: "Условия и дисклеймер",
    footer_disclaimer: "Независимое приложение, не связанное с Garmin Ltd. Garmin®, Connect IQ™ и fēnix® — товарные знаки Garmin Ltd. Тренировочные данные носят информационный характер и не являются медицинской рекомендацией.",
    fmt_summary: "Поддерживаемый формат текста (локальный парсер, без ИИ)",
    fmt_sets: "сеты×повт.",
    fmt_rest: "отдых 90с",
    fmt_ss: "суперсет",
    fmt_timed: "таймер",
    fmt_bw: "собств.",
    fmt_warmup: "Разминка 10 мин",
    fmt_sample_ru: "Пример RU",
    fmt_sample_en: "Пример EN",
    fmt_full_guide: "Полная инструкция →",
    toast_json_dl: "✓ JSON скачан",
    toast_link_copied: "✓ Ссылка скопирована",
    toast_imported: "✓ Импортировано:",
    toast_loaded_n: "✓ Загружено тренировок:",
    toast_enter_code: "Введите 6-значный код с экрана часов Garmin",
    toast_pair_fail: "Ошибка привязки:",
    toast_sync_fail: "Ошибка синхронизации:",
    toast_share_fail: "Ошибка создания ссылки:",
    modal_catalog: "Каталог упражнений",
    search_placeholder: "Поиск упражнений...",
    custom_ex_placeholder: "Название своего упражнения...",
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
    sync_desc: "Na zegarku Garmin przytrzymaj UP (MENU, 1 s) → Paruj zegarek, zeskanuj kod QR lub wpisz 6 znaków raz — potem klikaj Synchr. plan na zegarku.",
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
    logs_empty: "Brak jeszcze treningów w chmurze. Ukończ trening na zegarku!",
    btn_export_csv: "CSV",
    push_ok: "✓ Plany wysłane na Twój zegarek! Naciśnij na zegarku MENU → Synchr. plan.",
    push_need_pair: "Najpierw sparuj zegarek powyżej (MENU → Paruj zegarek).",
    share_ok: "✓ Link gotowy — wyślij znajomemu lub trenerowi:",
    btn_copy: "Kopiuj",
    share_link_label: "Link udostępniania:",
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
    ed_sets: "Serie",
    ed_wu: "Rozgr.",
    ed_reps: "Powt.",
    ed_sec: "Sek",
    ed_wt: "Ciężar",
    ed_rest: "Przerwa (s)",
    ed_bw: "Własny",
    ed_2arms: "2 ręce",
    ed_timed: "Na czas",
    ed_ss: "SS",
    ex_short: "ćw.",
    sets_short: "serii",
    link_support: "Pomoc i konfiguracja",
    link_privacy: "Polityka prywatności",
    link_terms: "Regulamin i zastrzeżenia",
    footer_disclaimer: "Niezależna aplikacja, niepowiązana z Garmin Ltd. Garmin®, Connect IQ™ i fēnix® są znakami towarowymi Garmin Ltd. Śledzenie treningu ma charakter wyłącznie informacyjny i nie jest poradą medyczną.",
    fmt_summary: "Obsługiwana składnia tekstu (lokalny parser, bez AI)",
    fmt_sets: "serie×powt.",
    fmt_rest: "rest 90s",
    fmt_ss: "superseria",
    fmt_timed: "na czas",
    fmt_bw: "bw",
    fmt_warmup: "Rozgrzewka 10 min",
    fmt_sample_ru: "Przykład RU",
    fmt_sample_en: "Przykład EN",
    fmt_full_guide: "Pełna instrukcja →",
    toast_json_dl: "✓ Pobrano JSON",
    toast_link_copied: "✓ Skopiowano link",
    toast_imported: "✓ Zaimportowano:",
    toast_loaded_n: "✓ Wczytano treningi:",
    toast_enter_code: "Wpisz 6-znakowy kod z ekranu zegarka Garmin",
    toast_pair_fail: "Błąd parowania:",
    toast_sync_fail: "Błąd synchronizacji:",
    toast_share_fail: "Błąd udostępniania:",
    modal_catalog: "Katalog ćwiczeń",
    search_placeholder: "Szukaj ćwiczeń...",
    custom_ex_placeholder: "Nazwa własnego ćwiczenia...",
    btn_create_add: "+ Dodaj własne",
    modal_import: "Import treningu",
    import_hint: "Wklej plan z Notatek, Telegrama, Strong, Hevy lub ChatGPT (np. Wyciskanie 4x10 60kg, Deska 3x60s):",
    btn_import_text: "Importuj tekst",
    btn_import_file: "Wczytaj .FIT / .JSON",
    garmin_bm_title: "Przeniesienie z Garmin Connect Web (bez haseł):",
    garmin_bm_desc: "Otwórz trening na connect.garmin.com, skopiuj listę ćwiczeń i wklej powyżej — lub wgraj plik .FIT."
  }
};

function detectDefaultLang() {
  const nav = String(navigator.language || "en").slice(0, 2).toLowerCase();
  return SUPPORTED_LANGS.includes(nav) ? nav : "en";
}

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
      if (Array.isArray(parsed.workouts)) {
        return {
          lang: SUPPORTED_LANGS.includes(parsed.lang) ? parsed.lang : detectDefaultLang(),
          unit: parsed.unit || "kg",
          goal: ["fat_loss", "hypertrophy", "maintenance", "off"].includes(parsed.goal) ? parsed.goal : "fat_loss",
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
  return { lang: detectDefaultLang(), unit: "kg", goal: "fat_loss", code: "", editToken: "", workouts: defaultWorkouts() };
}

let autoSyncTimer = null;

function saveState(skipAutoSync = false) {
  localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  updateByteBudget();
  if (!skipAutoSync && state.workspaceId && state.workspaceToken && state.workouts.length > 0) {
    clearTimeout(autoSyncTimer);
    autoSyncTimer = setTimeout(() => {
      pushPlansToPairedWorkspace().catch(() => {});
    }, 2500);
  }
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
    goal: state.goal || "fat_loss",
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
  document.documentElement.lang = state.lang;
  document.querySelectorAll("[data-i18n]").forEach((el) => {
    const key = el.getAttribute("data-i18n");
    if (dict[key]) el.textContent = dict[key];
  });
  document.querySelectorAll("[data-i18n-placeholder]").forEach((el) => {
    const key = el.getAttribute("data-i18n-placeholder");
    if (dict[key]) el.placeholder = dict[key];
  });
  const langSel = document.getElementById("langSelect");
  if (langSel) langSel.value = state.lang;
  renderGoalControl();
  document.querySelectorAll("#unitSwitch button").forEach((b) => {
    b.classList.toggle("active", b.dataset.unit === state.unit);
  });
}

const GOAL_I18N = {
  en: { label: "Adaptive Coach:", fat_loss: "Fat Loss & Fit (Joint-Safe)", hypertrophy: "Strength & Mass", maintenance: "Maintenance (Hold)", off: "Off (Manual)" },
  de: { label: "Adaptiver Coach:", fat_loss: "Fettabbau & Form (Gelenkschonend)", hypertrophy: "Kraft & Masse", maintenance: "Erhaltung", off: "Aus (Manuell)" },
  es: { label: "Entrenador adapt.:", fat_loss: "Quema grasa y Forma (Articulaciones)", hypertrophy: "Fuerza y Masa", maintenance: "Mantenimiento", off: "Desactivado" },
  fr: { label: "Coach adaptatif :", fat_loss: "Perte gras & Forme (Articulations)", hypertrophy: "Force & Masse", maintenance: "Maintien", off: "Désactivé" },
  pl: { label: "Trener adapt.:", fat_loss: "Redukcja i Forma (Ochrona stawów)", hypertrophy: "Siła i Masa", maintenance: "Utrzymanie", off: "Wyłączony" },
  ru: { label: "Адапт. тренер:", fat_loss: "Сброс веса и Форма (беречь суставы)", hypertrophy: "Сила и Масса", maintenance: "Поддержка", off: "Выкл (вручную)" }
};

function renderGoalControl() {
  const g = GOAL_I18N[state.lang] || GOAL_I18N.en;
  const lbl = document.getElementById("goalLabel");
  if (lbl) lbl.textContent = g.label;
  const sel = document.getElementById("goalSelect");
  if (sel) {
    for (const opt of sel.options) {
      if (g[opt.value]) opt.textContent = g[opt.value];
    }
    sel.value = state.goal || "fat_loss";
  }
}

document.getElementById("goalSelect")?.addEventListener("change", (e) => {
  state.goal = e.target.value;
  saveState();
});

function renderWorkoutsList() {
  const list = document.getElementById("workoutsList");
  const dict = I18N[state.lang] || I18N.en;
  list.innerHTML = "";
  if (state.workouts.length === 0) {
    const emptyMsg = {
      en: "No workouts yet. Click «+ New» or «Import Text / .FIT / JSON».",
      de: "Noch keine Trainings. Klicke auf «+ Neu» oder «Importieren».",
      es: "Sin rutinas aún. Pulsa «+ Nueva» o «Importar».",
      fr: "Aucune séance. Cliquez sur «+ Nouvelle» ou «Importer».",
      pl: "Brak treningów. Kliknij «+ Nowy» lub «Import tekstu / .FIT / JSON».",
      ru: "Тренировок нет. Нажмите «+ Новая» или «Импорт текста / .FIT / JSON»."
    }[state.lang] || "No workouts yet.";
    list.innerHTML = `<div class="muted" style="padding:12px 4px;font-size:13px;">${escapeHtml(emptyMsg)}</div>`;
    return;
  }
  state.workouts.forEach((w, idx) => {
    const el = document.createElement("div");
    el.className = `workout-item${idx === activeIdx ? " active" : ""}`;
    el.innerHTML = `
      <div class="w-title">${escapeHtml(w.title)}</div>
      <div class="w-meta">${w.exercises.length} ${escapeHtml(dict.ex_short)}${(w.warmupSec || w.cooldownSec) ? ` · ${Math.floor((w.warmupSec || 0) / 60)}m + ${Math.floor((w.cooldownSec || 0) / 60)}m` : ""}</div>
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
  const dict = I18N[state.lang] || I18N.en;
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
    // Self-heal exercise name if missing (e.g. from catalog-only JSON bundles)
    if (!ex.name || !String(ex.name).trim()) {
      const catMatch = WEB_CATALOG.find((c) => c.id === ex.id);
      ex.name = catMatch ? localizedCatName(catMatch) : (ex.id || "Exercise");
    }
    const card = document.createElement("div");
    card.className = "ex-card";
    const unitLbl = state.unit;
    const goalLabel = ex.timed ? dict.ed_sec : dict.ed_reps;
    const goalVal = ex.timed ? (ex.targetSec || 45) : ex.reps;

    const muscles = getExerciseMuscles(ex.id, ex.group);
    const mediaUrl = exerciseMediaUrl(ex.id);
    const fallbackMiniSvg = renderMuscleMapSvg({ ...muscles, lang: state.lang, showLabels: false, compact: true });
    const thumbInner = mediaUrl
      ? `<img src="${mediaUrl}" alt="" loading="lazy" onerror="const p=this.parentNode;if(p){p.innerHTML=p.dataset.fallback||'';}" />`
      : fallbackMiniSvg;

    card.innerHTML = `
      <div class="ex-top">
        <div class="ex-top-left">
          <button type="button" class="ex-thumb-btn" title="Preview" data-fallback="${escapeHtml(fallbackMiniSvg)}">${thumbInner}</button>
          <input type="text" class="ex-name" value="${escapeHtml(ex.name)}" maxlength="26" />
          <button type="button" class="ex-muscle-mini-btn" title="Target Muscles">${fallbackMiniSvg}</button>
        </div>
        <div class="row-gap">
          <button class="btn-mini ex-up" ${i === 0 ? "disabled" : ""}>↑</button>
          <button class="btn-mini ex-dn" ${i === w.exercises.length - 1 ? "disabled" : ""}>↓</button>
          <button class="btn-mini danger ex-del">✕</button>
        </div>
      </div>
      <div class="ex-nums">
        <label>${escapeHtml(dict.ed_sets)}<input type="number" class="ex-sets" min="1" max="20" value="${ex.sets}" /></label>
        <label>${escapeHtml(dict.ed_wu)}<input type="number" class="ex-wu" min="0" max="5" value="${ex.warmupSets || 0}" /></label>
        <label>${escapeHtml(goalLabel)}<input type="number" class="ex-goal" min="1" max="600" value="${goalVal}" /></label>
        <label>${escapeHtml(dict.ed_wt)} (${unitLbl})<input type="number" class="ex-wt" min="0" max="500" step="0.5" value="${ex.bw ? 0 : kgToDisp(ex.weight || 0)}" ${ex.bw ? "disabled" : ""} /></label>
        <label>${escapeHtml(dict.ed_rest)}<input type="number" class="ex-rest" min="0" max="600" step="15" value="${ex.restSec}" /></label>
      </div>
      <div class="ex-flags">
        <label><input type="checkbox" class="ex-bw" ${ex.bw ? "checked" : ""} /> ${escapeHtml(dict.ed_bw)}</label>
        <label><input type="checkbox" class="ex-uni" ${ex.uni ? "checked" : ""} /> ${escapeHtml(dict.ed_2arms)}</label>
        <label><input type="checkbox" class="ex-timed" ${ex.timed ? "checked" : ""} /> ${escapeHtml(dict.ed_timed)}</label>
        <label>${escapeHtml(dict.ed_ss)}
          <select class="ex-ss">
            <option value="" ${!ex.ss ? "selected" : ""}>-</option>
            <option value="A" ${ex.ss === "A" ? "selected" : ""}>A</option>
            <option value="B" ${ex.ss === "B" ? "selected" : ""}>B</option>
            <option value="C" ${ex.ss === "C" ? "selected" : ""}>C</option>
          </select>
        </label>
      </div>
    `;

    card.querySelector(".ex-thumb-btn").addEventListener("click", () => openExercisePreview(ex, false));
    card.querySelector(".ex-muscle-mini-btn").addEventListener("click", () => openExercisePreview(ex, false));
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

function addCatalogExerciseToWorkout(c) {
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
}

function openExercisePreview(item, showAddButton = false) {
  const modal = document.getElementById("exercisePreviewModal");
  const pText = PREVIEW_I18N[state.lang] || PREVIEW_I18N.en;
  const catMatch = WEB_CATALOG.find((c) => c.id === item.id);
  const title = catMatch ? localizedCatName(catMatch) : (item.name || item.id);
  const group = catMatch ? catMatch.group : (item.group || "Gym");
  const muscles = getExerciseMuscles(item.id, group);
  const mediaUrl = exerciseMediaUrl(item.id);

  previewCatalogItem = showAddButton ? (catMatch || item) : null;
  document.getElementById("previewExTitle").textContent = title;
  document.getElementById("previewExMeta").textContent = localizedGroup(group);
  document.getElementById("previewAnimLabel").textContent = pText.anim;
  document.getElementById("previewMuscleLabel").textContent = pText.muscles;
  document.getElementById("btnPreviewDone").textContent = pText.close;

  const animBox = document.getElementById("previewAnimBox");
  if (mediaUrl) {
    animBox.innerHTML = `<img src="${mediaUrl}" alt="${escapeHtml(title)}" onerror="this.parentNode.innerHTML='<span class=muted>${escapeHtml(pText.noAnim)}</span>'" />`;
  } else {
    animBox.innerHTML = `<span class="muted">${escapeHtml(pText.noAnim)}</span>`;
  }

  document.getElementById("previewMuscleBox").innerHTML = renderMuscleMapSvg({ ...muscles, lang: state.lang, showLabels: true, compact: false });
  document.getElementById("previewMuscleChips").innerHTML = renderMuscleChipsHtml({ ...muscles, lang: state.lang });

  const addBtn = document.getElementById("btnPreviewAdd");
  addBtn.textContent = pText.add;
  addBtn.classList.toggle("hidden", !showAddButton);

  if (!modal.open) modal.showModal();
}

function renderCatalogGroups() {
  const wrap = document.getElementById("catalogGroups");
  if (!wrap) return;
  wrap.innerHTML = "";
  GROUP_LIST.forEach((grp) => {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = `group-chip${selectedCatalogGroup === grp ? " active" : ""}`;
    btn.textContent = localizedGroup(grp);
    btn.addEventListener("click", () => {
      selectedCatalogGroup = grp;
      renderCatalogGroups();
      renderCatalog(document.getElementById("catalogSearch").value);
    });
    wrap.appendChild(btn);
  });
}

function renderCatalog(filterText = "") {
  const grid = document.getElementById("catalogGrid");
  grid.innerHTML = "";
  const q = filterText.trim().toLowerCase();
  WEB_CATALOG.filter((c) => {
    if (selectedCatalogGroup !== "All" && c.group !== selectedCatalogGroup) return false;
    if (!q) return true;
    return (
      c.name.toLowerCase().includes(q) ||
      localizedCatName(c).toLowerCase().includes(q) ||
      c.group.toLowerCase().includes(q) ||
      localizedGroup(c.group).toLowerCase().includes(q)
    );
  }).forEach((c) => {
    const muscles = getExerciseMuscles(c.id, c.group);
    const miniMap = renderMuscleMapSvg({ ...muscles, lang: state.lang, showLabels: false, compact: true });
    const mediaUrl = exerciseMediaUrl(c.id);
    const tags = [
      c.bw ? '<span class="cat-tag bw">BW</span>' : "",
      c.uni ? '<span class="cat-tag">1-ARM</span>' : "",
      c.timed ? `<span class="cat-tag timed">${c.targetSec || 45}s</span>` : ""
    ].join("");

    const row = document.createElement("div");
    row.className = "cat-card";
    row.innerHTML = `
      <button type="button" class="cat-main">
        <div class="cat-thumb" data-fallback="${escapeHtml(miniMap)}">
          <img src="${mediaUrl}" alt="" loading="lazy" onerror="const p=this.parentNode;if(p){p.innerHTML=p.dataset.fallback||'';}" />
        </div>
        <div class="cat-info">
          <strong>${escapeHtml(localizedCatName(c))}</strong>
          <small>${escapeHtml(localizedGroup(c.group))}${tags}</small>
        </div>
        <div class="cat-muscle">${miniMap}</div>
      </button>
      <button type="button" class="cat-preview-btn" title="Preview">ℹ</button>
    `;
    row.querySelector(".cat-main").addEventListener("click", () => addCatalogExerciseToWorkout(c));
    row.querySelector(".cat-preview-btn").addEventListener("click", (e) => {
      e.stopPropagation();
      openExercisePreview(c, true);
    });
    grid.appendChild(row);
  });
}

function renderAll() {
  applyI18n();
  renderWorkoutsList();
  renderEditor();
  updateByteBudget();
  renderPairStatus();
}

function showPushConfirm(message, shareUrl = "") {
  const box = document.getElementById("pushConfirmBox");
  const txt = document.getElementById("pushConfirmText");
  const shareRow = document.getElementById("shareInlineRow");
  const anchor = document.getElementById("shareLinkAnchor");
  box.classList.remove("hidden", "pulse");
  void box.offsetWidth;
  box.classList.add("pulse");
  txt.textContent = message;
  if (shareUrl) {
    shareRow.classList.remove("hidden");
    anchor.href = shareUrl;
    anchor.textContent = shareUrl;
  } else {
    shareRow.classList.add("hidden");
  }
}

function escapeHtml(s) {
  return String(s || "").replace(/[&<>"']/g, (ch) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[ch]));
}

// --- Event Wiring ---

function applyLangControl() {
  const sel = document.getElementById("langSelect");
  if (sel) sel.value = state.lang;
}

document.getElementById("langSelect")?.addEventListener("change", (e) => {
  state.lang = e.target.value;
  saveState();
  renderAll();
  renderPairStatus();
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
  if (state.workouts.length === 0) return;
  state.workouts.splice(activeIdx, 1);
  activeIdx = Math.max(0, Math.min(activeIdx, state.workouts.length - 1));
  saveState();
  renderAll();
});

// Catalog Modal
const catalogModal = document.getElementById("catalogModal");
document.getElementById("btnAddEx").addEventListener("click", () => {
  document.getElementById("catalogSearch").value = "";
  selectedCatalogGroup = "All";
  renderCatalogGroups();
  renderCatalog("");
  catalogModal.showModal();
});
document.getElementById("btnCloseCatalog").addEventListener("click", () => catalogModal.close());
document.getElementById("catalogSearch").addEventListener("input", (e) => renderCatalog(e.target.value));

// Exercise Preview Modal
const previewModal = document.getElementById("exercisePreviewModal");
document.getElementById("btnClosePreview")?.addEventListener("click", () => previewModal.close());
document.getElementById("btnPreviewDone")?.addEventListener("click", () => previewModal.close());
document.getElementById("btnPreviewAdd")?.addEventListener("click", () => {
  if (previewCatalogItem) {
    addCatalogExerciseToWorkout(previewCatalogItem);
  }
  previewModal.close();
});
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

document.getElementById("btnSampleRu")?.addEventListener("click", () => {
  document.getElementById("importTextArea").value = [
    "День 1: Спина и Руки",
    "Разминка 10 мин",
    "Тяга верхнего блока 4x15 50кг отдых 90с",
    "Тяга нижнего блока 3x15 45кг отдых 90с",
    "A1. Штанга на бицепс 4x15 20кг",
    "A2. Трицепс в блоке 4x20 20кг",
    "Планка 3x60с",
    "Заминка 15 мин"
  ].join("\n");
});

document.getElementById("btnSampleEn")?.addEventListener("click", () => {
  document.getElementById("importTextArea").value = [
    "Upper Power",
    "Warmup 10 min",
    "Bench Press 4x10 60kg rest 120s",
    "Lat Pulldown 4x12 50kg",
    "A1. Lateral Raise 3x15 8kg",
    "A2. Triceps Pushdown 3x15 25kg",
    "Plank Hold 3x60s",
    "Cooldown 10 min"
  ].join("\n");
});

document.getElementById("btnParseText").addEventListener("click", () => {
  try {
    const plan = parseTextWorkout(document.getElementById("importTextArea").value);
    state.workouts.push(plan);
    activeIdx = state.workouts.length - 1;
    saveState();
    importModal.close();
    renderAll();
    showToast(`✓ ${plan.title}`, "success");
  } catch (err) {
    importErr.textContent = err.message;
    importErr.classList.remove("hidden");
    showToast(err.message, "error");
  }
});

function hydrateWorkouts(workouts, catalog) {
  const byId = new Map();
  if (Array.isArray(catalog)) {
    catalog.forEach((c) => {
      if (c && c.id && c.name) byId.set(c.id, c);
    });
  }
  return workouts.map((w) => ({
    ...w,
    exercises: (Array.isArray(w.exercises) ? w.exercises : []).map((ex) => {
      const cat = byId.get(ex.id) || WEB_CATALOG.find((c) => c.id === ex.id);
      return {
        ...ex,
        name: ex.name || (cat ? cat.name : ex.id || "Exercise"),
        reps: ex.reps ?? ex.targetReps ?? 12,
        bw: Boolean(ex.bw ?? ex.bodyweight ?? cat?.bw),
        uni: Boolean(ex.uni ?? ex.unilateral ?? cat?.uni)
      };
    })
  }));
}

document.getElementById("importFileInput").addEventListener("change", async (e) => {
  const file = e.target.files?.[0];
  if (!file) return;
  try {
    let importedLabel = "";
    if (file.name.toLowerCase().endsWith(".fit")) {
      const buf = new Uint8Array(await file.arrayBuffer());
      const plan = parseFitWorkoutBytes(buf);
      state.workouts.push(plan);
      activeIdx = state.workouts.length - 1;
      importedLabel = plan.title;
    } else {
      const text = await file.text();
      const parsed = JSON.parse(text);
      const rawList = Array.isArray(parsed.workouts) ? parsed.workouts : [];
      if (rawList.length === 0) throw new Error("No workouts[] found in JSON");
      if (["fat_loss", "hypertrophy", "maintenance", "off"].includes(parsed.goal)) {
        state.goal = parsed.goal;
      }
      const list = hydrateWorkouts(rawList, parsed.catalog);
      state.workouts.push(...list);
      activeIdx = state.workouts.length - 1;
      importedLabel = `${list.length} workout(s)`;
    }
    saveState();
    importModal.close();
    renderAll();
    showToast(`${(I18N[state.lang] || I18N.en).toast_imported} ${importedLabel}`, "success");
  } catch (err) {
    importErr.textContent = err.message;
    importErr.classList.remove("hidden");
    showToast(err.message, "error");
  }
  e.target.value = "";
});

// Download JSON
document.getElementById("btnExportJson").addEventListener("click", () => {
  const btn = document.getElementById("btnExportJson");
  const blob = new Blob([JSON.stringify(buildPayload(), null, 2)], { type: "application/json" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = "strength-hud-schedule.json";
  a.click();
  flashButton(btn);
  showToast((I18N[state.lang] || I18N.en).toast_json_dl, "info");
});

// Toast & button feedback helpers
function showToast(message, variant = "success") {
  const container = document.getElementById("toastContainer");
  if (!container || !message) return;
  const el = document.createElement("div");
  el.className = `toast ${variant}`;
  el.textContent = message;
  container.appendChild(el);
  setTimeout(() => {
    el.classList.add("leaving");
    setTimeout(() => el.remove(), 260);
  }, 3000);
}

function flashButton(btn, tempText = null) {
  if (!btn) return;
  btn.classList.remove("is-flash");
  void btn.offsetWidth;
  btn.classList.add("is-flash");
  const orig = btn.textContent;
  if (tempText) btn.textContent = tempText;
  setTimeout(() => {
    btn.classList.remove("is-flash");
    if (tempText) btn.textContent = orig;
  }, 1200);
}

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
  const pairRow = document.getElementById("pairRowBox");
  const statusBox = document.getElementById("pairStatusBox");
  const statusText = document.getElementById("pairStatusText");
  const logsBtn = document.getElementById("btnLoadLogs");
  const proBox = document.getElementById("proUnlockBox");
  const proLink = document.getElementById("proCheckoutLink");

  if (state.watchId && state.workspaceId) {
    pairRow?.classList.add("hidden");
    statusBox.classList.remove("hidden");
    const shortId = `${state.watchId.slice(0, 6)}…${state.watchId.slice(-4)}`;
    const lbl = {
      en: state.isPro ? `✓ Paired Watch ${shortId} · PRO Lifetime` : `✓ Paired Watch ${shortId} · Trial (3 custom runs)`,
      de: state.isPro ? `✓ Uhr gekoppelt (${shortId}) · PRO Lebenslang` : `✓ Uhr gekoppelt (${shortId}) · Test (3 eigene Starts)`,
      es: state.isPro ? `✓ Reloj vinculado (${shortId}) · PRO De por vida` : `✓ Reloj vinculado (${shortId}) · Prueba (3 usos propios)`,
      fr: state.isPro ? `✓ Montre appairée (${shortId}) · PRO À vie` : `✓ Montre appairée (${shortId}) · Essai (3 séances perso)`,
      ru: state.isPro ? `✓ Часы привязаны (${shortId}) · PRO Навсегда` : `✓ Часы привязаны (${shortId}) · Триал (3 кастомных запуска)`,
      pl: state.isPro ? `✓ Zegarek sparowany (${shortId}) · PRO Na zawsze` : `✓ Zegarek sparowany (${shortId}) · Trial (3 własne sesje)`
    }[state.lang] || `✓ Paired Watch ${shortId}`;
    if (statusText) statusText.textContent = lbl;
    logsBtn.classList.remove("hidden");
    if (!state.isPro && cachedCheckoutUrl) {
      proBox.classList.remove("hidden");
      const sep = cachedCheckoutUrl.includes("?") ? "&" : "?";
      proLink.href = `${cachedCheckoutUrl}${sep}checkout[custom][watchId]=${encodeURIComponent(state.watchId)}`;
    } else {
      proBox.classList.add("hidden");
    }
  } else {
    pairRow?.classList.remove("hidden");
    statusBox.classList.add("hidden");
    logsBtn.classList.add("hidden");
    proBox.classList.add("hidden");
  }
}

document.getElementById("btnRepairWatch")?.addEventListener("click", () => {
  const pairRow = document.getElementById("pairRowBox");
  pairRow?.classList.toggle("hidden");
  if (pairRow && !pairRow.classList.contains("hidden")) {
    document.getElementById("pairCodeInput")?.focus();
  }
});

// Close the overflow "⋯" menu whenever one of its actions is clicked
document.querySelectorAll("#moreActionsMenu .menu-item").forEach((el) => {
  el.addEventListener("click", () => {
    document.getElementById("moreActionsMenu")?.removeAttribute("open");
  });
});

async function claimPairCode(rawCode) {
  const cleanCode = String(rawCode || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
  if (cleanCode.length < 6) {
    showToast((I18N[state.lang] || I18N.en).toast_enter_code, "error");
    return;
  }
  const btn = document.getElementById("btnClaimPair");
  btn.disabled = true;
  btn.classList.add("is-loading");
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
    saveState(true);
    renderPairStatus();
    // Pull existing saved plans from the server first so pairing on a new device restores instead of overwriting
    let restoredFromCloud = false;
    try {
      const pullRes = await fetch(`/v1/workspace/${encodeURIComponent(state.workspaceId)}/plans`, {
        headers: { "X-Edit-Token": state.workspaceToken }
      });
      if (pullRes.ok) {
        const pulled = await pullRes.json();
        if (pulled?.bundle?.workouts?.length > 0) {
          if (["fat_loss", "hypertrophy", "maintenance", "off"].includes(pulled.bundle.goal)) {
            state.goal = pulled.bundle.goal;
          }
          state.workouts = hydrateWorkouts(pulled.bundle.workouts, pulled.bundle.catalog);
          activeIdx = 0;
          saveState(true);
          renderAll();
          restoredFromCloud = true;
        }
      }
    } catch {}
    if (!restoredFromCloud) {
      await pushPlansToPairedWorkspace();
    }
    const dict = I18N[state.lang] || I18N.en;
    const okMsg = restoredFromCloud
      ? `${dict.toast_loaded_n} ${state.workouts.length}`
      : dict.push_ok;
    showPushConfirm(okMsg);
    flashButton(btn);
    showToast(okMsg, "success");
  } catch (err) {
    showToast(`${(I18N[state.lang] || I18N.en).toast_pair_fail} ${err.message}`, "error");
  } finally {
    btn.classList.remove("is-loading");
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
    const dict = I18N[state.lang] || I18N.en;
    box.classList.remove("hidden");
    list.innerHTML = "";
    if (cachedLogs.length === 0) {
      list.innerHTML = `<div class="muted">${escapeHtml(dict.logs_empty)}</div>`;
      return;
    }
    cachedLogs.forEach((log) => {
      const row = document.createElement("div");
      row.className = "log-row";
      const vol = state.unit === "lb" ? `${Math.round((log.totalVolKg || 0) * KG_TO_LB)} lb` : `${Math.round(log.totalVolKg || 0)} kg`;
      const bio = log.biometrics;
      let bioTag = "";
      if (log.deload) {
        bioTag = " · LIGHT -10%";
      } else if (bio && typeof bio === "object") {
        const parts = [];
        if (typeof bio.bb === "number" && bio.bb >= 0) parts.push(`BB ${bio.bb}`);
        if (typeof bio.recH === "number" && bio.recH > 0) parts.push(`${bio.recH}h`);
        if (parts.length > 0) bioTag = ` · ${parts.join("/")}`;
      }
      row.innerHTML = `<strong>${escapeHtml(log.title || log.planId)}</strong><span>${log.totalSets || 0} ${escapeHtml(dict.sets_short)} · ${vol}${escapeHtml(bioTag)}</span>`;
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
  btn.classList.add("is-loading");
  const dict = I18N[state.lang] || I18N.en;
  try {
    if (state.workspaceId && state.workspaceToken) {
      await pushPlansToPairedWorkspace();
      const nowTime = new Date().toLocaleTimeString([], { hour: "2-digit", minute: "2-digit", second: "2-digit" });
      showPushConfirm(`${dict.push_ok} (${nowTime})`);
      flashButton(btn, "✓ OK");
      showToast(dict.push_ok, "success");
    } else {
      showPushConfirm(dict.push_need_pair);
      showToast(dict.push_need_pair, "info");
      document.getElementById("pairCodeInput").focus();
    }
  } catch (err) {
    showToast(`${(I18N[state.lang] || I18N.en).toast_sync_fail} ${err.message}`, "error");
  } finally {
    btn.classList.remove("is-loading");
    btn.disabled = false;
  }
});

document.getElementById("btnShareLink").addEventListener("click", async () => {
  const btn = document.getElementById("btnShareLink");
  btn.disabled = true;
  btn.classList.add("is-loading");
  const dict = I18N[state.lang] || I18N.en;
  try {
    const data = await publishShareBundle();
    showPushConfirm(dict.share_ok, data.shareUrl);
    navigator.clipboard?.writeText(data.shareUrl).catch(() => {});
    flashButton(btn, "✓ OK");
    showToast(dict.share_ok, "success");
  } catch (err) {
    showToast(`${(I18N[state.lang] || I18N.en).toast_share_fail} ${err.message}`, "error");
  } finally {
    btn.classList.remove("is-loading");
    btn.disabled = false;
  }
});

document.getElementById("btnCopyShare").addEventListener("click", () => {
  const btn = document.getElementById("btnCopyShare");
  const href = document.getElementById("shareLinkAnchor").href;
  if (href) {
    navigator.clipboard?.writeText(href).catch(() => {});
    flashButton(btn, "✓");
    showToast((I18N[state.lang] || I18N.en).toast_link_copied, "info");
  }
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
      if (["fat_loss", "hypertrophy", "maintenance", "off"].includes(data.bundle.goal)) {
        state.goal = data.bundle.goal;
      }
      state.workouts = hydrateWorkouts(data.bundle.workouts, data.bundle.catalog);
      state.code = "";
      state.editToken = "";
      activeIdx = 0;
      saveState();
      history.replaceState({}, "", "/");
      renderAll();
      showToast(`${(I18N[state.lang] || I18N.en).toast_loaded_n} ${state.workouts.length}`, "success");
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
