Act as a Senior Garmin Connect IQ (Monkey C) developer. Build a complete, production-ready Garmin watch application from scratch for gym machine strength training with offline-first local storage and one-click JSON schedule synchronization via HTTPS (`Communications.makeWebRequest`).

### 1. Target Hardware & SDK Environment
- **SDK:** Garmin Connect IQ SDK 7.x+ (API Level 4.2.0 / 5.0.0).
- **Target Device Baseline:** Garmin Fenix 7X / Fenix 7 / Epix Gen 2 (280x280 / 260x260 circular display, 5 physical buttons: `KEY_START`, `KEY_ESC`/`LAP`, `KEY_UP`, `KEY_DOWN`, `KEY_MENU` + optional Touch support).
- **Language:** Monkey C with strict type checking enabled (`-l 3`).
- **UI Design:** High-contrast, MIP-friendly dark theme (pure black `#000000` background, white `#FFFFFF` primary text, green `#00AA00` for active set, amber/cyan `#FFAA00`/`#00AAFF` for rest timer, red `#FF0000` for overtime rest). Zero decorative bloat; instant button responsiveness.

### 2. JSON Schedule Architecture & Sync Mechanism (`makeWebRequest`)

#### A. External JSON Schema (`schedule.json`)
Design a compact, flat-friendly JSON schema (strictly under 8 KB so it fits comfortably within Connect IQ `makeWebRequest` memory limits) and generate a ready-to-use sample `schedule.json` file in the repository root that can be hosted on GitHub Gist (Raw URL) or Cloudflare R2:

```json
{
  "version": 1,
  "defaultRestSec": 90,
  "catalog": [
    { "id": "chest_press", "name": "Chest Press", "group": "Chest" },
    { "id": "lat_pulldown", "name": "Lat Pulldown", "group": "Back" },
    { "id": "leg_press", "name": "Leg Press", "group": "Legs" }
  ],
  "days": {
    "1": {
      "title": "Mon: Push",
      "exercises": [
        { "id": "chest_press", "sets": 4, "targetReps": 10, "restSec": 90 },
        { "id": "pec_deck", "name": "Pec Deck Fly", "group": "Chest", "sets": 3, "targetReps": 12, "restSec": 60 }
      ]
    },
    "3": { "title": "Wed: Pull", "exercises": [] },
    "5": { "title": "Fri: Legs", "exercises": [] }
  }
}
```
*(Keys `"1"`..`"7"` map to Monday..Sunday; allow inline `name`/`group` override or lookup from `catalog` by `id`).*

#### B. Sync Flow & App Settings (`properties.xml` / `settings.xml`)
- **Configurable Sync URL:** Define an `AppSetting` string property `scheduleUrl` in `resources/settings/properties.xml` and `resources/settings/settings.xml` so the user can paste their HTTPS Raw Gist / R2 URL once from the Garmin Connect IQ mobile app.
- **Sync Action (`SyncService.mc`):**
  - Provide a **"Sync Schedule"** option right on the app's launch/main menu (and inside the in-workout menu).
  - Execute `Communications.makeWebRequest(url, null, {:method => Communications.HTTP_REQUEST_METHOD_GET, :responseType => Communications.HTTP_RESPONSE_TYPE_JSON}, method(:onSyncResponse))`.
  - Validate the parsed `Dictionary` (`days` and `catalog` exist), save it atomically into `Application.Storage.setValue("cached_schedule", data)`, record `last_sync_timestamp`, and show clear visual feedback (`"Synced! (3 days)"` or descriptive HTTP/BLE error code like `"Err: No Phone / -104"`).
- **Offline Fallback:** On first launch before any sync, fall back seamlessly to a built-in default 3-day split bundled in code so the app works immediately out of the box.

### 3. Core Strength Training Features

#### A. Launch Screen & Day Auto-Selection
- On startup, inspect today's day of the week (`Time.Gregorian.info`) and highlight today's scheduled workout (e.g., `Mon: Push (5 machines)`).
- Menu options on launch:
  1. **Start Today's Workout** (1-click launch)
  2. **Choose Another Day / Free Gym** (pick any day from JSON or an unscheduled free session)
  3. **Sync Schedule** (triggers `makeWebRequest` and displays last sync time)

#### B. Dynamic Machine Switching (Busy Gym Handling)
- Within an active workout, display machine progress (`Machine 2/5`) and the current exercise name.
- If a machine is occupied in the gym, allow pressing `KEY_MENU` -> **Switch Machine** to jump to any remaining exercise in today's plan OR pick any machine from the JSON `catalog` without losing completed sets or workout timer.

