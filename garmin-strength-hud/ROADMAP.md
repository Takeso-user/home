# Strength HUD v2.0 — Мастер-план и Scope публичного продукта

> **Назначение документа:** единый источник правды (Single Source of Truth) для разработки и публикации **Strength HUD v2.0** в **Garmin Connect IQ Store**, **Apple App Store** и **Google Play**. Документ спроектирован так, чтобы любая новая сессия могла сразу продолжать работу с активной фазы и чеклиста ниже.

---

## 0. Утверждённые решения (Locked Decisions)

| Параметр | Утверждённое решение |
|---|---|
| **Название продукта** | **Strength HUD** |
| **Bundle ID / Application ID** | `pl.sergiuszmalcew.strengthhud` (единый для iOS `PRODUCT_BUNDLE_IDENTIFIER` и Android `applicationId` / `namespace`) |
| **Watch App UUID** | `8e3f9a1c-4d2b-47e5-a16c-9b8f2e4d7c10` ([manifest.xml](./manifest.xml)) |
| **iOS Custom URL Scheme** | `strengthhud-ciq` |
| **Модель монетизации** | **Watch App — бесплатно** в Garmin Connect IQ Store; в iOS App Store (StoreKit 2) и Google Play (Play Billing v7) — **только разовая покупка (Lifetime Pro)** без подписок. |
| **Облачная инфраструктура** | **Railway** (основной бэкенд / Sync API / Web-компаньон PWA / Privacy Policy), **Firebase** (по необходимости: Auth / кросс-девайс синхронизация), **Cloudflare R2** (S3-совместимое хранилище для файлов, `.fit`, шаринга и бэкапов). |
| **Тегирование и Changelog** | Аннотированный Git-тег **`v2.0-phase-N`** на финал каждой фазы + ведение [CHANGELOG.md](./CHANGELOG.md). |
| **Текущий приоритет** | **Фаза 3 завершена (`v2.0-phase-3`)** → переходим к **Фазе 4 (Web-компаньон PWA + Sync API)**. |
| **Языки релизной версии** | `EN` (базовый), `RU`, `PL` |

---

## 1. Видение продукта и ключевое отличие от конкурентов

**Проблема рынка:** стандартная активность «Силовая» на часах Garmin страдает от мелких шрифтов, путаницы в номерах подходов, неудобного ввода весов/повторов и отсутствия быстрого исправления ошибок. Существующие альтернативы (GymRun, Rack) либо требуют дорогую ежемесячную подписку, либо перегружены и не имеют удобного «всегда видимого» HUD.

**Ценностное предложение Strength HUD v2.0:**
- **На часах (Garmin Connect IQ Watch App):** лучший 6-зонный Always-On HUD, управление в 1 клик, анти-дребезг, мгновенная правка повторов и весов, откат подхода в отдых, пауза, смена занятого тренажёра, односторонние упражнения, упражнения на время, суперсеты, разминочные подходы, таймер перебора отдыха.
- **На телефоне (iOS + Android Companion App):** удобный визуальный конструктор любых тренировок, мгновенная оффлайн-синхронизация с часами по BLE (+ облачный резерв), голосовые подсказки в Bluetooth-наушники поверх музыки (Audio Ducking), история тренировок, графики прогресса и расчёт 1RM.
- **Честная и доступная модель оплаты:** бесплатный старт + минимальная **разовая покупка (Lifetime Pro)** без подписок.

---

## 2. Целевая архитектура (Вариант B + облачная подстраховка)

