# Strength HUD — Cross-Platform BLE Protocol v2 (Watch ↔ iOS & Android)

Единый двусторонний протокол между часами **Garmin (`Strength HUD`)** и мобильным приложением-компаньоном (**iOS** / **Android**) через официальный Garmin Connect IQ Mobile SDK.

---

## 1. Идентификаторы приложения
- **Product Name**: `Strength HUD`
- **Bundle ID / Application ID (iOS & Android)**: `pl.sergiuszmalcew.strengthhud`
- **Watch App UUID (`manifest.xml`)**: `8e3f9a1c-4d2b-47e5-a16c-9b8f2e4d7c10`
- **iOS Custom URL Scheme**: `strengthhud-ciq`
- **Protocol Version**: `2` (`"v": 2`)
- **Transport**:
  - Watch → Phone: `Communications.transmit(payload, null, listener)`
  - Phone → Watch: `Communications.registerForPhoneAppMessages(callback)` ↔ `ConnectIQ.sendMessage(...)`
- **Watch Audio Policy**: на часах используется **только вибрация** (`Attention.vibrate`), вся речь генерируется и озвучивается телефоном на языке пользователя поверх музыки (Audio Ducking).

---

## 2. Half-Duplex Flow Control (Защита от BLE-коллизий на Android и iOS)

Garmin Mobile SDK на Android может вызывать сбой («IQ!») при одновременной встречной передаче больших пакетов, а на iOS очередь CoreBluetooth теряет пакеты при спаме без подтверждения. Поэтому Protocol v2 использует строгий **Half-Duplex + Chunking + ACK**:

1. Максимальный размер одного BLE-сообщения: **≤ 3.5 КБ** (1 тренировка = 1 сообщение `sync_plan`; каталог разбивается на чанки по **15 упражнений**).
2. Во время передачи плана (`sync_begin` → `sync_plan` × N → `sync_catalog` × M → `sync_end`) телефон отправляет следующий пакет **только после получения `ack`** с совпадающими `syncId` и `seq` (таймаут ожидания `ack` на телефоне: **5 сек**, до **3 повторов**).
3. Во время активной входящей синхронизации часы приостанавливают отправку фоновых `workout_log` до завершения `sync_end` (или таймаута 15 сек).
4. Все веса в протоколе передаются в **килограммах (`Float`)** как канонической единице. Конвертация в `lb` происходит на уровне отображения UI.

---

## 3. Сообщения Phone → Watch

### 3.1 `ping` — Проверка связи и состояния часов
```json
{
  "v": 2,
  "type": "ping",
  "ts": 1798214000
}
```

### 3.2 `sync_begin` — Старт синхронизации программ
```json
{
  "v": 2,
  "type": "sync_begin",
  "syncId": "s_1798214000",
  "seq": 0,
  "planCount": 4,
  "catChunks": 2,
  "defaultRestSec": 90,
  "transitionRestSec": 120,
  "warmupSec": 0,
  "cooldownSec": 0,
  "unitPref": "auto"
}
```
- `unitPref`: `"auto"` | `"kg"` | `"lb"` (опционально обновляет предпочтение единиц на часах).

### 3.3 `sync_plan` — Передача одной тренировки
```json
{
  "v": 2,
  "type": "sync_plan",
  "syncId": "s_1798214000",
  "seq": 1,
  "plan": {
    "id": "push_a",
    "title": "Push A",
    "warmupSec": 300,
    "cooldownSec": 0,
    "transitionRestSec": 120,
    "exercises": [
      {
        "id": "bench_press",
        "name": "Bench Press",
        "group": "Chest",
        "sets": 4,
        "warmupSets": 1,
        "reps": 10,
        "weight": 60.0,
        "restSec": 90,
        "uni": false,
        "bw": false,
        "timed": false,
        "targetSec": 0,
        "ss": ""
      },
      {
        "id": "plank",
        "name": "Plank",
        "group": "Core",
        "sets": 3,
        "warmupSets": 0,
        "reps": 1,
        "weight": 0.0,
        "restSec": 60,
        "uni": false,
        "bw": true,
        "timed": true,
        "targetSec": 60,
        "ss": "A"
      }
    ]
  }
}
```
- `sets`: количество **рабочих** подходов (`1..20`).
- `warmupSets`: количество **разминочных** подходов перед рабочими (`0..5`). Не идут в рабочий тоннаж и не перезаписывают сохранённый рабочий вес.
- `timed` / `targetSec`: если `timed == true`, подход идёт по обратному отсчёту `targetSec` секунд (без акселерометра).
- `ss`: идентификатор группы суперсета (например, `"A"`, `"B"` или `""` если обычное упражнение).

