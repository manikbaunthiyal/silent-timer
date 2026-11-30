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

## Features

- **Vibration mode, DND OFF:** Preserves calls and vibrations while muting ringtones during meetings, classes, or focus sessions.
- **Two Switchable Layouts in Settings:** Choose **Cupertino Clock** (progress ring + preset grid) or **Minimalist Control** (hero readout + bottom thumb-zone pills).
- **Quick, Extra & Custom Durations:** One-tap defaults (`5 min`, `15 min`, `30 min`, `1 hour`, `2 hours`), **1 configurable Extra Quick Preset slot** in Settings, plus custom durations from `1` to `1440` minutes (`24 hours`).
- **Tactile Haptic Feedback:** Subtle native haptics on duration chips, tabs, Settings, and starting/stopping timers.
- **Quick Settings Tile:** Add **Silent Timer** to Android's Quick Settings shade to see a live countdown icon and stop/restore with one tap.
- **Background & Lock-Screen Reliable:**
  - Runs an Android `specialUse` foreground service (`SilentTimerService`) with an ongoing countdown notification and a **Stop & Restore** action.
  - Schedules hardware wakeups via `AlarmManager.setAlarmClock` (with `setExactAndAllowWhileIdle` / `setAndAllowWhileIdle` fallbacks) and a brief `PARTIAL_WAKE_LOCK` so timers fire on time even while the phone is locked or in another app.
  - Recovers active timers or restores expired timers after device reboots (`BootReceiver`).
- **Offline & Private:** Release builds declare **no `INTERNET` permission**—nothing leaves your device.
- **Themes:** Light, pure black OLED Dark, and System Default themes.

## Installation (APK)

1. Download `silent-timer-v1.1.0.apk` from the [Releases](../../releases) page.
2. Install the APK on Android `7.0+` (`API 24+`, universal `arm64-v8a` / `armeabi-v7a` / `x86_64`).
3. Open **Silent Timer** and tap **Grant sound mode access** (required by Android so an app can change ringer mode).
4. *(Recommended for strict OEM battery savers like vivo/iQOO, Xiaomi, Oppo, Realme, or Samsung)* Tap **Allow background running** in the app if shown, and allow **Notifications** on Android 13+ so you can see and stop active timers from the notification shade.

> **Signing note:** Prebuilt APKs from this repository are currently signed with the project's default Android debug signing config (`signingConfig = debug` in `android/app/build.gradle.kts`) for sideloading convenience. If you fork or distribute your own release builds, configure your own private release keystore locally (keep `key.properties` and `.jks`/`.keystore` files out of git).

## Permissions Used

| Permission | Purpose |
|---|---|
| `ACCESS_NOTIFICATION_POLICY` | Required by Android to switch ringer mode to Vibrate and restore your previous mode. |
| `USE_EXACT_ALARM` / `SCHEDULE_EXACT_ALARM` | Fires timer restoration on time across Android 12–16 even when locked. |
| `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_SPECIAL_USE` | Keeps the countdown notification alive while the app is in the background. |
| `POST_NOTIFICATIONS` | Shows the active timer countdown and **Stop & Restore** notification button (Android 13+). |
| `VIBRATE` & `WAKE_LOCK` | Delivers the double-vibration completion alert while asleep/locked. |
| `RECEIVE_BOOT_COMPLETED` | Re-arms or restores an active timer after a device restart. |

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