```mermaid
flowchart LR
    subgraph Phone["Мобильный Компаньон (iOS SwiftUI / Android Kotlin)"]
        Builder["Конструктор тренировок + Импорт"]
        History["Дневник + Прогресс + 1RM"]
        TTS["Voice Engine (EN/RU/PL, Ducking)"]
        BLE["Garmin Mobile SDK (BLE Bridge)"]
    end

    subgraph Watch["Garmin Watch App (Monkey C)"]
        HUD["6-зонный HUD + State Machine"]
        Storage["Application.Storage (до 128 КБ, по чанкам)"]
        Sync["SyncService + BLE Protocol v2"]
        FIT["FitRecorder (Activity + FitContributor)"]
    end

    subgraph Cloud["Облачная инфраструктура"]
        Railway["Railway: Sync API + Privacy/Support"]
        R2["Cloudflare R2: Бэкапы / Шаринг / Файлы"]
        Firebase["Firebase (опц.): Auth / Cross-device"]
    end

    Builder -->|"1. Планы (BLE чанки + ACK)"| BLE
    BLE <-->|"Protocol v2 (Half-Duplex)"| Sync
    Sync --> Storage
    Storage --> HUD
    HUD -->|"2. Голосовые события"| Sync
    Sync -->|"voice_event"| TTS
    HUD -->|"3. Итог тренировки"| Sync
    Sync -->|"workout_log (очередь оффлайн)"| History
    HUD -->|"4. Нативный .FIT"| FIT
    Builder -.->|"Резервный Sync Code / Бэкап"| Railway
    Railway -.-> R2
    Builder -.-> Firebase
    Railway -.->|"makeWebRequest (Fallback)"| Sync
```

### Ключевые архитектурные принципы
1. **Offline-First на часах:** после синхронизации плана с телефона тренировка проходит полностью автономно на часах (телефон можно оставить в шкафчике). Если телефон рядом — работают голосовые подсказки в наушники и моментальная выгрузка лога после завершения.
2. **Half-Duplex BLE с чанкингом и `ACK`:** защита от известных ограничений Garmin Mobile SDK (обрывы на iOS, коллизии и «IQ!»-краши на Android).
3. **Раздельное хранение в `Application.Storage`:** вместо одного монолитного JSON (лимит 8 КБ на ключ) — индексный ключ + отдельный ключ на каждую тренировку (`plan_<id>`, до 128 КБ суммарно).
4. **Двойной транспорт синхронизации:** основной канал — прямой BLE из Компаньона (`registerForPhoneAppMessages`), резервный — HTTPS (`makeWebRequest` по 6-значному Sync Code через Railway API) на случай проблем с BLE-мостом у конкретных моделей телефонов.

---

## 3. Текущее состояние кодовой базы (Baseline)

| Компонент | Текущее состояние | Ключевые файлы |
|---|---|---|
| **Watch App** | Полностью рабочий движок для 6 зашитых русских тренировок, 6-зонный HUD, реп-каунтер, пауза, откат, редактирование на лету, FIT-запись, BLE-передача голоса. | [App.mc](./source/App.mc), [MainWorkoutView.mc](./source/ui/MainWorkoutView.mc), [SyncService.mc](./source/services/SyncService.mc), [DefaultSchedule.mc](./source/data/DefaultSchedule.mc) |
| **iOS Companion** | Рабочий SwiftUI каркас с `ConnectIQ` SDK 1.8.0, привязкой часов, `AVSpeechSynthesizer` + audio ducking + background modes. *(Требуется сменить Bundle ID с `com.strengthhud.companion` на `pl.sergiuszmalcew.strengthhud`.)* | [project.yml](./companion/ios/project.yml), [GarminCompanionManager.swift](./companion/ios/StrengthHudCompanion/Services/GarminCompanionManager.swift) |
| **Android Companion** | Рабочий Kotlin/Gradle каркас с `ciq-companion-app-sdk:2.3.0`, `ForegroundService` и `TextToSpeech` + ducking. *(Требуется сменить `applicationId`/`namespace` с `com.strengthhud.companion` на `pl.sergiuszmalcew.strengthhud`.)* | [build.gradle.kts](./companion/android/app/build.gradle.kts), [GarminCompanionService.kt](./companion/android/app/src/main/java/com/strengthhud/companion/GarminCompanionService.kt) |
| **Протокол** | v1: односторонний Watch → Phone только для `voice_prompt` с готовым русским текстом. | [PROTOCOL.md](./companion/PROTOCOL.md) |

---

## 4. Полный Scope доработок

### Блок A. Универсализация и доработка Watch App (Monkey C)