### 3.4 `sync_catalog` — Чанк каталога упражнений (до 15 шт)
```json
{
  "v": 2,
  "type": "sync_catalog",
  "syncId": "s_1798214000",
  "seq": 5,
  "chunkIdx": 0,
  "items": [
    {
      "id": "bench_press",
      "name": "Bench Press",
      "group": "Chest",
      "weight": 60.0,
      "uni": false,
      "bw": false,
      "timed": false,
      "targetSec": 0
    }
  ]
}
```

### 3.5 `sync_end` — Атомарная фиксация синхронизации
```json
{
  "v": 2,
  "type": "sync_end",
  "syncId": "s_1798214000",
  "seq": 7,
  "planIds": ["push_a", "pull_a", "legs_a", "full_body"]
}
```
Часы сохраняют индекс `idx_workouts`, удаляют устаревшие ключи `plan_<oldId>`, обновляют UI и отвечают `ack`.

### 3.6 `log_ack` — Подтверждение сохранения лога тренировки в Компаньоне
```json
{
  "v": 2,
  "type": "log_ack",
  "logId": "log_1798214000"
}
```
Часы удаляют `log_<logId>` из локальной очереди `pending_log_ids`.

### 3.7 `request_logs` — Запрос на выгрузку всех накопленных оффлайн-логов
```json
{
  "v": 2,
  "type": "request_logs",
  "ts": 1798214000
}
```

---

## 4. Сообщения Watch → Phone

### 4.1 `pong` — Ответ на `ping`
```json
{
  "v": 2,
  "type": "pong",
  "appVer": "2.0.0",
  "planCount": 4,
  "pendingLogs": 1,
  "unit": "kg",
  "ts": 1798214000
}
```

### 4.2 `ack` — Подтверждение входящего пакета синхронизации
```json
{
  "v": 2,
  "type": "ack",
  "syncId": "s_1798214000",
  "seq": 1,
  "ok": true,
  "err": ""
}
```

### 4.3 `voice_event` — Структурированное голосовое событие (Voice Coach 2.0)
Часы **не формируют** локализованные предложения — они отправляют компактное структурированное событие, а Компаньон строит естественную фразу на языке телефона (EN / RU / PL и др.):

```json
{
  "v": 2,
  "type": "voice_event",
  "event": "rest_start",
  "exName": "Bench Press",
  "set": 2,
  "sets": 4,
  "reps": 10,
  "weightKg": 60.0,
  "bw": false,
  "unit": "kg",
  "restSec": 90,
  "targetSec": 0,
  "isWarmup": false,
  "isTimed": false,
  "toCooldown": false,
  "totalSets": 8,
  "totalVolKg": 2400.0,
  "ts": 1798214000
}
```

**Поддерживаемые коды `event`:**
- `workout_start` — старт тренировки (`exName` = название плана, `targetSec` = длительность разминки)
- `transition` — переход к следующему упражнению (`exName`, `sets`, `reps`, `weightKg`, `bw`, `restSec`, `toCooldown`, `isTimed`, `targetSec`)
- `set_start` — старт подхода (`exName`, `set`, `sets`, `isWarmup`, `isTimed`, `targetSec`)
- `switch_arm` — смена руки на одностороннем упражнении без паузы
- `superset_next` — переход к следующему упражнению внутри суперсета (`exName`, `set`, `sets`)
- `rest_start` — старт отдыха (`restSec`, `set`, `sets`, `isWarmup`)
- `warn_10s` — предупреждение за 10 секунд (`exName`, `set`, `sets`, `isTimed`, `restSec`)
- `set_timer_done` — окончание таймера упражнения на время (`exName`)
- `rest_done` / `transition_done` / `warmup_done` / `cooldown_done` — окончание таймера (`00:00`)
- `rest_minute` — минутная отсечка в режиме свободного секундомера (`restSec` = прошедшие секунды)
- `pause` / `resume` — пауза / продолжение
- `workout_done` — финиш тренировки (`totalSets`, `totalVolKg`, `unit`)

### 4.4 `workout_log` — Итог завершённой тренировки для дневника
Отправляется при сохранении FIT-активности (и хранится в `pending_log_ids` до получения `log_ack`):

