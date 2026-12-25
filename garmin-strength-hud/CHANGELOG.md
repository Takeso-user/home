# Strength HUD v2.0 — Changelog & Verification Log

> Единый журнал прогресса по фазам разработки **Strength HUD v2.0** (`pl.sergiuszmalcew.strengthhud`). Каждая завершённая фаза фиксируется аннотированным Git-тегом `v2.0-phase-N`.

---

## Индекс фаз и Git-тегов

| Фаза | Git-тег | Статус | Краткий итог |
|---|---|---|---|
| **Фаза 1: Watch App + Protocol v2** | `v2.0-phase-1` | **Готово** | Универсальный Watch App, Protocol v2 BLE, EN/RU/PL, `kg/lb`, 44 устройства, 12/12 юнит-тестов + статический валидатор. |
| **Фаза 2: iOS Компаньон** | `v2.0-phase-2` | **Готово** | `pl.sergiuszmalcew.strengthhud`, SwiftUI 3 вкладки, 102 упражнения, BLE Sync v2, Voice Coach 2.0, 1RM/Charts/CSV, импорт текста/`.fit`/JSON, 9/9 XCTest + `xcodebuild` iOS PASS. |
| **Фаза 3: Android Компаньон** | `v2.0-phase-3` | **Готово** | `pl.sergiuszmalcew.strengthhud`, Jetpack Compose M3 (3 вкладки), 102 упр., Half-Duplex BLE v2, Voice Coach 2.0, Battery Wizard, 9/9 JUnit + `app-debug.apk` PASS. |
| **Фаза 4: Web-компаньон (PWA) + Backend** | `v2.0-phase-4` | **Готово** | Zero-dependency Node.js Sync API (Railway) + Cloudflare R2 SigV4 + Firebase Auth + Web Companion PWA (EN/RU/PL, `kg/lb`, 6-char Sync Code) + `/privacy` & `/support` + Cloud Sync fallback в iOS/Android. 8/8 Node + 10/10 XCTest + 10/10 JUnit PASS. |
| **Фаза 5: Watch-First Pairing, Watch Pro и Релиз** | `v2.0-phase-5` | **Готово** | Аппаратная привязка `watchId` + 6-значный Pair Code + BLE auto-link, облачные логи часов, Watch-side Lifetime Pro (`LicenseService` + HMAC webhook, 100% бесплатные компаньоны — Apple 3.1.1 audit PASS), 44/44 устройств **0 warning**, 13 Watch + 11 Web + 10 iOS + 10 Android PASS, релизный пакет сторов. |

---

## Фаза 5 — Watch-First Pairing, монетизация на часах и релизный пакет (`v2.0-phase-5`)

**Дата:** 2026-12-25  
**Ветка:** `v2-extending-functionality-plus-comagion-apps`

### Что сделано
1. **Watch-First Hardware Pairing & Bidirectional Cloud Sync (v2.1 — [PROTOCOL.md](./companion/PROTOCOL.md)):**
   - **Watch App ([LicenseService.mc](./source/services/LicenseService.mc), [SyncService.mc](./source/services/SyncService.mc), [PairWatchView.mc](./source/ui/PairWatchView.mc), [LaunchMenuDelegate.mc](./source/ui/LaunchMenuDelegate.mc)):**
     - Постоянный аппаратный ID часов (`System.getDeviceSettings().uniqueIdentifier` → `watchId`) передаётся в BLE `pong` (для авто-привязки без ввода кодов в iOS/Android) и в HTTPS-запросах к Railway.
     - Пункт меню **«Pair Watch / Привязать часы / Paruj zegarek»** запрашивает 6-значный `pairCode` (`POST /v1/watch/pair/start`) и показывает его крупно на экране часов.
     - `Sync Plan` теперь автоматически тянет планы по `GET /v1/watch/sync?watchId=...` (без ручного ввода кода в настройках Connect IQ, с сохранением обратной совместимости с `syncCode`/`scheduleUrl`).
     - После тренировки часы автоматически выгружают `workout_log` в облако (`POST /v1/watch/log`), чтобы Web-пользователи без мобильного приложения получали историю тренировок.
