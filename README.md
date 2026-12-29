<p align="center">
  <img src="assets/icon/silent_timer_app_icon.png" width="96" alt="Silent Timer icon" />
</p>

# Silent Timer

An offline Android utility that temporarily puts your phone in **Vibration mode** (*without* turning on Do Not Disturb), then vibrates twice and restores your previous sound mode (**Ring**, **Vibrate**, or **Silent**) automatically when the timer ends.

## Why Silent Timer?

Inspired by the built-in timed mute feature in **Xiaomi, POCO, and Redmi** (MIUI / HyperOS) volume panels—where you can silence your phone for a set duration and let sound return automatically. After switching to an **iQOO** phone, I found that most other Android brands don't offer this natively, and Play Store alternatives almost always force **Do Not Disturb (DND)** instead.

Forcing DND can block incoming calls, priority notifications, or vibrations you still want to feel. Silent Timer brings that clean timed-mute workflow to any Android phone by switching your ringer directly to **Vibration mode (`RINGER_MODE_VIBRATE`)** while keeping **DND OFF**, then vibrating twice and restoring whatever mode you had before.

## Screenshots

<table>
  <tr>
    <td align="center"><strong>+5m Extend & End-Time</strong><br><img src="docs/screenshots/feature-extend-preview.png" width="220" alt="Active Extend and Restore Time" /></td>
    <td align="center"><strong>Android 16 Live Update</strong><br><img src="docs/screenshots/feature-live-update.png" width="220" alt="Android 16 Live Update Chip and Notification" /></td>
    <td align="center"><strong>Recent Custom & Preview</strong><br><img src="docs/screenshots/feature-custom-recent.png" width="220" alt="Recent Custom Durations and End Time" /></td>
  </tr>
  <tr>
    <td align="center"><strong>Sound, Haptics & Automation</strong><br><img src="docs/screenshots/feature-sound-automation.png" width="220" alt="Sound, Haptics and Automation Settings" /></td>
    <td align="center"><strong>Weekly Schedules</strong><br><img src="docs/screenshots/feature-schedule-editor.png" width="220" alt="Weekly Schedule Editor" /></td>
    <td align="center"><strong>Offline Location Places</strong><br><img src="docs/screenshots/feature-location-editor.png" width="220" alt="Location Geofence Editor" /></td>
  </tr>
</table>

## Features

- **Vibration (`DND Off`) or Full Silent:** Choose **Vibrate** (`RINGER_MODE_VIBRATE`, keeps DND off so calls/priority vibrations get through) or **Full Silent** (`RINGER_MODE_SILENT`, which Android/some OEMs map to priority interruptions/DND until restored) in Settings or per automation rule.
- **Custom Restore Mode & Smart Ringer Guard:** Restore your **Previous Mode** (`Ring`, `Vibrate`, or `Silent`) or force **Always Ring**. Avoids clobbering manual mid-timer ringer changes and skips redundant `setRingerMode()` calls.
- **End-Time Preview & Custom Completion Haptics:** Displays exact clock restore time (`Restores at ...`) before and during a timer, plus selectable **Double**, **Single**, or **Off** end-of-timer vibration alerts.
- **Android 16 Live Updates & One-Tap Extend (`+5m` / `+10m`):** Posts a promoted ongoing `ProgressStyle` notification (`POST_PROMOTED_NOTIFICATIONS`) with a compact status-bar countdown chip (`5m`, `45s`, `Quiet`), progress bar, and **Stop** / **+5m** / **+10m** actions right from the shade, plus recent custom duration chips in the Custom tab.
- **Weekly Schedules & Offline Location Places:** Create recurring weekday rules with start/end times (including overnight windows) and one-tap **Skip next** occurrence control chained cleanly via `AlarmManager`, or search places offline (`Geocoder`), pick from **Google Maps** (`Share -> Silent Timer`, `geo:`, clipboard **Paste**, **Current GPS**), set `150m–500m` radius + weekday/hour filters, and rely on a **75-second exit-dwell hysteresis** guard against indoor GPS drift—while keeping manual quick timers highest priority (`Manual Timer > Schedule / Geofence > Base Mode`).
- **Until Next Alarm, Reliability Health & SAF Backup:** Start one-tap timers calibrated to your next system `AlarmManager` alarm (`Until ...`), inspect Battery/Exact Alarm/DND/Location/Live Update readiness in **Settings**, and export/import preferences, schedules, and places via zero-permission Android Storage Access Framework JSON backup (`Export Backup` / `Import Backup`).
- **Home Screen Widget & Quick Settings Tile:** Resizable `2×1` translucent glass Android home screen widget (`SilentWidgetProvider`) and live Quick Settings tile with Android 10+ countdown/rule subtitles (`24m left`, active rule name, or `Off`) for instant start, live countdown, and Stop & Restore.
- **iOS 26 Liquid Glass UI, Layouts & Haptics:** Translucent frosted-glass cards (`BackdropFilter` + specular rim highlights), ambient OLED Dark and Light depth, animated progress ring/bars, sliding glass segmented pills, spring press animations with tactile haptics, switchable **Cupertino Clock** and **Minimalist Control** layouts, 5 default presets + 1 custom slot (`1–1440` min), and a matching adaptive Liquid Glass app icon.
- **Background, Reboot & Android 17 Hardening Reliable:** Uses `AlarmManager.setAlarmClock`, executes background/receiver ringer transitions inside the active `specialUse` foreground service (`SilentTimerService`) for Android 17 background audio hardening, holds a brief `PARTIAL_WAKE_LOCK`, and recovers across restarts and time changes (`BootReceiver`).
- **Offline & Private:** Release builds declare **no `INTERNET` permission**—nothing leaves your device.