#### A1. Универсальная модель тренировок и хранение (вместо 6 зашитых дней)
- **Отказ от жёстких ключей `"1".."7"`:** переход на упорядоченный список произвольных тренировок `workouts[]` (до 12–15 программ, не привязанных к дням недели).
- **Универсальные стартовые пресеты в [DefaultSchedule.mc](./source/data/DefaultSchedule.mc):** заменить личные 6 дней на 4 международных шаблона (*Full Body*, *Push*, *Pull*, *Legs*) + *Free Gym* + базовый каталог (30–40 упражнений).
- **Шардирование `Application.Storage`:**
  - `idx_workouts`: метаданные списка (`id`, `title`, `exCount`, `warmupSec`, `cooldownSec`, `ver`).
  - `plan_<id>`: массив упражнений конкретной тренировки (< 4 КБ на ключ).
  - `cat_chunk_<n>`: каталог упражнений для быстрого добавления в зале.
  - `w_<exerciseId>`: память последнего рабочего веса (хранение в `kg` с точностью 0.1, конвертация при отображении).
  - `pending_logs`: очередь до 5 завершённых тренировок на выгрузку в компаньон (если тренировка прошла без телефона).
- **Новые типы шагов и режимы:**
  - **Опциональные разминка / переход / заминка:** поддержка `0` секунд (пропуск этапа автоматически, если не задан).
  - **Упражнения на время (`timed: true`, `targetSec`):** для планки, виса, статики — таймер обратного отсчёта подхода с вибрацией на `00:00` вместо счётчика повторов.
  - **Суперсеты (`supersetId`):** чередование упражнений с одним `supersetId` (Упр A сет 1 → короткая/нулевая пауза → Упр B сет 1 → отдых → Упр A сет 2).
  - **Разминочные подходы (`warmupSets`):** отдельный визуальный статус `WARMUP / РАЗМ`, не искажает рабочий тоннаж и не перетирает рабочий вес.
  - **Локальное сохранение шаблона на часах:** пункт «Сохранить изменения в шаблон» после редактирования тренировки на лету.
  - **Crash Recovery:** сохранение чекпоинта активной сессии в `Application.Storage`, чтобы после случайного выхода/сбоя можно было продолжить незавершённую тренировку.

#### A2. Полная локализация (i18n: EN / RU / PL)
- Вынести **100% захардкоженных русских строк** из `.mc` файлов в ресурсные директории:
  - `resources/strings/strings.xml` (English — базовый fallback для всех остальных языков)
  - `resources-rus/strings/strings.xml` (Русский)
  - `resources-pol/strings/strings.xml` (Polski)
- Перевести интерфейсы в [LaunchMenuView.mc](./source/ui/LaunchMenuView.mc), [MainWorkoutView.mc](./source/ui/MainWorkoutView.mc), [ActionMenuDelegate.mc](./source/ui/ActionMenuDelegate.mc), [SummaryView.mc](./source/ui/SummaryView.mc), [SyncService.mc](./source/services/SyncService.mc), [WorkoutModels.mc](./source/models/WorkoutModels.mc).
- В `onLayout` / `initialize` кешировать загруженные через `WatchUi.loadResource()` строки (ноль лишних аллокаций в `onUpdate()`).

#### A3. Поддержка метрической и имперской систем (`kg` / `lb`)
- Чтение `System.getDeviceSettings().weightUnits` (+ переопределение в настройках: `Auto / kg / lb`).
- Адаптивные шаги изменения веса:
  - Для `kg`: `±1 kg` (до 20 кг) и `±2.5 kg` (выше 20 кг).
  - Для `lb`: `±2.5 lb` (до 45 lb) и `±5 lb` (выше 45 lb).
- Корректное отображение единиц в HUD, меню, экране итогов и FIT-метаданных.

#### A4. Расширение матрицы поддерживаемых устройств в [manifest.xml](./manifest.xml)
Добавить и проверить в симуляторе все ключевые семейства с API 4.2+:
- **Fenix 7 / 7S / 7X / 7 Pro / 7S Pro / 7X Pro** (MIP 240×240, 260×260, 280×280)
- **Fenix 8 (43mm / 47mm / 51mm AMOLED & Solar)**
- **Epix Gen 2 / Epix Pro (42mm / 47mm / 51mm)** (AMOLED 390×390, 416×416, 454×454)
- **Forerunner 255 / 265 / 265S / 955 / 965**
- **Venu 3 / Venu 3S** (учесть 3 кнопки + тачскрин)
- **Enduro 2 / Enduro 3 / Tactix 7 / MARQ Gen 2**
- **Адаптация вёрстки и шрифтов:** динамический подбор шрифтов в `onLayout(dc)` под 3 класса экранов (`<=240px`, `260-280px`, `>=390px AMOLED`), проверка наложений и безопасной зоны круга.

