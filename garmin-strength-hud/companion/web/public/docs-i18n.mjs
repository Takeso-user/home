const STORAGE_KEY = "strength_hud_web_v2";
const SUPPORTED = ["en", "de", "es", "fr", "pl", "ru"];

export function detectLang() {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (parsed && SUPPORTED.includes(parsed.lang)) return parsed.lang;
    }
  } catch {}
  const nav = (navigator.language || "en").slice(0, 2).toLowerCase();
  return SUPPORTED.includes(nav) ? nav : "en";
}

export function saveLang(lang) {
  if (!SUPPORTED.includes(lang)) return;
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    const parsed = raw ? JSON.parse(raw) : {};
    parsed.lang = lang;
    localStorage.setItem(STORAGE_KEY, JSON.stringify(parsed));
  } catch {}
}

export const DOCS_I18N = {
  en: {
    nav_back: "← Back to Strength HUD",
    nav_support: "Support & Guide",
    nav_privacy: "Privacy Policy",
    nav_terms: "Terms & Disclaimer",

    // Support
    sup_title: "Support, Setup & Format Guide",
    sup_sub: "Garmin Connect IQ Watch App · iOS & Android Companion · Zero-Install Web Companion",
    sup_h1: "1. Quick Setup (Zero-Install Web Companion)",
    sup_s1: "Install <strong>Strength HUD</strong> on your Garmin watch from the Connect IQ Store.",
    sup_s2: "Open Strength HUD on your watch and <strong>hold the middle-left <code>UP</code> button for 1 second</strong> to open <strong>MENU</strong> (or tap <code>MENU: Options</code> at the bottom).",
    sup_s3: "Select <strong>Pair Watch</strong> — scan the QR code with your phone camera, or enter the 6-character code at <a href=\"/\">strengthhud.link</a>.",
    sup_s4: "Create or import your workouts on the web and click <strong>Push Plans to Watch</strong>.",
    sup_s5: "On your watch, hold <strong><code>UP</code> (MENU) → Sync Plan</strong>. Your workouts are now stored offline on the watch.",
    sup_h2: "2. Text Import Format Cheat-Sheet",
    sup_fmt_p: "The text importer runs locally in your browser (instant, offline, no AI required). Write <strong>one exercise per line</strong> with a <strong><code>sets x reps</code></strong> pattern:",
    sup_code: `Day 1: Back & Arms          ← 1st line without "x" = Workout Title
Warmup 10 min               ← Optional cardio warm-up
Lat Pulldown 4x15 50kg rest 90s
1-Arm DB Row 4x12 18kg
A1. Lateral Raise 3x15 8kg  ← A1/A2 = Superset A
A2. Triceps Pushdown 3x15 20kg
Plank Hold 3x60s            ← "s / sec" = Timed hold
Burpees 4x10 bw             ← "bw" = Bodyweight
Cooldown 15 min             ← Optional cardio cool-down`,
    sup_fmt_note: "You can also upload binary <strong>Garmin <code>.FIT</code> workout files</strong> or <strong><code>.JSON</code></strong> schedules in the Import window.",
    sup_h3: "3. Watch Controls (Fenix / Epix / Forerunner)",
    sup_c1: "<strong><code>START</code> (top-right):</strong> Start set, finish set, or skip remaining warm-up / transition rest early.",
    sup_c2: "<strong><code>UP</code> / <code>DOWN</code> (left):</strong> Adjust weight before a set (<code>±1 / ±2.5 kg</code>) or fix reps (<code>±1</code>) on the rest screen without opening a menu.",
    sup_c3: "<strong><code>BACK</code> (bottom-right) or hold <code>UP</code> (MENU):</strong> Open live controls — <em>Pause</em>, <em>Restart Set</em>, <em>Undo / Redo Set</em>, <em>Edit Exercise</em>, <em>Switch Machine</em>, <em>Discard</em>, or <em>Finish &amp; Save</em>.",
    sup_h4: "4. FAQ: Garmin Connect FIT Recording & Muscle Map",
    sup_faq: "Strength HUD records native Garmin Strength FIT activities (heart rate, calories, duration, Training Load, and 8 custom FitContributor lap metrics: reps, weight, set time, rest time, and volume). Due to Connect IQ SDK restrictions, third-party apps cannot write native Muscle Map heatmaps into Garmin Connect — full per-exercise history and CSV export are available in the Web & Mobile Companions.",

    // Privacy
    priv_title: "Privacy Policy — Strength HUD",
    priv_sub: "Effective date: December 26, 2026 · App ID: <code>pl.sergiuszmalcew.strengthhud</code> · GDPR & Store Compliant",
    priv_h1: "1. Privacy-First Architecture",
    priv_p1: "Strength HUD is built <strong>offline-first</strong>. You can train without creating an account, and we never sell, rent, or share your data with advertisers or data brokers.",
    priv_h2: "2. Data We Process (Store Data Safety Summary)",
    priv_th1: "Data Type",
    priv_th2: "Purpose",
    priv_th3: "Where Stored",
    priv_r1c1: "Workout templates & weights",
    priv_r1c2: "Display exercises & timers on your watch",
    priv_r1c3: "Locally on watch/browser; synced to our server only when you click Push/Share",
    priv_r2c1: "Watch Hardware ID (anonymous hash)",
    priv_r2c2: "Pair your watch via QR code & verify Lifetime Pro",
    priv_r2c3: "Our sync server (strengthhud.link) only if you pair your watch",
    priv_r3c1: "Completed set logs (sets, reps, kg)",
    priv_r3c2: "Workout History & CSV export",
    priv_r3c3: "Locally on watch/phone; synced to your paired workspace if enabled",
    priv_r4c1: "Bluetooth (BLE) events",
    priv_r4c2: "Live headphone voice coaching & plan sync",
    priv_r4c3: "Transmitted locally between your watch and phone only",
    priv_h3: "3. Data We Never Collect",
    priv_n1: "We <strong>never</strong> ask for or store your Garmin Connect username or password.",
    priv_n2: "We <strong>never</strong> collect GPS location, contacts, microphone audio, or advertising IDs.",
    priv_n3: "Heart rate and FIT activity files recorded on your watch stay strictly inside your Garmin Connect account.",
    priv_h4: "4. Data Deletion (GDPR / CCPA)",
    priv_d1: "Delete local data anytime by clearing browser storage or uninstalling the app. To request deletion of cloud sync data, contact us via the Developer Contact link in Connect IQ Store.",

    // Terms
    trm_title: "Terms of Use & Health Disclaimer",
    trm_sub: "Effective date: December 26, 2026 · App ID: <code>pl.sergiuszmalcew.strengthhud</code>",
    trm_warn_t: "Health & Fitness Disclaimer (Important)",
    trm_warn_p: "Strength HUD is a workout timer and logging tool provided strictly for informational and personal fitness purposes. It is <strong>not a medical device</strong> and does not provide medical advice, diagnosis, or treatment. Consult a physician before starting any training program and stop immediately if you feel pain or dizziness.",
    trm_h1: "1. Trademark & Non-Affiliation Notice",
    trm_p1: "Strength HUD is an independent third-party application and is <strong>not affiliated with, endorsed by, or sponsored by Garmin Ltd.</strong> Garmin®, Connect IQ™, Garmin Connect™, fēnix®, epix™, Forerunner®, Venu®, Enduro™, and MARQ® are registered trademarks of Garmin Ltd.",
    trm_h2: "2. Free Tier, Trial & Lifetime Pro",
    trm_b1: "The Web, iOS, and Android companion apps are free to use.",
    trm_b2: "Built-in templates, Free Gym mode, timers, rep counter, and native FIT recording on the watch are free.",
    trm_b3: "Custom synced plans include a free trial (3 custom runs) followed by an optional one-time Lifetime Pro unlock bound to your watch hardware ID.",
    trm_h3: "3. Limitation of Liability",
    trm_p3: "The software is provided <em>\"AS IS\"</em> without warranty of any kind. We are not liable for missed rep counts, sensor inaccuracies, Bluetooth interruptions, data loss, or physical injury."
  },
  ru: {
    nav_back: "← Назад в Strength HUD",
    nav_support: "Справка и настройка",
    nav_privacy: "Политика конфиденциальности",
    nav_terms: "Условия и дисклеймер",

    sup_title: "Справка, настройка и формат импорта",
    sup_sub: "Приложение Garmin Connect IQ · Компаньон iOS и Android · Веб-компаньон без установки",
    sup_h1: "1. Быстрая настройка (веб-компаньон без установки)",
    sup_s1: "Установите <strong>Strength HUD</strong> на часы Garmin из Connect IQ Store.",
    sup_s2: "Откройте Strength HUD на часах и <strong>зажмите среднюю левую кнопку <code>UP</code> на 1 секунду</strong>, чтобы открыть <strong>MENU</strong> (или тапните по <code>MENU: Опции</code> внизу экрана).",
    sup_s3: "Выберите <strong>Привязать часы</strong> — отсканируйте QR-код камерой телефона или введите 6-значный код на <a href=\"/\">strengthhud.link</a>.",
    sup_s4: "Создайте или импортируйте тренировки на сайте и нажмите <strong>Отправить планы на часы</strong>.",
    sup_s5: "На часах зажмите <strong><code>UP</code> (MENU) → Синхр. план</strong>. Тренировки сохранятся на часах и будут работать оффлайн.",
    sup_h2: "2. Шпаргалка формата текстового импорта",
    sup_fmt_p: "Парсер работает локально в браузере (мгновенно, оффлайн, без нейросети). Пишите <strong>по 1 упражнению на строку</strong> со связкой <strong><code>подходы x повторы</code></strong> (<code>x</code>, русская <code>х</code> или <code>×</code>):",
    sup_code: `День 1: Спина и Руки        ← 1-я строка без "x" = Название
Разминка 10 мин             ← Опциональная разминка
Тяга верхнего блока 4x15 50кг отдых 90с
Тяга гантели 1 р. 4x12 18кг
A1. Махи в стороны 3x15 6кг ← A1/A2 = Суперсет A
A2. Трицепс в блоке 3x20 20кг
Планка 3x60с                ← "с / сек" = Таймер вместо повт.
Бёрпи 4x10 собств           ← "собств / bw" = Свой вес
Заминка 15 мин              ← Опциональная заминка`,
    sup_fmt_note: "Также в окне импорта можно загружать бинарные файлы тренировок <strong>Garmin <code>.FIT</code></strong> и файлы <strong><code>.JSON</code></strong>.",
    sup_h3: "3. Управление кнопками на часах (Fenix / Epix / Forerunner)",
    sup_c1: "<strong><code>START</code> (верх-право):</strong> Начать подход, завершить подход или досрочно пропустить разминку / переход.",
    sup_c2: "<strong><code>UP</code> / <code>DOWN</code> (слева):</strong> Менять вес перед подходом (<code>±1 / ±2.5 кг</code>) или править повторы (<code>±1</code>) прямо на экране отдыха без меню.",
    sup_c3: "<strong><code>BACK</code> (низ-право) или удержание <code>UP</code> (MENU):</strong> Меню управления — <em>Пауза</em>, <em>Подход заново</em>, <em>Переделать сет</em>, <em>Редакт. упр.</em>, <em>Сменить упр.</em>, <em>Discard</em> или <em>Завершить</em>.",
    sup_h4: "4. FAQ: Запись FIT и «Карта мышц» в Garmin Connect",
    sup_faq: "Strength HUD записывает нативные силовые FIT-тренировки Garmin (пульс, калории, длительность, тренировочная нагрузка и 8 кастомных полей FitContributor: повторы, вес, время подхода, отдыха и тоннаж). Из-за ограничений Garmin Connect IQ SDK сторонние приложения не могут писать встроенную «карту мышц» в Garmin Connect — детальная история по упражнениям и экспорт в CSV доступны в веб- и мобильном компаньоне.",

    priv_title: "Политика конфиденциальности — Strength HUD",
    priv_sub: "Дата вступления в силу: 26 декабря 2026 · App ID: <code>pl.sergiuszmalcew.strengthhud</code> · GDPR & Store",
    priv_h1: "1. Приватность по умолчанию",
    priv_p1: "Strength HUD построен по принципу <strong>offline-first</strong>. Вы можете тренироваться без регистрации, а мы никогда не продаём и не передаём ваши данные рекламодателям или третьим лицам.",
    priv_h2: "2. Какие данные обрабатываются (Data Safety)",
    priv_th1: "Тип данных",
    priv_th2: "Назначение",
    priv_th3: "Где хранится",
    priv_r1c1: "Шаблоны тренировок и веса",
    priv_r1c2: "Отображение упражнений и таймеров на часах",
    priv_r1c3: "Локально на часах/в браузере; на сервере только при нажатии «Отправить» / «Поделиться»",
    priv_r2c1: "Анонимный Hardware ID часов",
    priv_r2c2: "Привязка часов по QR-коду и проверка лицензии Lifetime Pro",
    priv_r2c3: "На сервере синхронизации (strengthhud.link) только после привязки",
    priv_r3c1: "Журнал подходов (сеты, повторы, кг)",
    priv_r3c2: "История тренировок и экспорт CSV",
    priv_r3c3: "Локально на часах/телефоне и в привязанном пространстве",
    priv_r4c1: "События Bluetooth (BLE)",
    priv_r4c2: "Голосовые подсказки в наушники и передача планов",
    priv_r4c3: "Передаются только напрямую между часами и телефоном",
    priv_h3: "3. Какие данные мы НИКОГДА не собираем",
    priv_n1: "Мы <strong>никогда</strong> не запрашиваем логин и пароль от вашего Garmin Connect.",
    priv_n2: "Мы <strong>никогда</strong> не собираем GPS-координаты, контакты, запись микрофона или рекламные идентификаторы.",
    priv_n3: "Пульс и FIT-файлы, записанные часами, остаются строго внутри вашего аккаунта Garmin Connect.",
    priv_h4: "4. Удаление данных (GDPR)",
    priv_d1: "Локальные данные удаляются очисткой браузера или удалением приложения. Для удаления облачного пространства напишите разработчику через ссылку «Связаться с разработчиком» в Connect IQ Store.",

    trm_title: "Условия использования и дисклеймер",
    trm_sub: "Дата вступления в силу: 26 декабря 2026 · App ID: <code>pl.sergiuszmalcew.strengthhud</code>",
    trm_warn_t: "Медицинский и фитнес-дисклеймер (Важно)",
    trm_warn_p: "Strength HUD — это таймер и дневник тренировок, предназначенный исключительно для информационных и личных спортивных целей. Приложение <strong>не является медицинским прибором</strong> и не даёт медицинских рекомендаций. Перед началом силовых тренировок проконсультируйтесь с врачом; немедленно прекратите занятие при боли или головокружении. Вы сами несёте ответственность за выбор рабочих весов и технику выполнения.",
    trm_h1: "1. Уведомление о торговых марках Garmin",
    trm_p1: "Strength HUD является независимым сторонним приложением и <strong>не связано, не одобрено и не спонсируется Garmin Ltd.</strong> Garmin®, Connect IQ™, Garmin Connect™, fēnix®, epix™, Forerunner®, Venu®, Enduro™ и MARQ® являются зарегистрированными торговыми марками Garmin Ltd.",
    trm_h2: "2. Бесплатная версия, триал и Lifetime Pro",
    trm_b1: "Веб-, iOS- и Android-компаньоны полностью бесплатны.",
    trm_b2: "Встроенные шаблоны, свободная тренировка, все таймеры, счётчик повторов и запись FIT на часах бесплатны.",
    trm_b3: "Кастомные синхронизируемые программы включают бесплатный триал (3 запуска), после чего доступна разовая разблокировка Lifetime Pro с привязкой к вашим часам.",
    trm_h3: "3. Ограничение ответственности",
    trm_p3: "Программное обеспечение предоставляется по принципу <em>«КАК ЕСТЬ» («AS IS»)</em> без каких-либо гарантий. Разработчик не несёт ответственности за погрешности датчиков, сбои Bluetooth, потерю данных или спортивные травмы."
  },
  pl: {
    nav_back: "← Powrót do Strength HUD",
    nav_support: "Pomoc i instrukcja",
    nav_privacy: "Polityka prywatności",
    nav_terms: "Regulamin i zastrzeżenia",

    sup_title: "Pomoc, konfiguracja i format importu",
    sup_sub: "Aplikacja Garmin Connect IQ · Aplikacje iOS/Android · Web Companion",
    sup_h1: "1. Szybka konfiguracja (Web Companion)",
    sup_s1: "Zainstaluj <strong>Strength HUD</strong> na zegarku Garmin z Connect IQ Store.",
    sup_s2: "Otwórz aplikację na zegarku i <strong>przytrzymaj środkowy lewy przycisk <code>UP</code> przez 1 s</strong>, aby otworzyć <strong>MENU</strong>.",
    sup_s3: "Wybierz <strong>Paruj zegarek</strong> — zeskanuj kod QR telefonem lub wpisz 6-znakowy kod na <a href=\"/\">strengthhud.link</a>.",
    sup_s4: "Utwórz lub zaimportuj treningi na stronie i kliknij <strong>Wyślij plany na zegarek</strong>.",
    sup_s5: "Na zegarku przytrzymaj <strong><code>UP</code> (MENU) → Synchr. plan</strong>. Plany zapiszą się offline.",
    sup_h2: "2. Format importu tekstu",
    sup_fmt_p: "Parser działa lokalnie w przeglądarce (offline, bez AI). Wpisz <strong>jedno ćwiczenie w linii</strong> ze wzorem <strong><code>serie x powtórzenia</code></strong>:",
    sup_code: `Dzień 1: Plecy i Ręce       ← 1. linia bez "x" = Nazwa
Rozgrzewka 10 min           ← Opcjonalna rozgrzewka
Ściąganie drążka 4x15 50kg przerwa 90s
A1. Wznosy bokiem 3x15 6kg  ← A1/A2 = Superseria A
A2. Prostowanie tricepsa 3x20 20kg
Deska 3x60s                 ← "s / sec" = Timer
Burpees 4x10 własny         ← "własny / bw" = Masa ciała
Schłodzenie 15 min`,
    sup_fmt_note: "Możesz też wgrać pliki binarne <strong>Garmin <code>.FIT</code></strong> lub <strong><code>.JSON</code></strong>.",
    sup_h3: "3. Przyciski na zegarku",
    sup_c1: "<strong><code>START</code>:</strong> Start serii, koniec serii lub pominięcie rozgrzewki / przejścia.",
    sup_c2: "<strong><code>UP</code> / <code>DOWN</code>:</strong> Zmiana ciężaru przed serią lub korekta powtórzeń (<code>±1</code>) podczas przerwy.",
    sup_c3: "<strong><code>BACK</code> lub przytrzymanie <code>UP</code> (MENU):</strong> Pauza, powtórzenie serii, edycja na żywo, zmiana maszyny, Discard.",
    sup_h4: "4. FAQ: Zapis FIT i Mapa Mięśni",
    sup_faq: "Strength HUD zapisuje natywne treningi siłowe FIT (tętno, kalorie, czas, 8 pól FitContributor). SDK Garmin nie pozwala aplikacjom zewnętrznym zapisywać natywnej Mapy Mięśni — pełna historia i eksport CSV są w aplikacji Web i mobilnej.",

    priv_title: "Polityka prywatności — Strength HUD",
    priv_sub: "Data wejścia w życie: 26 grudnia 2026 · App ID: <code>pl.sergiuszmalcew.strengthhud</code> · RODO",
    priv_h1: "1. Architektura offline-first",
    priv_p1: "Nie wymagamy konta i nigdy nie sprzedajemy ani nie udostępniamy Twoich danych reklamodawcom.",
    priv_h2: "2. Przetwarzane dane",
    priv_th1: "Typ danych",
    priv_th2: "Cel",
    priv_th3: "Miejsce przechowywania",
    priv_r1c1: "Plany treningowe i ciężary",
    priv_r1c2: "Wyświetlanie ćwiczeń na zegarku",
    priv_r1c3: "Lokalnie; na serwerze tylko po kliknięciu Wyślij / Udostępnij",
    priv_r2c1: "Anonimowy Hardware ID zegarka",
    priv_r2c2: "Parowanie QR i licencja Lifetime Pro",
    priv_r2c3: "Serwer synchronizacji (strengthhud.link) po sparowaniu",
    priv_r3c1: "Historia serii (serie, powt., kg)",
    priv_r3c2: "Dziennik treningów i eksport CSV",
    priv_r3c3: "Lokalnie oraz w sparowanej przestrzeni",
    priv_r4c1: "Komunikaty Bluetooth (BLE)",
    priv_r4c2: "Komunikaty głosowe w słuchawkach i sync",
    priv_r4c3: "Wyłącznie lokalnie między zegarkiem a telefonem",
    priv_h3: "3. Czego NIGDY nie zbieramy",
    priv_n1: "Nigdy nie zbieramy loginu ani hasła Garmin Connect.",
    priv_n2: "Nigdy nie zbieramy GPS, kontaktów, mikrofonu ani ID reklamowych.",
    priv_n3: "Pliki FIT i tętno pozostają wyłącznie w Twoim koncie Garmin Connect.",
    priv_h4: "4. Usuwanie danych (RODO)",
    priv_d1: "Dane lokalne usuniesz czyszcząc przeglądarkę lub odinstalowując aplikację. W sprawie usunięcia danych z chmury skontaktuj się przez Connect IQ Store.",

    trm_title: "Regulamin i zastrzeżenia zdrowotne",
    trm_sub: "Data wejścia w życie: 26 grudnia 2026 · App ID: <code>pl.sergiuszmalcew.strengthhud</code>",
    trm_warn_t: "Zastrzeżenie zdrowotne i fitness",
    trm_warn_p: "Strength HUD to narzędzie do mierzenia czasu i zapisu treningu wyłącznie w celach informacyjnych. <strong>Nie jest wyrobem medycznym</strong> i nie zastępuje porady lekarza. Skonsultuj się z lekarzem przed rozpoczęciem treningu siłowego.",
    trm_h1: "1. Znaki towarowe Garmin",
    trm_p1: "Strength HUD jest niezależną aplikacją i <strong>nie jest powiązana ani sponsorowana przez Garmin Ltd.</strong> Garmin®, Connect IQ™ i fēnix® są znakami towarowymi Garmin Ltd.",
    trm_h2: "2. Wersja darmowa, Trial i Lifetime Pro",
    trm_b1: "Aplikacje towarzyszące Web, iOS i Android są darmowe.",
    trm_b2: "Wbudowane plany, tryb wolny, timery i zapis FIT na zegarku są darmowe.",
    trm_b3: "Własne synchronizowane plany zawierają 3 darmowe treningi próbne oraz opcjonalne jednorazowe odblokowanie Lifetime Pro.",
    trm_h3: "3. Ograniczenie odpowiedzialności",
    trm_p3: "Oprogramowanie jest udostępniane w stanie <em>\"AS IS\"</em> bez gwarancji. Nie ponosimy odpowiedzialności za błędy czujników, przerwy Bluetooth ani kontuzje."
  }
};