#### C. 4-State Workout Engine & 1-Click False-Trigger Correction
1. **`STATE_SELECT_MACHINE`:** Shows machine name, target sets/reps, and **auto-loads the last used working weight** for that machine `id` from `Application.Storage`. User can adjust weight (`+/- 2.5 kg`) with `KEY_UP`/`KEY_DOWN` before starting or press `KEY_START` to begin Set 1.
2. **`STATE_ACTIVE_SET` (Work):**
   - Uses `Sensor.registerSensorDataListener` (25Hz Accelerometer) with low-pass filtering, dynamic peak threshold, and ~800ms debounce cooldown to auto-count reps.
   - Displays huge live rep counter, working weight (`kg`), current set (`Set 2/4`), machine progress (`2/5`), and live Heart Rate.
   - Pressing `KEY_START` or `KEY_LAP` completes the set and transitions immediately to `STATE_REST`.
3. **`STATE_REST` (Rest Timer + Instant Rep Correction):**
   - **Dual-Mode Rest Timer** (switchable in settings or menu):
     - *Countdown Mode:* Counts down from the exercise's `restSec` (or `defaultRestSec`). Triggers a short vibration at `00:10` remaining, a strong double vibration at `00:00`, and then continues counting **UP in red (`+00:12`)** so the user sees overtime rest.
     - *Free (Stopwatch) Mode:* Counts **UP from `00:00`** with a gentle single vibration pulse every 60 seconds.
   - **Zero-Menu False-Trigger Correction:** Immediately upon entering `STATE_REST`, pressing `KEY_UP` or `KEY_DOWN` directly increments/decrements the **just-completed set's rep count** (`+1` / `-1`) on screen to fix accelerometer false positives or missed reps without opening any submenu.
   - Pressing `KEY_MENU` opens a fast native `Menu2` action list:
     - `Edit Weight (+/- 2.5 kg)`
     - `Delete Last Set (False Trigger)`
     - `Switch / Next Machine`
     - `Rest Mode: Countdown / Free`
     - `Finish & Save Workout`
   - Pressing `KEY_START` starts the next set on the current machine (and automatically saves the updated working weight for that machine ID to `Application.Storage`).
4. **`STATE_SUMMARY`:** Displays total workout duration, machines completed, total sets, total reps, total volume (`kg`), and saves or discards the FIT session.

#### D. Native Garmin FIT Recording
- Record the workout using `ActivityRecording.createSession({:name => "Gym Machines", :sport => Activity.SPORT_TRAINING, :subSport => Activity.SUB_SPORT_STRENGTH_TRAINING})`.
- Call `session.addLap()` on every completed set or machine change.
- Use `FitContributor` (`createField` + `resources/fit/fit_contributions.xml`) to log `machine_hash`, `set_num`, `reps`, and `weight_kg` into the `.fit` file for Garmin Connect.

### 4. Required File Structure & Deliverables
Generate every file completely with no placeholders or `TODO`s:
1. `manifest.xml` (Permissions: `Sensor`, `SensorHistory`, `FitRecording`, `FitContributor`, `Communications`; product: `fenix7x`).
2. `monkey.jungle`
3. `schedule.json` (Sample weekly schedule + catalog ready to upload to GitHub Gist or R2).
4. `resources/strings/strings.xml`, `resources/drawables/drawables.xml`, `resources/fit/fit_contributions.xml`.
5. `resources/settings/properties.xml` & `resources/settings/settings.xml` (for `scheduleUrl` and default rest settings).
6. `source/App.mc` — Entry point, Storage initialization, `onSettingsChanged()` handler.
7. `source/models/WorkoutModels.mc` — Data classes for `MachineDef`, `PlannedExercise`, `DayPlan`, `CompletedSet`.
8. `source/services/SyncService.mc` — `Communications.makeWebRequest` JSON fetcher, schema validator, and `Application.Storage` cache manager.
9. `source/services/RepCounter.mc` — Accelerometer peak-detection engine with false-trigger debounce.
10. `source/services/FitRecorder.mc` — `ActivityRecording` and `FitContributor` wrapper.
11. `source/ui/LaunchMenuView.mc` & `source/ui/LaunchMenuDelegate.mc` — Startup screen with today's plan, day picker, and `Sync Schedule` trigger with live status feedback.
12. `source/ui/MainWorkoutView.mc` & `source/ui/MainWorkoutDelegate.mc` — Custom `Graphics.Dc` 4-zone workout dashboard, rest timer state machine, and 1-click `UP`/`DOWN` rep correction.
13. `source/ui/ActionMenuDelegate.mc` & `SummaryView.mc` — Machine switcher, weight editor, and workout summary screen.

### 5. Memory & Build Guidelines
- Keep object allocations inside `onUpdate(dc)` close to zero (cache layout coordinates in `onLayout(dc)` and reuse format buffers) to stay well within the ~124 KB app memory budget on Fenix 7X.
- Provide exact CLI commands using `monkeyc` and `connectiq` to build and test the app in the Garmin simulator, including instructions on testing `makeWebRequest` in the simulator (`Settings -> Use Device HTTPS Requirements`).