#### A5. Настройки приложения ([settings.xml](./resources/settings/settings.xml))
- Поле `syncCode` (6-символьный код резервной облачной синхронизации через Railway API).
- Поле `scheduleUrl` (для продвинутых пользователей / self-hosted JSON).
- Настройки: `weightUnits` (`Auto/kg/lb`), `defaultRestSec`, `transitionRestSec`, `restMode`, `autoRepCount`, `voicePrompts`, `hapticStrength`.

#### A6. FIT-запись и прозрачность в Store
- Сохранить надёжную запись в [FitRecorder.mc](./source/services/FitRecorder.mc) (`SPORT_TRAINING` + `SUB_SPORT_STRENGTH_TRAINING` + 8 `FitContributor` полей + пульс/калории/Training Load).
- Проверить совместимость локализованных меток `fit_contributions.xml`.
- В описании Store явно указать, что из-за ограничений Connect IQ SDK карта мышц Garmin Connect не заполняется, но полная детализация по упражнениям, весам и тоннажу доступна в приложении-компаньоне и в графиках FIT-кругов.

---

### Блок B. Двусторонний BLE-протокол v2 ([PROTOCOL.md](./companion/PROTOCOL.md))

| Направление | Тип сообщения `type` | Назначение и структура |
|---|---|---|
| **Phone → Watch** | `sync_begin` | Начало передачи пакета планов: `v: 2`, `syncId`, `totalChunks`, `planIds[]`, `unitPref`. |
| **Phone → Watch** | `sync_plan` | Передача одной тренировки: `syncId`, `seq`, `plan: {...}` (< 3 КБ на пакет). |
| **Phone → Watch** | `sync_catalog` | Чанк каталога упражнений (пачками по 15–20 шт). |
| **Watch → Phone** | `ack` | Подтверждение получения чанка (`syncId`, `seq`, `ok`, `err`) — телефон шлёт следующий чанк **только после `ack`**. |
| **Watch → Phone** | `voice_event` | **Структурированное событие** вместо готового текста: `event`, `exName`, `set`, `sets`, `reps`, `weightKg`, `restSec`, `totalSets`, `totalVolKg`, `isWarmup`, `isTimed`. Компаньон генерирует естественную фразу на языке телефона. |
| **Watch → Phone** | `workout_log` | Итоги завершённой тренировки (отправляется при сохранении FIT + хранится в `pending_logs` до получения `ack`): `logId`, `planId`, `title`, `startedAt`, `durSec`, `sets[]`. |
| **Phone ↔ Watch** | `ping` / `pong` | Проверка живой связи, версии протокола (`v: 2`) и статуса часов. |

---

### Блок C. Мобильные приложения-компаньоны (iOS SwiftUI + Android Kotlin/Compose)

Единый идентификатор: **`pl.sergiuszmalcew.strengthhud`** (iOS & Android).

#### C1. Конструктор тренировок (Workout Builder)
- Создание, дублирование, сортировка и редактирование программ тренировок.
- Библиотека упражнений (100+ базовых упражнений по группам мышц, поиск, фильтры, EN/RU/PL + свои кастомные упражнения).
- Параметры упражнения: рабочие подходы, разминочные подходы, целевые повторы *или* время (`timed`), рабочий вес (`kg/lb`), отдых, `unilateral` (2 руки подряд), `bodyweight`, **суперсеты**.
- Настройка разминки, перехода и заминки (быстрый тумблер вкл/выкл).
- Галерея готовых программ (Full Body, PPL, Upper/Lower, 5×5) — добавление в 1 тап.

#### C2. Импорт тренировок и шаринг
- **Импорт из текста (Paste & Parse):** вставка плана из заметок, Telegram, Strong/Hevy или ChatGPT → автоматический разбор на упражнения/подходы/повторы/веса с предпросмотром.
- **Импорт `.fit` файла тренировки:** парсинг стандартных Garmin Workout `.fit` файлов прямо в приложении.
- **Экспорт / шаринг программы** в JSON или короткую ссылку через Cloudflare R2 (перенос между iOS и Android или отправка другу).

