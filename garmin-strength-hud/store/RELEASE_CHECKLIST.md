# Strength HUD v2.1 — Store Submission Pack & Deployment Guide

- **Brand Name:** `Strength HUD`
- **Unified Bundle ID / Application ID (iOS & Android):** `pl.sergiuszmalcew.strengthhud`
- **Garmin Watch App UUID (`manifest.xml`):** `8e3f9a1c-4d2b-47e5-a16c-9b8f2e4d7c10`
- **iOS Custom URL Scheme:** `strengthhud-ciq`
- **Monetization Model:** Watch-side **Lifetime Pro** (bound permanently to hardware `watchId`; 4 built-in plans + Free Gym free forever + 3 free custom workout trials). **iOS, Android & Web companions are 100% free** (zero paywalls, zero purchase links in iOS/Android — strictly compliant with Apple App Store Guideline 3.1.1).

---

## 1. Garmin Connect IQ Store Listing (EN / RU / PL)

### English (Default)
- **Title:** Strength HUD — Custom Gym Coach
- **Short Description:** Clean strength-training HUD for Garmin with custom plans, supersets, timed holds, auto-rep counter, rest timers & headphone voice coach.
- **Full Description:**
  Strength HUD turns your Garmin watch into a distraction-free gym training cockpit designed for real lifting sessions.
  - **1-Button Flow:** START finishes your set and starts the rest timer; START again begins the next set. No digging through menus mid-workout.
  - **Custom Workouts:** Use 4 built-in plans + Free Gym forever, or pair your watch once (MENU → Pair Watch) with the free **Strength HUD** companion (Web, iOS, or Android) to build custom programs with warm-up sets, supersets, unilateral exercises, and timed holds (Plank, hangs).
  - **Live Mid-Workout Edits:** Adjust weight (`kg`/`lb`), sets, reps, rest time, swap or add exercises on the fly, undo/redo sets, pause, or resume automatically after interruptions (Crash Recovery).
  - **FIT Recording:** Records native Garmin Strength Training activity with heart rate, calories, total sets, reps, and lifted volume (`totalVolumeKg`).
  - **Voice Coach 2.0 (Optional Free Companion):** Hear set, weight, rep, and rest cues in your headphones over music (Audio Ducking) in EN / RU / PL.
  - **Fair Licensing:** 4 built-in workouts & Free Gym are free forever, plus 3 free trial sessions with custom synced workouts. Lifetime Pro unlocks unlimited custom workouts permanently for your watch (one-time, no subscriptions).

### Русский
- **Название:** Strength HUD — Дневник зала
- **Краткое описание:** Удобный силовой HUD для Garmin: свои тренировки, суперсеты, разминочные, статика, таймер отдыха, авто-повторы и голос в наушники.
- **Полное описание:**
  Strength HUD превращает часы Garmin в быстрый и читаемый пульт для силовых тренировок в зале.
  - Управление одной кнопкой START, правка веса (`кг`/`lb`) и повторов на лету, пауза, откат подхода и авто-восстановление после сбоя.
  - 4 готовые программы + Свободная тренировка бесплатно навсегда, либо привяжите часы за 5 секунд (MENU → Привязать часы) к бесплатному компаньону (Web, iOS или Android) для своих программ, суперсетов, разминочных подходов и упражнений на время.
  - Запись нативной FIT-активности «Силовая тренировка» с пульсом, калориями и тоннажем + опциональные голосовые подсказки в наушники поверх музыки.

### Polski
- **Nazwa:** Strength HUD — Trening Siłowy
- **Krótki opis:** Czytelny HUD siłowy dla Garmin: własne plany, superserie, serie rozgrzewkowe, ćwiczenia na czas, timery przerw i komunikaty głosowe.
- **Pełny opis:**
  Strength HUD zamienia zegarek Garmin w przejrzysty kokpit treningu siłowego obsługiwany jednym przyciskiem START.
  - 4 gotowe plany + Wolny Trening za darmo na zawsze oraz 3 darmowe sesje próbne z własnymi planami. Sparuj zegarek raz (MENU → Paruj zegarek) z darmową aplikacją towarzyszącą (Web, iOS lub Android), aby tworzyć własne plany z superseriami, seriami rozgrzewkowymi i stoperem.

### Build Release `.iq` Package
```bash
# Freemium build (default, PAID_STORE_BUILD = false):
monkeyc -e -f garmin-strength-hud/monkey.jungle -o garmin-strength-hud/bin/StrengthHUD.iq -y <developer_key.der> -l 3 -w -r

# Optional Garmin Native Paid Store listing ("Strength HUD Pro"):
# Set `public const PAID_STORE_BUILD = true;` in source/services/LicenseService.mc and export with a dedicated manifest UUID.
```

