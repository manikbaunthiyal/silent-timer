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
    <td align="center"><strong>Cupertino Clock (Light)</strong><br><img src="docs/screenshots/clock-light.png" width="210" alt="Cupertino Clock Light" /></td>
    <td align="center"><strong>Active Timer (OLED Dark)</strong><br><img src="docs/screenshots/clock-dark-active.png" width="210" alt="Active Countdown Dark" /></td>
    <td align="center"><strong>Minimalist Control</strong><br><img src="docs/screenshots/minimal-dark.png" width="210" alt="Minimalist Control Layout" /></td>
    <td align="center"><strong>Settings & Extra Preset</strong><br><img src="docs/screenshots/settings.png" width="210" alt="Settings Sheet" /></td>
  </tr>
</table>

### New Feature Highlights

<table>
  <tr>
    <td align="center"><strong>+5m Extend & End-Time</strong><br><img src="docs/screenshots/feature-extend-preview.png" width="260" alt="Active Extend and Restore Time" /></td>
    <td align="center"><strong>Recent Custom & Preview</strong><br><img src="docs/screenshots/feature-custom-recent.png" width="260" alt="Recent Custom Durations and End Time" /></td>
  </tr>
</table>
<table>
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
- **One-Tap Extend (`+5m` / `+10m`) & Recent Durations:** Extend a running countdown directly from the active screen (`+5m`) or ongoing notification (`+5m`, `+10m`), and re-pick recently used custom durations immediately in the Custom tab.
- **Weekly Scheduled Silent:** Create recurring weekday rules with start/end times (including overnight windows) chained cleanly via `AlarmManager`.
- **Offline Location Places (Geofencing):** Save places with **Use Current GPS** and a `150m–500m` radius + weekday filter using native Android `LocationManager.addProximityAlert`—automatically muting on arrival and restoring on exit with manual quick-timer priority override.
- **Home Screen Widget & Quick Settings Tile:** Resizable `2×1` native Android home screen widget (`SilentWidgetProvider`) and live Quick Settings tile for instant start, live countdown, and Stop & Restore.
- **Two Switchable Layouts & Themes:** Choose **Cupertino Clock** or **Minimalist Control** with Light, OLED Dark, or System themes, 5 default presets, 1 configurable extra preset slot, and `1–1440` min custom timers.
- **Background & Reboot Reliable:** Uses `AlarmManager.setAlarmClock`, foreground service (`SilentTimerService`), brief `PARTIAL_WAKE_LOCK`, and `BootReceiver` recovery across restarts and timezone changes.
- **Offline & Private:** Release builds declare **no `INTERNET` permission**—nothing leaves your device.

## Installation (APK)

1. Download the latest APK from the [Releases](../../releases) page.
2. Install the APK on Android `7.0+` (`API 24+`, universal `arm64-v8a` / `armeabi-v7a` / `x86_64`).
3. Open **Silent Timer** and tap **Grant sound mode access** (required by Android so an app can change ringer mode).
4. *(Recommended for strict OEM battery savers like vivo/iQOO, Xiaomi, Oppo, Realme, or Samsung)* Tap **Allow background running** in the app if shown, and allow **Notifications** on Android 13+ so you can see and stop active timers from the notification shade.

> **Signing note:** Prebuilt APKs from this repository are currently signed with the project's default Android debug signing config (`signingConfig = debug` in `android/app/build.gradle.kts`) for sideloading convenience. If you fork or distribute your own release builds, configure your own private release keystore locally (keep `key.properties` and `.jks`/`.keystore` files out of git).

## Permissions Used

| Permission | Purpose |
|---|---|
| `ACCESS_NOTIFICATION_POLICY` | Required by Android to switch ringer mode (`Vibrate` / `Full Silent`) and restore your previous mode. |
| `USE_EXACT_ALARM` / `SCHEDULE_EXACT_ALARM` | Fires timer and weekly schedule transitions on time across Android 12–16 even when locked. |
| `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_SPECIAL_USE` | Keeps active timer, schedule, and location-rule notifications alive while running in the background. |
| `POST_NOTIFICATIONS` | Shows the active timer countdown with **Stop**, **+5m**, and **+10m** actions (Android 13+). |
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