#### C3. Синхронизация с часами Garmin
- Экран подключения часов (BLE-статус, пошаговая настройка разрешений/батареи на Android и фоновой работы Garmin Connect на iOS).
- Кнопка **«Отправить на часы»** с прогресс-баром по чанкам (`3/5 тренировок синхронизировано`) и ретраем.
- **Резервная кнопка «Облачный Sync Code»:** загрузка пакета на Railway/R2 → получение 6-значного кода для `makeWebRequest` на часах.

#### C4. Голосовой тренер (Voice Coach 2.0)
- Локализованный генератор фраз из `voice_event` (EN / RU / PL).
- Audio Ducking (приглушение музыки без паузы) + настройки голоса, скорости речи и фильтры событий.
- Кнопка «Тест в наушниках» и лог событий.

#### C5. Дневник тренировок и аналитика прогресса
- Автоматический приём `workout_log` с часов по BLE после каждой тренировки.
- Календарь, история тренировок, графики прогресса (вес, тоннаж, 1RM по Epley, бейджи PR).
- Опциональная **умная прогрессия** (авто-предложение увеличить вес в плане при выполнении цели).
- Экспорт истории в CSV и облачный бэкап в Cloudflare R2 (привязка через Firebase Auth по желанию пользователя).

---

### Блок D. Web-компаньон (PWA без установки) и облачная инфраструктура (Railway + Firebase + Cloudflare R2)

Для пользователей, которые **не хотят устанавливать отдельное мобильное приложение** (или хотят редактировать программы с ноутбука/ПК), создаётся полноценный **Web-компаньон (PWA)**, работающий в любом браузере и использующий тот же JSON v2 формат:

- **Визуальный конструктор тренировок в браузере (EN/RU/PL, `kg/lb`):** создание и редактирование любых программ (разминочные сеты, суперсеты, упражнения на время, односторонние, собственный вес, разминка/переход/заминка) + библиотека упражнений.
- **Синхронизация с часами без установки мобильного приложения:** Web-компаньон сохраняет пакет в Railway/R2 и выдаёт **6-значный Sync Code** (или прямой R2 URL) → пользователь 1 раз вводит код в настройках Connect IQ → жмёт `Sync Plan` на часах (`makeWebRequest`, уже реализовано в Фазе 1!).
- **Умный импорт в браузере:** вставка текста программы, загрузка `.fit`-файла, а также опциональный браузерный букмарклет для быстрого экспорта своих тренировок с открытой вкладки `connect.garmin.com` без передачи паролей.
- **Шаринг программ по короткой ссылке** (тренер ↔ клиент или между друзьями через Cloudflare R2).
- **Единый аккаунт (опционально через Firebase Auth):** синхронизация программ между Web-компаньоном, iOS и Android.

| Сервис | Роль в системе |
|---|---|
| **Railway** | Основной бэкенд/API (`POST /v1/sync-bundle`, `GET /v1/sync-bundle/:code`, хостинг Web-компаньона PWA, лендинг + Privacy Policy + Support page). |
| **Cloudflare R2** | S3-совместимое хранилище для файлов, облачных бэкапов дневника, шаринга программ по ссылке и `.fit`/CSV экспортов. |
| **Firebase** | Опционально: Auth (Sign in with Apple / Google) + кросс-девайс синхронизация между Web, iOS и Android. |

---

## 5. Стратегия монетизации, связи Watch ↔ Компаньоны и публикации

### Надёжная связь «Watch-First Hardware Pairing» (без номера телефона и SMS)
- **Аппаратный ID часов (`watchId`):** Connect IQ `System.getDeviceSettings().uniqueIdentifier` (постоянный хэш часов + нашего приложения; не меняется при переустановке).
- **Привязка 1 раз и навсегда:**
  - Часы жмут **«Привязать часы»** → `POST /v1/watch/pair/start` → показывают 6-значный код прямо на экране часов → пользователь 1 раз вводит его в Web / iOS / Android (`POST /v1/watch/pair/claim`).
  - Если запущен iOS/Android компаньон по BLE, пакет `pong` передаёт `watchId` **автоматически без ввода кода**.