2. **Монетизация на стороне Garmin Watch App + 100% бесплатные компаньоны (Apple 3.1.1 compliant):**
   - **Watch App (`LicenseService.mc`):** 4 встроенных плана + Free Gym **бесплатно навсегда** + **3 пробные кастомные тренировки** → **Lifetime Pro** навсегда по `watchId` (с флагом сборки `PAID_STORE_BUILD` для опционального платного листинга в Garmin Native Store).
   - **Railway Sync API & Web Companion ([server.mjs](./companion/web/src/server.mjs), [index.html](./companion/web/public/index.html), [app.mjs](./companion/web/public/app.mjs)):**
     - Эндпоинты `/v1/watch/pair/start`, `/v1/watch/pair/claim`, `/v1/watch/sync`, `/v1/watch/log`, `/v1/workspace/:id/{plans,logs}`, `/v1/watch/license`, `/v1/config` и HMAC-SHA256 вебхук `/v1/billing/webhook` (LemonSqueezy / Paddle MoR).
     - В Web-компаньоне добавлены: ввод 6-значного Pair Code, просмотр облачной истории тренировок с экспортом CSV и кнопка разблокировки Watch Lifetime Pro (строго только в Web!).
   - **iOS & Android Компаньоны:** 100% бесплатные, 0 упоминаний цен/покупок, добавлена поддержка `pong.watchId` (BLE авто-привязка) и ввод 6-значного Pair Code (`CloudSyncClient.swift` / `CloudSyncClient.kt`, iOS 88 ключей, Android 71 ключ EN/RU/PL).
3. **AMOLED-ассеты и релизный пакет сторов:**
   - Сгенерированы пиксель-точные иконки запуска `54×54`, `60×60`, `65×65`, `70×70` (`resources-round-*` + `resources-icon-*` в [monkey.jungle](./monkey.jungle)) — **полностью устранены все предупреждения масштабирования на 44/44 устройствах**.
   - Подготовлен [store/RELEASE_CHECKLIST.md](./store/RELEASE_CHECKLIST.md) (описания EN/RU/PL для Connect IQ, App Store, Google Play; App Review Notes для `UIBackgroundModes` и 3.1.1; Data Safety; инструкция деплоя Railway + R2 + Paddle/LemonSqueezy).

### Результаты верификации и тестов
| Проверка | Команда / Инструмент | Результат |
|---|---|---|
| **Сборка Garmin `.iq` (все 44 устройства)** | `monkeyc -e -l 3 -w -r` | **PASS** — `44 OUT OF 44 DEVICES BUILT`, **0 ошибок, 0 предупреждений** |
| **Юнит-тесты Watch (`fenix7x` & `venu3`)** | `monkeydo ... -t` | **PASS** — `PASSED (passed=13, failed=0, errors=0)` на обоих устройствах |
| **Тесты Web / Sync API + Pairing + Webhook** | `node --test companion/web/test/sync-api.test.mjs` | **PASS** — `tests 11, pass 11, fail 0` (190ms) |
| **iOS `StrengthHudCore` + App (`arm64`)** | `swift test` + `xcodebuild` | **PASS** — `10/10 XCTest` + `** BUILD SUCCEEDED **` |
| **Android JUnit + APK** | `gradle testDebugUnitTest assembleDebug --offline` | **PASS** — `10/10 JUnit` + `BUILD SUCCESSFUL` |
| **Статический валидатор + аудит Apple 3.1.1** | `python3 scripts/verify_resources.py` | **PASS** — Watch (198) + iOS (88) + Android (71) + Web (15) + AMOLED иконки + **29 файлов iOS/Android чисты от ссылок на оплату** |

---

## Фаза 4 — Web-компаньон (PWA) + Sync API (Railway + R2 + Firebase) (`v2.0-phase-4`)