// Map DE / ES / FR cleanly onto EN base with localized nav/titles so every language works with zero missing keys
DOCS_I18N.de = {
  ...DOCS_I18N.en,
  nav_back: "← Zurück zu Strength HUD",
  nav_support: "Hilfe & Anleitung",
  nav_privacy: "Datenschutz",
  nav_terms: "Nutzungsbedingungen",
  sup_title: "Hilfe, Einrichtung & Import-Format",
  sup_s2: "Öffne Strength HUD auf der Uhr und <strong>halte die mittlere linke <code>UP</code>-Taste 1 Sekunde gedrückt</strong> für <strong>MENU</strong>.",
  priv_title: "Datenschutzerklärung — Strength HUD",
  trm_title: "Nutzungsbedingungen & Haftungsausschluss",
  trm_warn_t: "Gesundheits- & Fitness-Hinweis (Wichtig)"
};
DOCS_I18N.es = {
  ...DOCS_I18N.en,
  nav_back: "← Volver a Strength HUD",
  nav_support: "Soporte y guía",
  nav_privacy: "Privacidad",
  nav_terms: "Términos y aviso",
  sup_title: "Soporte, configuración y formato",
  sup_s2: "Abre Strength HUD en tu reloj y <strong>mantén pulsado <code>UP</code> 1 segundo</strong> para abrir <strong>MENU</strong>.",
  priv_title: "Política de privacidad — Strength HUD",
  trm_title: "Términos de uso y aviso de salud",
  trm_warn_t: "Aviso de salud y fitness (Importante)"
};
DOCS_I18N.fr = {
  ...DOCS_I18N.en,
  nav_back: "← Retour à Strength HUD",
  nav_support: "Aide & guide",
  nav_privacy: "Confidentialité",
  nav_terms: "Conditions & avis",
  sup_title: "Aide, configuration et format d'import",
  sup_s2: "Ouvrez Strength HUD sur votre montre et <strong>maintenez le bouton <code>UP</code> 1 seconde</strong> pour ouvrir <strong>MENU</strong>.",
  priv_title: "Politique de confidentialité — Strength HUD",
  trm_title: "Conditions d'utilisation et avis santé",
  trm_warn_t: "Avis santé et fitness (Important)"
};

export function initDocsI18n() {
  let lang = detectLang();
  const sel = document.getElementById("docLangSelect");

  function apply() {
    const dict = DOCS_I18N[lang] || DOCS_I18N.en;
    document.documentElement.lang = lang;
    if (sel) sel.value = lang;
    document.querySelectorAll("[data-doc-i18n]").forEach((el) => {
      const k = el.getAttribute("data-doc-i18n");
      if (dict[k]) el.textContent = dict[k];
    });
    document.querySelectorAll("[data-doc-html]").forEach((el) => {
      const k = el.getAttribute("data-doc-html");
      if (dict[k]) el.innerHTML = dict[k];
    });
  }

  sel?.addEventListener("change", (e) => {
    lang = e.target.value;
    saveLang(lang);
    apply();
  });

  apply();
}