```json
{
  "v": 2,
  "type": "workout_log",
  "logId": "log_1798214000",
  "planId": "push_a",
  "title": "Push A",
  "startedAt": 1798210400,
  "durSec": 3420,
  "totalSets": 12,
  "totalReps": 144,
  "totalVolKg": 5240.0,
  "unit": "kg",
  "sets": [
    {
      "exId": "bench_press",
      "exName": "Bench Press",
      "set": 1,
      "reps": 10,
      "w": 60.0,
      "dur": 34,
      "rest": 90,
      "bw": false,
      "wu": false,
      "tm": false
    }
  ]
}
```
*(Если сетов больше 25, часы отправляют усечённый/разбитый лог, чтобы строго укладываться в лимит памяти BLE.)*

---

## 5. Резервный HTTPS JSON формат (`scheduleUrl` / `syncCode`)

`SyncService.mc` поддерживает **оба** формата JSON при загрузке по HTTPS (`makeWebRequest`):
1. **v2 (предпочтительный):** `{ "version": 2, "defaultRestSec": 90, "transitionRestSec": 120, "catalog": [...], "workouts": [ { "id": "...", "title": "...", "exercises": [...] } ] }`
2. **v1 (обратная совместимость):** `{ "version": 1, "catalog": [...], "days": { "1": { ... } } }`

---

## 6. Требования к аудио в Компаньоне (iOS и Android)
- **Audio Ducking**: при воспроизведении фразы музыка плавно приглушается и возвращается к исходной громкости после завершения речи.
  - **iOS**: `AVAudioSession.sharedInstance().setCategory(.playback, mode: .voicePrompt, options: [.mixWithOthers, .duckOthers])` + `setActive(false, options: .notifyOthersOnDeactivation)`.
  - **Android**: `AudioFocusRequest` с `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK` + `USAGE_ASSISTANCE_NAVIGATION_GUIDANCE` и `abandonAudioFocusRequest()`.
- **Фоновая работа**:
  - **iOS**: `UIBackgroundModes`: `audio`, `bluetooth-central`.
  - **Android**: `ForegroundService` (`foregroundServiceType="connectedDevice|mediaPlayback"`).

---

## 7. Watch-First Hardware Pairing, Cloud Logs & Watch-Side License (v2.1)

Помимо локального BLE (для Voice Coach 2.0 и мгновенного оффлайн-синка), часы используют постоянный аппаратный идентификатор **`System.getDeviceSettings().uniqueIdentifier`** (`watchId`), передаваемый как в BLE-пакете `pong`, так и в HTTPS-запросах к Railway Sync API:

### 7.1 Расширенный BLE `pong` (Watch → Phone)
```json
{
  "v": 2,
  "type": "pong",
  "appVer": "2.1.0",
  "watchId": "a1b2c3d4e5...",
  "isPro": true,
  "planCount": 4,
  "pendingLogs": 0,
  "unit": "kg",
  "ts": 1798214000
}
```
При получении `pong.watchId` мобильный компаньон может автоматически привязать часы к облачному `workspaceId` (`POST /v1/watch/pair/claim` с `{ watchId }`) без ручного ввода кодов.

### 7.2 Облачные эндпоинты Watch ↔ Railway Sync API
- `POST /v1/watch/pair/start` `{ watchId }` → `{ pairCode, expiresAt, paired, pro }` — часы показывают 6-значный `pairCode` прямо на экране.
- `POST /v1/watch/pair/claim` `{ pairCode? | watchId?, workspaceId?, editToken? }` → `{ workspaceId, editToken, watchId, pro }` — Web / iOS / Android привязывают часы к рабочему пространству.
- `GET /v1/watch/sync?watchId=<id>` → компактный v2 JSON (`< 7800 B`) планов привязанного workspace + блок `license: { pro, plan }`.
- `POST /v1/watch/log` `{ watchId, log }` → сохраняет завершённый лог тренировки с часов в облако (для Web-компаньона и кросс-девайс истории).
- `POST /v1/workspace/:workspaceId/plans` / `GET /v1/workspace/:workspaceId/logs` → запись планов и чтение истории тренировок компаньонами (защищено `X-Edit-Token`).
- `GET /v1/watch/license?watchId=<id>` & `POST /v1/billing/webhook` → проверка и активация Lifetime Pro (HMAC-SHA256 подпись LemonSqueezy / Paddle). Компаньоны iOS/Android остаются на 100% бесплатными (без упоминания цен и ссылок на оплату — compliance Apple 3.1.1).
