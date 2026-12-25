# Strength HUD — Cross-Platform BLE Voice Protocol (iOS & Android)

Единый протокол между часами **Garmin (`Strength HUD`)** и мобильным приложением-компаньоном (**iOS** или **Android**) для озвучки подсказок в Bluetooth-наушники поверх музыки.

## 1. Идентификаторы приложения
- **Watch App UUID (`manifest.xml`)**: `8e3f9a1c-4d2b-47e5-a16c-9b8f2e4d7c10`
- **iOS Custom URL Scheme**: `strengthhud-ciq`
- **Transport**: Garmin Connect IQ Mobile SDK (`Communications.transmit` на часах ↔ `ConnectIQ` SDK на iOS / Android)
- **Watch Audio Policy**: на часах используется **только вибрация** (`Attention.vibrate`), вся речь выводится телефоном в подключённые наушники.

## 2. Формат JSON-сообщения (`Dictionary`)
Каждое событие с часов приходит как словарь (JSON object):

```json
{
  "v": 1,
  "type": "voice_prompt",
  "event": "warn_10s",
  "lang": "ru-RU",
  "text": "Осталось 10 секунд. Готовься к подходу 3 из 4.",
  "ts": 1798214000
}
```

| Поле | Тип | Описание |
|---|---|---|
| `v` | `Int` | Версия протокола (`1`) |
| `type` | `String` | Всегда `"voice_prompt"` |
| `event` | `String` | Код события (см. таблицу ниже) |
| `lang` | `String` | BCP-47 локаль для TTS (`"ru-RU"`) |
| `text` | `String` | Готовая фраза для озвучки через системный TTS |
| `ts` | `Int` | Unix timestamp (секунды) для дедупликации |

## 3. События (`event`)
- `workout_start` — старт тренировки / разминки
- `transition` — начало 4-мин перехода (с названием следующего упражнения, подходами, повторами и весом)
- `set_start` — старт подхода (`Подход 2 из 4. ...`)
- `switch_arm` — смена руки на одностороннем упражнении без паузы
- `rest_start` — начало отдыха между подходами
- `warn_10s` — предупреждение за 10 секунд до окончания таймера
- `rest_done` / `transition_done` / `warmup_done` / `cooldown_done` — окончание таймера (`00:00`)
- `rest_minute` — минутная отсечка в режиме свободного секундомера
- `pause` / `resume` — постановка на паузу и продолжение
- `workout_done` — финиш тренировки (подходы и тоннаж)

## 4. Требования к аудио в компаньоне (iOS и Android)
- **Audio Ducking**: при воспроизведении фразы музыка (Spotify / Apple Music / YouTube Music) **плавно приглушается**, а не ставится на паузу, и возвращается к полной громкости сразу после завершения речи.
  - **iOS**: `AVAudioSession.sharedInstance().setCategory(.playback, mode: .voicePrompt, options: [.mixWithOthers, .duckOthers])` + `setActive(false, options: .notifyOthersOnDeactivation)` по окончании фразы.
  - **Android**: `AudioFocusRequest` с `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK` + `USAGE_ASSISTANCE_NAVIGATION_GUIDANCE` и `abandonAudioFocusRequest()` по окончании фразы.
- **Фоновая работа**:
  - **iOS**: `UIBackgroundModes`: `audio`, `bluetooth-central` (Bluetooth-события Garmin пробуждают приложение, а аудиосессия воспроизводит фразу даже при заблокированном экране).
  - **Android**: `ForegroundService` (`foregroundServiceType="connectedDevice|mediaPlayback"`) держит BLE-подписку Connect IQ активной с выключенным экраном.