- **Двусторонний Cloud Sync + BLE:**
  - Часы тянут планы по `GET /v1/watch/sync?watchId=...` (без ручного ввода кода в настройках Connect IQ) и пушат завершённые логи `POST /v1/watch/log` в облако, если рядом нет мобильного компаньона (история появляется даже в Web-компаньоне).
  - Локальный BLE остаётся быстрым каналом для **Voice Coach 2.0 в наушниках** и оффлайн-синка.

### Монетизация на стороне Garmin Watch App (Компаньоны — 100% бесплатные)
- **iOS, Android и Web компаньоны (`pl.sergiuszmalcew.strengthhud`):** **полностью бесплатны**, без paywall, без подписок и **без упоминания покупок/цен внутри iOS/Android** (100% соответствие Apple App Store Guideline 3.1.1).
- **Garmin Watch App (`Strength HUD`):** разовая покупка **Lifetime Pro**, привязанная навсегда к аппаратному `watchId` (с поддержкой флага сборки `PAID_STORE_BUILD` для нативного платного листинга в Garmin Connect IQ Store при желании):

| Функция | Free (на часах) | Lifetime Pro (привязан к `watchId`, разово) |
|---|---|---|
| Watch App HUD (таймеры, авто-повторы, пауза, откат, FIT) | Да | Да |
| 4 встроенные программы + Free Gym | Навсегда | Да |
| Кастомные программы с компаньона / Web | **3 пробные тренировки** | Безлимит навсегда |
| Сохранение шаблона на часах, двусторонний Cloud Sync | В триале | Безлимит навсегда |
| iOS / Android / Web компаньоны (редактор, дневник, 1RM, Voice Coach) | **100% бесплатно** | **100% бесплатно** |

- **Способы оплаты (без $100/год на старте):**
  - **Web Unlock (Paddle / LemonSqueezy — MoR, ~5% + $0.50):** оплата картой / Apple Pay / Google Pay / BLIK, все налоги и VAT берёт на себя MoR, вебхук `POST /v1/billing/webhook` мгновенно активирует `pro = true` для `watchId`.
  - **Опционально позже — Garmin Native Store (15% + $100/год):** сборка платного `Strength HUD Pro` с `PAID_STORE_BUILD = true` из той же кодовой базы.

### Store-требования перед публикацией
- **Privacy Policy & Support URL** (`/privacy` и `/support` на Railway).
- **Apple App Store:** iOS-компаньон полностью бесплатен (0 ссылок на оплату / 0 цен — строгий compliance 3.1.1), описание `UIBackgroundModes: audio, bluetooth-central` для Voice Coach 2.0.
- **Google Play:** декларация `ForegroundService` (`connectedDevice` + `mediaPlayback`), Data Safety form, закрытое тестирование.
- **Garmin Connect IQ Store:** чёткие AMOLED иконки `60×60`/`65×65`/`70×70` (0 предупреждений `monkeyc -e`), скриншоты под MIP и AMOLED, честная заметка про FIT и ссылки на бесплатные компаньоны.

---

## 6. Поэтапная дорожная карта (Execution Roadmap)

> **Текущий статус:** **Все 5 фаз завершены!** (`v2.0-phase-1` … `v2.0-phase-5`). Продукт полностью собран, протестирован на всех 4 платформах и готов к деплою Railway и публикации в сторах по [store/RELEASE_CHECKLIST.md](./store/RELEASE_CHECKLIST.md).