**Дата:** 2026-12-25  
**Ветка:** `v2-extending-functionality-plus-comagion-apps`

### Что сделано
1. **Sync API для Railway (`companion/web/src/`):**
   - `server.mjs`: zero-dependency Node.js (>=20) HTTP-сервер с эндпоинтами `GET /health`, `POST /v1/sync-bundle` (генерация/обновление 6-значного Sync Code по `X-Edit-Token`), `GET /v1/sync-bundle/:code` (точный контракт Garmin Connect IQ `SyncService.mc`, гарантированно `< 7800 B`), `GET /v1/share/:code` (шаринг программ ссылкой), `GET/POST /v1/user/backup` (опциональный Firebase Auth Bearer token).
   - `schema.mjs`: валидатор и нормализатор v2/v1 JSON, автоматическое сжатие каталога под лимит 8 КБ Connect IQ, недвусмысленный алфавит кода (`2-9`, `A-Z` без `0/O/1/I/L`).
   - `storage.mjs`: zero-dependency AWS SigV4 клиент для **Cloudflare R2** (`R2StorageAdapter`), атомарный локальный адаптер для Railway Volume (`FileStorageAdapter`) и `MemoryStorageAdapter` для тестов.
   - `firebaseAuth.mjs`: нативная RS256 верификация Firebase ID токенов через Google JWKS (`node:crypto`).
   - Конфигурация деплоя: `Dockerfile`, `railway.json`, `.env.example`.
2. **Web-компаньон (PWA без установки приложения) + legal-страницы (`companion/web/public/`):**
   - Адаптивный веб-конструктор (`index.html`, `styles.css`, `app.mjs`, `importer.mjs`, `manifest.webmanifest`, `sw.js`) с оффлайн-кешем Service Worker, локализацией **EN / RU / PL** и переключением **`kg` / `lb`**.
   - Полный паритет формата v2: конструктор тренировок (разминочные подходы, суперсеты, упражнения на время, односторонние, собственный вес), индикатор лимита `< 7800 B` в реальном времени, генерация **6-значного Sync Code**, авто-импорт по `?share=CODE`, импорт текста / бинарных Garmin `.fit` (Msg 26 & 27) / JSON v2 & v1.
   - Store-compliant страницы [`/privacy`](./companion/web/public/privacy.html) и [`/support`](./companion/web/public/support.html).
3. **Интеграция Cloud Sync Code (Fallback) в мобильные компаньоны:**
   - **iOS:** добавлен `CloudSyncClient.swift` в `StrengthHudCore` + секция Cloud Sync Code (Fallback) в `WatchVoiceTabView.swift` + EN/RU/PL локализация (85 ключей).
   - **Android:** добавлен `CloudSyncClient.kt` в `core/` + карточка Cloud Sync Code (Fallback) в `WatchVoiceScreen.kt` + EN/RU/PL локализация (68 ключей).

### Результаты верификации и тестов
| Проверка | Команда / Инструмент | Результат |
|---|---|---|
| **Интеграционные и юнит-тесты Web/Sync API** | `node --test companion/web/test/sync-api.test.mjs` | **PASS** — `tests 8, pass 8, fail 0` (128ms): `/health`, Sync Code `< 7800 B`, `X-Edit-Token`, v1/v2 & auto-trim, Firebase Auth backup, Cloudflare R2 SigV4 + FileStorage, Text/FIT importer, `/privacy` & `/support` |
| **Юнит-тесты iOS `StrengthHudCore`** | `swift test --package-path companion/ios/StrengthHudCore` | **PASS** — `Executed 10 tests, with 0 failures` (0.011s) |
| **Сборка iOS App (`arm64`)** | `xcodebuild -scheme StrengthHudCompanion -destination generic/platform=iOS build` | **PASS** — `** BUILD SUCCEEDED **` |
| **Юнит-тесты и сборка Android** | `gradle testDebugUnitTest assembleDebug --offline` | **PASS** — `tests="10" failures="0"` (0.052s) + `BUILD SUCCESSFUL` |
| **Статический валидатор контрактов** | `python3 scripts/verify_resources.py` | **PASS** — Watch (188) + iOS (85) + Android (68) + Web (15 файлов + legal) + UUID + Bundle/App ID |