## Installation (APK)

1. Download the latest APK from the [Releases](../../releases) page (or add `https://github.com/manikbaunthiyal/silent-timer` in **Obtainium** for automatic updates).
2. Install the APK on Android `7.0+` (`API 24+`, universal `arm64-v8a` / `armeabi-v7a` / `x86_64`).
3. Open **Silent Timer** and tap **Grant sound mode access** (required by Android so an app can change ringer mode).
4. *(Recommended for strict OEM battery savers like vivo/iQOO, Xiaomi, Oppo, Realme, or Samsung)* Tap **Allow background running** in the app if shown, and allow **Notifications** on Android 13+ so you can see and stop active timers from the notification shade.

> **Signing note:** Official GitHub Release APKs (`v1.3.0+`) are signed with the project's release keystore (`android/key.properties` is kept local and gitignored). If you fork or build locally without `android/key.properties`, `android/app/build.gradle.kts` safely falls back to debug signing so `flutter build apk --release` still works out of the box.

## Permissions Used

| Permission | Purpose |
|---|---|
| `ACCESS_NOTIFICATION_POLICY` | Required by Android to switch ringer mode (`Vibrate` / `Full Silent`) and restore your previous mode. |
| `USE_EXACT_ALARM` / `SCHEDULE_EXACT_ALARM` | Fires timer and weekly schedule transitions on time across Android 12–16 even when locked. |
| `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_SPECIAL_USE` | Keeps active timer, schedule, and location-rule notifications alive while running in the background. |
| `POST_NOTIFICATIONS` | Shows the active timer countdown with **Stop**, **+5m**, and **+10m** actions (Android 13+). |
| `POST_PROMOTED_NOTIFICATIONS` | Enables Android 16+ **Live Updates** promotion (`ProgressStyle` bar and status-bar countdown chip). |
| `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` / `ACCESS_BACKGROUND_LOCATION` | Optional—only requested when capturing GPS coordinates or enabling offline arrival/exit Location Places (`LocationManager.addProximityAlert`). |
| `VIBRATE` & `WAKE_LOCK` | Delivers completion haptic alerts (Double/Single) while asleep/locked. |
| `RECEIVE_BOOT_COMPLETED` | Re-arms or restores timers, weekly schedules, and geofences after reboots or time changes. |

*(No `INTERNET` permission is included in release builds.)*

## Building from Source

Requires **Flutter 3.47+** (Dart `^3.13.2`) and **Java 17** with the Android SDK:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The release APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## License

MIT — see [LICENSE](LICENSE).