### Фаза 1 — Фундамент Watch App + Protocol v2 *(ЗАВЕРШЕНА)*
- [x] Спроектировать и зафиксировать спецификацию **Protocol v2** и схему данных планов в [PROTOCOL.md](./companion/PROTOCOL.md).
- [x] Переписать [WorkoutModels.mc](./source/models/WorkoutModels.mc) и [SyncService.mc](./source/services/SyncService.mc): произвольный массив тренировок, шардированный `Application.Storage`, поддержка `timed`, `supersetId`, `warmupSets`, `pending_logs`.
- [x] Заменить личный [DefaultSchedule.mc](./source/data/DefaultSchedule.mc) на 4 универсальных пресета (*Full Body*, *Push*, *Pull*, *Legs*) + расширенный каталог (30 упражнений).
- [x] Вынести 100% UI-строк в `resources/strings/strings.xml` (EN), `resources-rus/strings/strings.xml` (RU), `resources-pol/strings/strings.xml` (PL) + [I18n.mc](./source/utils/I18n.mc).
- [x] Добавить поддержку `kg` / `lb` (`System.getDeviceSettings().weightUnits` + настройка `weightUnits`).
- [x] Обновить [MainWorkoutView.mc](./source/ui/MainWorkoutView.mc) и [ActionMenuDelegate.mc](./source/ui/ActionMenuDelegate.mc): упражнения на время, суперсеты, разминочные подходы, сохранение шаблона на часах, Crash Recovery.
- [x] Обновить [VoicePromptService.mc](./source/services/VoicePromptService.mc) на отправку структурированных `voice_event` (Protocol v2).
- [x] Добавить двусторонний BLE-транспорт (`Communications.registerForPhoneAppMessages`) для приёма чанков планов с `ack` и выгрузки `workout_log`.
- [x] Расширить [manifest.xml](./manifest.xml) (Fenix 7/8, Epix, Forerunner 255/265/570/955/965/970, Venu 3, Enduro 3, MARQ 2 — 44 варианта) и адаптировать шрифты/вёрстку под 240px–454px.
- [x] **DoD Фазы 1 (Сборка):** чистая сборка `monkeyc -e -l 3 -w -r` для **44/44 устройств** без единой ошибки и предупреждения компилятора кода; EN/RU/PL ресурсы проверены в бинарнике `.prg`.

### Фаза 2 — iOS Компаньон (`pl.sergiuszmalcew.strengthhud`) *(ЗАВЕРШЕНА — Тег `v2.0-phase-2`)*
- [x] Обновить `PRODUCT_BUNDLE_IDENTIFIER` в [project.yml](./companion/ios/project.yml) и Xcode-проекте на `pl.sergiuszmalcew.strengthhud`.
- [x] Выделить чистый Swift-пакет `StrengthHudCore`: JSON-хранилище (`WorkoutStore`), библиотека **102 упражнений** (EN/RU/PL), стартовые пресеты и галерея, история + Epley 1RM + PR + CSV + умная прогрессия.
- [x] UI (SwiftUI): *Тренировки (Конструктор + Галерея + Импорт)*, *История и Прогресс (Swift Charts 1RM/PR + CSV)*, *Часы и Голос (BLE Sync v2, Voice Coach 2.0 + фильтры событий)*.
- [x] Реализация **Protocol v2** (`ProtocolV2Engine` + [GarminCompanionManager.swift](./companion/ios/StrengthHudCompanion/Services/GarminCompanionManager.swift)): чанкованная Half-Duplex отправка с `ack` и ретраями, приём `voice_event` (локализованный TTS EN/RU/PL + Audio Ducking), приём `workout_log` с авто `log_ack`.
- [x] Импорт программ из текста, бинарных Garmin `.fit`-файлов и JSON (v2/v1) + экспорт/шаринг.
- [x] Локализация EN/RU/PL (`Localizable.strings` — 78 ключей, 100% паритет).
- [x] **DoD Фазы 2 (Сборка и тесты):** `swift test` — **9/9 XCTest PASS (0 failures)**; `xcodebuild -destination 'generic/platform=iOS' build` — **`BUILD SUCCEEDED`** с `ConnectIQ 1.8.0` и `pl.sergiuszmalcew.strengthhud`.

### Фаза 3 — Android Компаньон (`pl.sergiuszmalcew.strengthhud`) *(ЗАВЕРШЕНА — Тег `v2.0-phase-3`)*
- [x] Обновить `namespace` и `applicationId` в [build.gradle.kts](./companion/android/app/build.gradle.kts) и пакетах Kotlin на `pl.sergiuszmalcew.strengthhud` (AGP 9.5.3, Kotlin/Compose 2.4.21, Gradle 9.8.2).
- [x] Реализовать полный паритет ядра (`core/`): 102 упражнения (EN/RU/PL), `WorkoutStore` (атомарное JSON-хранилище, Smart Progression, Epley 1RM, PR, CSV), `WorkoutImporter` (текст, бинарный `.fit`, JSON v2/v1), `VoicePhraseBuilder` (EN/RU/PL).
- [x] Реализовать **Protocol v2** в `ProtocolV2Engine.kt` и [GarminCompanionService.kt](./companion/android/app/src/main/java/pl/sergiuszmalcew/strengthhud/service/GarminCompanionService.kt) (`ForegroundService` `connectedDevice|mediaPlayback`) со строгой Half-Duplex очередью (защита от Android BLE collision).
- [x] Реализовать 3-вкладочный Jetpack Compose Material 3 UI (`WorkoutsScreen`, `WorkoutEditorScreen`, `HistoryScreen` с графиком 1RM, `WatchVoiceScreen` с мастером отключения оптимизации батареи + Audio Ducking).
- [x] Локализация EN/RU/PL (`values`, `values-ru`, `values-pl` — 62 ключа, 100% паритет).
- [x] **DoD Фазы 3 (Сборка и тесты):** `gradle testDebugUnitTest assembleDebug` — **9/9 JUnit PASS (0 failures, 0.058s)** + собран рабочий `app-debug.apk` (15 MB).