---

## 2. Apple App Store (`pl.sergiuszmalcew.strengthhud`) — 100% Free Companion

### App Review Notes (Paste into App Store Connect)
> **App Purpose:** Strength HUD is a 100% free companion utility for Garmin Connect IQ smartwatches running the Strength HUD watch app. It allows athletes to build workout routines, import routines from text/`.fit`/JSON, review synced workout history and 1RM charts, and receive spoken exercise/rest cues in their headphones via Garmin Connect IQ Bluetooth Low Energy (BLE) messaging.
>
> **Background Modes Justification (`audio`, `bluetooth-central`):**
> - `bluetooth-central`: Required by the official Garmin Connect IQ iOS SDK (`ConnectIQ` v1.8.0) to maintain BLE communication with the user's paired Garmin watch while the phone is locked in a gym bag or pocket.
> - `audio`: Required to play short spoken coaching cues (e.g., "Rest 90 seconds", "Bench Press, set 2, 60 kilograms") through Bluetooth headphones using `AVAudioSession` audio ducking (`.mixWithOthers`, `.duckOthers`) while the user listens to music with the screen locked.
>
> **Guideline 3.1.1 Compliance:** This iOS app is completely free with zero locked features, zero in-app purchases, zero subscriptions, and zero external purchase links or pricing text.

### Pre-Submission Checklist (iOS)
- [ ] Set Signing Team in Xcode for `pl.sergiuszmalcew.strengthhud`.
- [ ] Add 1024×1024 App Icon (from `bin/store_icon_500x500.png` upscaled/vectorized) into `Assets.xcassets`.
- [ ] Set Privacy Policy URL (`https://<your-domain>/privacy`) and Support URL (`https://<your-domain>/support`).
- [ ] App Privacy nutrition labels: **Data Not Collected** (all workouts/logs stored locally on device unless user voluntarily pairs with Sync API).
- [ ] Upload build via Xcode Organizer → TestFlight → App Review.

---

## 3. Google Play (`pl.sergiuszmalcew.strengthhud`) — 100% Free Companion

### Foreground Service Declaration (Play Console → App Content)
- **Foreground service types:** `connectedDevice` + `mediaPlayback`
- **Justification:** Maintains active Garmin Connect IQ SDK wireless connection with the user's paired Garmin smartwatch during gym workouts and delivers spoken coaching prompts over Bluetooth headphones (`AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`) while the phone screen is off. A persistent notification is displayed whenever the companion service is active.

### Data Safety Form
- Does your app collect or share required user data? **No** (workouts & logs live locally on device; optional cloud pairing uses only an anonymous hardware watch hash and user-authored workout JSON).
- Privacy Policy URL: `https://<your-domain>/privacy`

### Pre-Submission Checklist (Android)
- [ ] Create release keystore (`keytool -genkeypair ...`) and sign AAB (`./gradlew bundleRelease`).
- [ ] Run Closed Testing track (12 testers / 14 days if required for personal Play Console accounts).
- [ ] Upload screenshots (EN / RU / PL) and 512×512 Hi-Res Icon + 1024×500 Feature Graphic.

---

## 4. Production Deployment (Railway + Cloudflare R2 + Paddle / LemonSqueezy)

### Railway Service (`garmin-strength-hud/companion/web`)
1. Connect GitHub repo in Railway and set **Root Directory** to `garmin-strength-hud/companion/web` (auto-detects `Dockerfile` and `railway.json`, healthcheck `/health`).
2. Configure Environment Variables in Railway:
   - `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET=strength-hud-sync` *(or attach a Railway persistent Volume and set `DATA_DIR=/data`)*
   - `BILLING_WEBHOOK_SECRET=<hmac_secret_from_lemonsqueezy_or_paddle>`
   - `PRO_CHECKOUT_URL=https://<your-store>.lemonsqueezy.com/buy/<variant_id>`
   - `FIREBASE_PROJECT_ID=<optional>`
3. Bind custom domain **`strengthhud.link`** (matches `SyncService.DEFAULT_API_BASE`, `CloudSyncClient.defaultApiBaseUrl`, and Android App Links).
4. In LemonSqueezy / Paddle dashboard, point webhook `order_created` & `order_refunded` to `https://strengthhud.link/v1/billing/webhook` with the matching `BILLING_WEBHOOK_SECRET`.