---

## Фаза 3 — Android Компаньон (`v2.0-phase-3`)

**Дата:** 2026-12-25  
**Application ID:** `pl.sergiuszmalcew.strengthhud`  
**Ветка:** `v2-extending-functionality-plus-comagion-apps`

### Что сделано
1. **Миграция пакета и современный стек сборки ([build.gradle.kts](./companion/android/app/build.gradle.kts), [AndroidManifest.xml](./companion/android/app/src/main/AndroidManifest.xml)):**
   - Перенос `namespace` и `applicationId` с `com.strengthhud.companion` на **`pl.sergiuszmalcew.strengthhud`** (удалён старый пакет).
   - Обновлена конфигурация под AGP `9.5.3` + Kotlin/Compose `2.4.21` + Gradle `9.8.2` + `ciq-companion-app-sdk:2.3.0`, добавлены разрешения `FOREGROUND_SERVICE_MEDIA_PLAYBACK` и `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.
2. **Полный паритет бизнес-логики с iOS (`pl.sergiuszmalcew.strengthhud.core`):**
   - `WorkoutModels.kt`, `BuiltInCatalog.kt` (**102 упражнения** EN/RU/PL + 4 стартовых плана + 2 шаблона галереи), `VoicePhraseBuilder.kt` (Voice Coach 2.0 EN/RU/PL).
   - `ProtocolV2Engine.kt`: строгая последовательная Half-Duplex очередь (`txInFlight` + `txQueue`) для защиты от Android Connect IQ BLE коллизий («IQ!»-крашей), чанкованная отправка с `ack` и 3 ретраями, авто-запрос оффлайн-логов по `pong` и авто-отправка `log_ack`.
   - `WorkoutImporter.kt`: импорт текста (EN/RU/PL, суперсеты, `timed`, `BW`, `kg`/`lb`), нативный бинарный парсер Garmin `.fit` Workout (Msg 26/27) и JSON v2/v1.
   - `WorkoutStore.kt`: атомарное JSON-хранилище (`store_v2.json`), Smart Progression (`+2.5kg`/`+5lb`), Epley 1RM, PR, CSV экспорт.
3. **Фоновый сервис и Jetpack Compose Material 3 UI:**
   - `GarminCompanionService.kt` (`connectedDevice|mediaPlayback`) + `VoiceSpeaker.kt` (`AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`, выбор скорости речи и локали).
   - `MainActivity.kt` + 4 экрана Compose (`WorkoutsScreen.kt`, `WorkoutEditorScreen.kt`, `HistoryScreen.kt` с графиком 1RM на Canvas и экспортом CSV, `WatchVoiceScreen.kt` с мастером отключения оптимизации батареи для Samsung/Xiaomi/Pixel).
   - Локализация EN / RU / PL (`values`, `values-ru`, `values-pl` — 62 ключа, 100% паритет).

### Результаты верификации и тестов
| Проверка | Команда / Инструмент | Результат |
|---|---|---|
| **Юнит-тесты JUnit** | `gradle testDebugUnitTest` | **PASS** — `tests="9" skipped="0" failures="0" errors="0"` (0.058s) |
| **Сборка Android Debug APK** | `gradle assembleDebug` | **PASS** — `BUILD SUCCESSFUL`, создан `app-debug.apk` (15 MB) |
| **Статический валидатор ресурсов** | `python3 scripts/verify_resources.py` | **PASS** — Watch (188) + iOS (79) + **Android (62 ключа EN/RU/PL)** + UUID + `applicationId` |

---

## Фаза 2 — iOS Компаньон (`v2.0-phase-2`)

**Дата:** 2026-12-25  
**Bundle ID:** `pl.sergiuszmalcew.strengthhud`  
**Ветка:** `v2-extending-functionality-plus-comagion-apps`

### Что сделано
1. **Выделенный кросс-тестируемый Swift-пакет `StrengthHudCore` (`companion/ios/StrengthHudCore/`):**
   - `WorkoutModels.swift`: полные модели v2 (`WorkoutPlan`, `PlannedExercise`, `CatalogExercise`, `WorkoutLog`, `CompletedSetLog`, `WeightUnitPref`, `AppLanguage`, `VoiceEventPayload`, `VoiceEventFilter`, Epley 1RM).
   - `BuiltInCatalog.swift`: **102 упражнения** по 7 группам мышц с локализацией EN/RU/PL + 4 стартовых плана + 2 шаблона галереи (5×5, Upper Body).
   - `ProtocolV2Engine.swift`: Half-Duplex BLE-движок (`sync_begin` → `sync_plan` × N → `sync_catalog` × M → `sync_end` с ожиданием `ack` и ретраями до 3 раз), обработка `pong` с авто-запросом оффлайн-логов, приём `voice_event` (+ обратная совместимость с v1 `voice_prompt`), приём `workout_log` с авто-отправкой `log_ack`, экспорт v2 `schedule.json`.
   - `VoicePhraseBuilder.swift`: генератор естественных голосовых фраз Voice Coach 2.0 на **EN / RU / PL** для всех 13+ событий с учётом `kg`/`lb`.
   - `WorkoutImporter.swift`: парсер произвольного текста (EN/RU/PL, кириллица `х`, `kg`/`lb`/`BW`, суперсеты `A1`/`A2`, `timed`, `rest`, `1-arm`), нативный бинарный парсер Garmin `.fit` Workout (Global Msg 26 & 27) и парсер JSON v2/v1.
   - `WorkoutStore.swift`: JSON-хранилище, CRUD программ и кастомных упражнений, идемпотентный приём `WorkoutLog`, умная прогрессия весов (`+2.5 kg` / `+5 lb`), графики прогресса, PR (макс. вес и расчётный 1RM), экспорт в CSV.
2. **iOS SwiftUI приложение (`companion/ios/StrengthHudCompanion/`):**
   - Обновлён [project.yml](./companion/ios/project.yml) и перегенерирован `StrengthHudCompanion.xcodeproj` (`xcodegen`) с `PRODUCT_BUNDLE_IDENTIFIER = pl.sergiuszmalcew.strengthhud`, URL scheme `strengthhud-ciq`, `ConnectIQ 1.8.0`, `StrengthHudCore` и `CFBundleLocalizations: [en, ru, pl]`.
   - [GarminCompanionManager.swift](./companion/ios/StrengthHudCompanion/Services/GarminCompanionManager.swift) и [VoiceSpeaker.swift](./companion/ios/StrengthHudCompanion/Services/VoiceSpeaker.swift): адаптер `ConnectIQ` 1.8.0 ↔ `ProtocolV2Engine`, Audio Ducking в фоне, выбор премиальных голосов и тест озвучки.
   - 3-вкладочный интерфейс: [WorkoutsTabView.swift](./companion/ios/StrengthHudCompanion/Views/WorkoutsTabView.swift) + [WorkoutEditorView.swift](./companion/ios/StrengthHudCompanion/Views/WorkoutEditorView.swift) (конструктор, библиотека 102 упр., кастомные упр., галерея, импорт текста/`.fit`/JSON, экспорт JSON), [HistoryTabView.swift](./companion/ios/StrengthHudCompanion/Views/HistoryTabView.swift) (дневник, Swift Charts 1RM, PR-карточки, CSV), [WatchVoiceTabView.swift](./companion/ios/StrengthHudCompanion/Views/WatchVoiceTabView.swift) (подключение часов, BLE-синк с прогресс-баром, Voice Coach 2.0, фильтры событий, настройки).
   - Полная локализация EN / RU / PL (`Resources/{en,ru,pl}.lproj/Localizable.strings` — 79 ключей в каждом языке).

### Результаты верификации и тестов
| Проверка | Команда / Инструмент | Результат |
|---|---|---|
| **Юнит-тесты `StrengthHudCore`** | `swift test --package-path companion/ios/StrengthHudCore` | **PASS** — `Executed 9 tests, with 0 failures` (0.011s): единицы, каталог 102 упр., Protocol v2 chunked sync + retry, inbound pong/voice/log + auto `log_ack`, Voice Coach EN/RU/PL, парсер текста, бинарный `.fit` парсер, JSON roundtrip, Store + Smart Progression + Epley 1RM + CSV |
| **Сборка iOS App (`arm64`)** | `xcodebuild -scheme StrengthHudCompanion -destination 'generic/platform=iOS' build` | **PASS** — `** BUILD SUCCEEDED **` (`ConnectIQ 1.8.0` + `StrengthHudCore`, Bundle ID `pl.sergiuszmalcew.strengthhud`) |
| **Статический валидатор ресурсов** | `python3 scripts/verify_resources.py` | **PASS** — 188 ключей Watch EN/RU/PL + **79 ключей iOS EN/RU/PL** + единый UUID + Bundle ID |

---

## Фаза 1 — Фундамент Watch App + Protocol v2 (`v2.0-phase-1`)

**Дата:** 2026-12-25  
**Ветка:** `v2-extending-functionality-plus-comagion-apps`  
**Коммиты:**
- `3903a45` — `feat(garmin-strength-hud): implement Phase 1 (Protocol v2, sharded storage, i18n EN/RU/PL, kg/lb, supersets, timed/warmup sets, 44 devices)`
- `d38916e` — `test(garmin-strength-hud): add 12 Toybox.Test unit tests and static i18n/schema/contract validator`

### Что сделано
1. **Спецификация и реализация Protocol v2 ([PROTOCOL.md](./companion/PROTOCOL.md), [SyncService.mc](./source/services/SyncService.mc), [VoicePromptService.mc](./source/services/VoicePromptService.mc)):**
   - Двусторонний Half-Duplex BLE-обмен (`registerForPhoneAppMessages` + `Communications.transmit`): `ping`/`pong`, `sync_begin` → `sync_plan` → `sync_catalog` → `sync_end` с обязательным `ack` на каждый пакет.
   - Шардированное хранилище `Application.Storage`: `idx_workouts`, `plan_<id>`, `cat_<n>`, `w_<exId>`, `pending_log_ids` + `log_<id>`, `crash_checkpoint`.
   - Автоматическая миграция legacy v1 кеша и обратная совместимость HTTPS-синхронизации (`scheduleUrl` + новый 6-значный `syncCode` / `apiBaseUrl`).
   - Очередь оффлайн-логов тренировок (до 5 сессий с FIFO-вытеснением и удалением по `log_ack`).
   - Voice Coach 2.0: отправка компактных структурированных `voice_event` вместо готовых русских строк.
2. **Универсальные модели, пресеты и новый функционал движка ([WorkoutModels.mc](./source/models/WorkoutModels.mc), [DefaultSchedule.mc](./source/data/DefaultSchedule.mc), [MainWorkoutView.mc](./source/ui/MainWorkoutView.mc), [ActionMenuDelegate.mc](./source/ui/ActionMenuDelegate.mc)):**
   - Замена захардкоженных 6 личных дней на 4 универсальных шаблона (*Full Body A*, *Push*, *Pull*, *Legs & Core*) + 30 упражнений в каталоге + обновлённый [schedule.json](./schedule.json) (v2).
   - **Разминочные подходы (`warmupSets`):** отдельный цвет сегментов кольца, не идут в рабочий тоннаж, не перезаписывают рабочий вес и автоматически восстанавливают `plannedWeightKg` на 1-й рабочий подход.
   - **Упражнения на время (`timed`, `targetSec`):** обратный отсчёт подхода с виброоткликом на `00:10` / `00:00` и красным перебором, без запуска акселерометра.
   - **Суперсеты (`supersetId`):** чередование упражнений группы без паузы и отдых в конце раунда с авто-возвратом к первому упражнению группы.
   - **Локальное сохранение шаблона** прямо с часов («Save Template») и **Crash Recovery** (авто-чекпоинт с восстановлением при старте в [LaunchMenuView.mc](./source/ui/LaunchMenuView.mc) / [LaunchMenuDelegate.mc](./source/ui/LaunchMenuDelegate.mc)).
3. **Локализация EN / RU / PL и единицы `kg` / `lb`:**
   - 100% строк UI вынесены в [resources/strings/strings.xml](./resources/strings/strings.xml) (EN), [resources-rus/strings/strings.xml](./resources-rus/strings/strings.xml) (RU), [resources-pol/strings/strings.xml](./resources-pol/strings/strings.xml) (PL) + [I18n.mc](./source/utils/I18n.mc).
   - Автоматический и ручной выбор `kg` / `lb` (`Auto / kg / lb`) с округлением без дрейфа (`0.5 lb` / `0.1 kg`) и адаптивными шагами меню (`±1/2.5/5/10 kg` vs `±2.5/5/10/20 lb`).
4. **Мульти-девайс поддержка ([manifest.xml](./manifest.xml)):**
   - Поддержка **44 вариантов устройств** (Fenix 7/7S/7X/Pro, Fenix 8 AMOLED/Solar, Epix 2/Pro, Forerunner 255/265/570/955/965/970, Venu 3/3S, Enduro 3, MARQ 2) с пропорциональной вёрсткой под `240px–454px`.

### Результаты верификации и тестов
| Проверка | Команда / Инструмент | Результат |
|---|---|---|
| **Сборка Release `.iq` (все устройства)** | `monkeyc -e -l 3 -w -r` | **PASS** — `44 OUT OF 44 DEVICES BUILT` (0 ошибок, 0 предупреждений кода; лишь стандартное масштабирование иконки `40×40` на AMOLED — запланировано в Фазе 5) |
| **Юнит-тесты VM (`fenix7x`, 280px MIP)** | `monkeydo bin/StrengthHUD-tests.prg fenix7x -t` | **PASS** — `PASSED (passed=12, failed=0, errors=0)` |
| **Юнит-тесты VM (`venu3`, 454px AMOLED)** | `monkeydo bin/StrengthHUD-tests-venu3.prg venu3 -t` | **PASS** — `PASSED (passed=12, failed=0, errors=0)` |
| **Статический валидатор i18n/схемы/UUID** | `python3 scripts/verify_resources.py` | **PASS** — 188 ключей EN=RU=PL, 155 ссылок `Rez.Strings`, `schedule.json` v2 (2680 B), единый UUID |
| **Проверка локализаций в бинарнике** | Поиск UTF-8 строк в `StrengthHUD.prg` | **PASS** — EN, RU, PL строки присутствуют в `.prg` |

### Найденные и исправленные баги в ходе тестирования
- **Коллизия `logId` при сохранении двух логов за 1 секунду:** добавлен монотонный счётчик `_logSeq` в `SyncService.enqueueWorkoutLog` (`log_<ts>_<seq>`).
- **Блокирующее окно ADB в CIQ Simulator при вызове `Communications.transmit` в юнит-тестах:** добавлен инжектируемый `setBleTestSink(...)` в `SyncService`, что одновременно убрало popup симулятора и позволило тестам проверять точный wire-формат исходящих `pong`, `ack`, `voice_event` и `workout_log`.
- **Таймер симулятора в DSP-тесте `RepCounter`:** синтетические временные метки привязаны к `System.getTimer() + 2000`, добавлена проверка анти-дребезга `< 800 ms`.