### Фаза 4 — Web-компаньон (PWA без установки) + Sync API (Railway + R2 + Firebase) *(ЗАВЕРШЕНА — Тег `v2.0-phase-4`)*
- [x] Реализован zero-dependency бэкенд Sync API для **Railway** (`companion/web/src/server.mjs`, `Dockerfile`, `railway.json`) + интеграция с **Cloudflare R2** (AWS SigV4 `R2StorageAdapter`) и Railway Volume (`FileStorageAdapter`): `POST/GET /v1/sync-bundle/:code` (`< 7800 B`), `GET /v1/share/:code`, `/privacy` и `/support`.
- [x] Разработан **Web-компаньон (PWA)** (`companion/web/public/`, Service Worker, EN/RU/PL, `kg/lb`): визуальный конструктор формата v2, индикатор бюджета байт `< 7800 B`, генерация **6-значного Sync Code**, импорт текста / бинарных Garmin `.fit` (Msg 26/27) / JSON v2 & v1, шаринг ссылкой `?share=CODE`.
- [x] Подключён опциональный **Firebase Auth** (`firebaseAuth.mjs`, RS256 JWKS) для `/v1/user/backup` + добавлен **Cloud Sync Code Fallback** в iOS (`CloudSyncClient.swift`) и Android (`CloudSyncClient.kt`) компаньоны.
- [x] **DoD Фазы 4 (Тесты и сборки):** `node --test` — **8/8 PASS**; `swift test` — **10/10 PASS** + `xcodebuild` PASS; `gradle testDebugUnitTest assembleDebug` — **10/10 PASS**; `verify_resources.py` — **PASS**.

### Фаза 5 — Watch-First Pairing, монетизация на часах (Lifetime Pro) и релиз *(ЗАВЕРШЕНА — Тег `v2.0-phase-5`)*
- [x] Реализован **Watch-First Hardware Pairing** (`uniqueIdentifier` → `POST /v1/watch/pair/start` → 6-значный код на экране часов → `POST /v1/watch/pair/claim` в Web/iOS/Android + авто-линк через BLE `pong.watchId`).
- [x] Реализован двусторонний Cloud Sync: `GET /v1/watch/sync?watchId=...` (планы + лицензия) и `POST /v1/watch/log` + `GET /v1/workspace/:id/logs` (облачная история тренировок + CSV в Web-компаньоне).
- [x] Реализована **монетизация на стороне Garmin Watch App** (`LicenseService.mc`: 4 встроенных плана + Free Gym бесплатно навсегда + 3 пробные кастомные тренировки → Lifetime Pro по `watchId` через HMAC-SHA256 вебхук `POST /v1/billing/webhook` + флаг `PAID_STORE_BUILD`; iOS/Android компаньоны 100% бесплатны и прошли авто-аудит Apple 3.1.1).
- [x] Сгенерированы пиксель-точные AMOLED иконки (`54/60/65/70px`) с **0 предупреждений `monkeyc -e`** на 44/44 устройствах и создан релизный пакет [store/RELEASE_CHECKLIST.md](./store/RELEASE_CHECKLIST.md).
- [x] **DoD Фазы 5:** `monkeyc -e` 44/44 (0 warning), `13/13` Watch VM (`fenix7x` & `venu3`), `11/11` Node API, `10/10` iOS XCTest + `xcodebuild`, `10/10` Android JUnit + APK, `verify_resources.py` + Apple 3.1.1 аудит — **ALL PASS**.
