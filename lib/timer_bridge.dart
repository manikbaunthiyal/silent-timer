import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const MethodChannel silentTimerChannel =
    MethodChannel('com.manik.silenttimer/silent_timer');

const List<int> defaultDurations = [5, 15, 30, 60, 120];

enum LayoutStyle { clock, minimal }

enum MuteTargetMode { vibrate, silent }

enum RestoreMode { previous, ring }

enum CompletionHaptic { double, single, off }

typedef InitialPrefs = ({
  ThemeMode themeMode,
  LayoutStyle layoutStyle,
  int extraPresetMinutes,
  MuteTargetMode targetMode,
  RestoreMode restoreMode,
  CompletionHaptic completionHaptic,
  List<int> recentDurations,
});

class NextAlarmClockInfo {
  const NextAlarmClockInfo({
    required this.triggerTimeMillis,
    required this.remainingMinutes,
  });

  final int triggerTimeMillis;
  final int remainingMinutes;
}

class ReliabilityHealth {
  const ReliabilityHealth({
    required this.ignoringBatteryOptimizations,
    required this.canScheduleExactAlarms,
    required this.dndAccessGranted,
    required this.backgroundLocationGranted,
    required this.promotedNotificationsAllowed,
    required this.allHealthy,
  });

  final bool ignoringBatteryOptimizations;
  final bool canScheduleExactAlarms;
  final bool dndAccessGranted;
  final bool backgroundLocationGranted;
  final bool promotedNotificationsAllowed;
  final bool allHealthy;
}

class CountdownSnapshot {
  const CountdownSnapshot({
    this.remainingMs = 0,
    this.remainingSeconds = 0,
    this.totalDurationMs = 0,
    this.ringProgress = 0.0,
    this.status = 'Checking permission...',
  });

  final int remainingMs;
  final int remainingSeconds;
  final int totalDurationMs;
  final double ringProgress;
  final String status;

  @override
  bool operator ==(Object other) =>
      other is CountdownSnapshot &&
      other.remainingMs == remainingMs &&
      other.remainingSeconds == remainingSeconds &&
      other.totalDurationMs == totalDurationMs &&
      other.ringProgress == ringProgress &&
      other.status == status;

  @override
  int get hashCode => Object.hash(
        remainingMs,
        remainingSeconds,
        totalDurationMs,
        ringProgress,
        status,
      );
}

class TimerStatusSnapshot {
  const TimerStatusSnapshot({
    required this.remainingMs,
    required this.totalDurationMs,
    required this.source,
    required this.label,
    this.activeAutomationReason,
  });

  final int remainingMs;
  final int totalDurationMs;
  final String source;
  final String label;
  final String? activeAutomationReason;

  factory TimerStatusSnapshot.fromMap(Map<dynamic, dynamic> map) {
    final reason = (map['activeAutomationReason'] as String?)?.trim();
    return TimerStatusSnapshot(
      remainingMs: (map['remainingMs'] as num?)?.toInt() ?? 0,
      totalDurationMs: (map['totalDurationMs'] as num?)?.toInt() ?? 0,
      source: (map['source'] as String?) ?? '',
      label: (map['label'] as String?) ?? '',
      activeAutomationReason: (reason != null && reason.isNotEmpty) ? reason : null,
    );
  }
}

class BackupResult {
  const BackupResult({
    required this.status,
    required this.schedulesCount,
    required this.geofencesCount,
  });

  final String status;
  final int schedulesCount;
  final int geofencesCount;
}

ThemeMode parseThemeMode(String? saved) => switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

LayoutStyle parseLayoutStyle(String? saved) => switch (saved) {
      'minimal' => LayoutStyle.minimal,
      _ => LayoutStyle.clock,
    };

MuteTargetMode parseTargetMode(String? saved) => switch (saved) {
      'silent' => MuteTargetMode.silent,
      _ => MuteTargetMode.vibrate,
    };

RestoreMode parseRestoreMode(String? saved) => switch (saved) {
      'ring' => RestoreMode.ring,
      _ => RestoreMode.previous,
    };

CompletionHaptic parseCompletionHaptic(String? saved) => switch (saved) {
      'single' => CompletionHaptic.single,
      'off' => CompletionHaptic.off,
      _ => CompletionHaptic.double,
    };

int sanitizeExtraPreset(int? raw) {
  if (raw == null ||
      raw < 1 ||
      raw > 1440 ||
      defaultDurations.contains(raw)) {
    return 0;
  }
  return raw;
}

List<int> sanitizeRecentDurations(List<dynamic>? raw) {
  if (raw == null) return const [];
  return raw
      .whereType<int>()
      .where((m) => m >= 1 && m <= 1440 && !defaultDurations.contains(m))
      .toSet()
      .take(3)
      .toList();
}

Future<T> invokePrefsOr<T>(
  String method,
  T fallback,
) async {
  try {
    final result = await silentTimerChannel.invokeMethod<T>(method);
    return result ?? fallback;
  } catch (_) {
    return fallback;
  }
}

Future<void> persistPref(String method, Map<String, Object> args) async {
  try {
    await silentTimerChannel.invokeMethod<bool>(method, args);
  } catch (_) {
    // The selected setting still applies for this app session.
  }
}

Future<NextAlarmClockInfo?> getNextAlarmClock() async {
  try {
    final raw = await silentTimerChannel
        .invokeMethod<Map<dynamic, dynamic>?>('getNextAlarmClock');
    if (raw == null) return null;
    final triggerTime = (raw['triggerTimeMillis'] as num?)?.toInt();
    final remainingMinutes = (raw['remainingMinutes'] as num?)?.toInt();
    if (triggerTime == null || remainingMinutes == null || remainingMinutes < 1) {
      return null;
    }
    return NextAlarmClockInfo(
      triggerTimeMillis: triggerTime,
      remainingMinutes: remainingMinutes,
    );
  } on MissingPluginException {
    return null;
  } catch (_) {
    return null;
  }
}

Future<ReliabilityHealth?> getReliabilityHealth() async {
  try {
    final raw = await silentTimerChannel
        .invokeMethod<Map<dynamic, dynamic>?>('getReliabilityHealth');
    if (raw == null) return null;
    return ReliabilityHealth(
      ignoringBatteryOptimizations:
          raw['ignoringBatteryOptimizations'] as bool? ?? true,
      canScheduleExactAlarms: raw['canScheduleExactAlarms'] as bool? ?? true,
      dndAccessGranted: raw['dndAccessGranted'] as bool? ?? true,
      backgroundLocationGranted:
          raw['backgroundLocationGranted'] as bool? ?? true,
      promotedNotificationsAllowed:
          raw['promotedNotificationsAllowed'] as bool? ?? true,
      allHealthy: raw['allHealthy'] as bool? ?? true,
    );
  } on MissingPluginException {
    return null;
  } catch (_) {
    return null;
  }
}

Future<bool> openReliabilitySetting(String target) async {
  try {
    return await silentTimerChannel.invokeMethod<bool>(
          'openReliabilitySetting',
          {'target': target},
        ) ??
        false;
  } on MissingPluginException {
    return false;
  } catch (_) {
    return false;
  }
}

Future<Map<String, dynamic>?> skipNextSchedule(String id, bool skip) async {
  try {
    final raw = await silentTimerChannel.invokeMethod<Map<dynamic, dynamic>?>(
      'skipNextSchedule',
      {'id': id, 'skip': skip},
    );
    if (raw == null) return null;
    return Map<String, dynamic>.from(raw);
  } on MissingPluginException {
    return null;
  } catch (_) {
    return null;
  }
}

BackupResult _parseBackupResult(Map<dynamic, dynamic>? raw) {
  if (raw == null) {
    return const BackupResult(
      status: 'cancelled',
      schedulesCount: 0,
      geofencesCount: 0,
    );
  }
  return BackupResult(
    status: (raw['status'] as String?) ?? 'cancelled',
    schedulesCount: (raw['schedulesCount'] as num?)?.toInt() ?? 0,
    geofencesCount: (raw['geofencesCount'] as num?)?.toInt() ?? 0,
  );
}

Future<BackupResult> exportBackupJson() async {
  try {
    final raw = await silentTimerChannel
        .invokeMethod<Map<dynamic, dynamic>?>('exportBackupJson');
    return _parseBackupResult(raw);
  } on MissingPluginException {
    return const BackupResult(
      status: 'cancelled',
      schedulesCount: 0,
      geofencesCount: 0,
    );
  } catch (_) {
    return const BackupResult(
      status: 'cancelled',
      schedulesCount: 0,
      geofencesCount: 0,
    );
  }
}

Future<BackupResult> importBackupJson() async {
  try {
    final raw = await silentTimerChannel
        .invokeMethod<Map<dynamic, dynamic>?>('importBackupJson');
    return _parseBackupResult(raw);
  } on MissingPluginException {
    return const BackupResult(
      status: 'cancelled',
      schedulesCount: 0,
      geofencesCount: 0,
    );
  } catch (_) {
    return const BackupResult(
      status: 'invalid',
      schedulesCount: 0,
      geofencesCount: 0,
    );
  }
}

Future<InitialPrefs> readInitialPrefs() async {
  final results = await Future.wait<Object?>([
    invokePrefsOr<String>('getThemeMode', 'system'),
    invokePrefsOr<String>('getLayoutStyle', 'clock'),
    invokePrefsOr<int>('getExtraPresetMinutes', 0),
    invokePrefsOr<String>('getTargetMode', 'vibrate'),
    invokePrefsOr<String>('getRestoreMode', 'previous'),
    invokePrefsOr<String>('getCompletionHaptic', 'double'),
    invokePrefsOr<List<dynamic>>('getRecentDurations', const []),
  ]);
  return (
    themeMode: parseThemeMode(results[0] as String?),
    layoutStyle: parseLayoutStyle(results[1] as String?),
    extraPresetMinutes: sanitizeExtraPreset(results[2] as int?),
    targetMode: parseTargetMode(results[3] as String?),
    restoreMode: parseRestoreMode(results[4] as String?),
    completionHaptic: parseCompletionHaptic(results[5] as String?),
    recentDurations: sanitizeRecentDurations(results[6] as List<dynamic>?),
  );
}

String formatDurationLabel(int minutes) {
  if (minutes < 60) return '$minutes min';
  if (minutes == 60) return '1 hour';
  if (minutes % 60 == 0) return '${minutes ~/ 60} hours';
  return '$minutes min';
}

String shortDurationLabel(int minutes) {
  if (minutes < 60) return '${minutes}m';
  final hours = minutes ~/ 60;
  final rem = minutes % 60;
  if (rem == 0) return '${hours}h';
  return '${hours}h ${rem}m';
}

String formatCountdownTime(int totalSeconds) {
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
}

String formatEndsAtClock(int minutes) {
  final end = DateTime.now().add(Duration(minutes: minutes));
  final hour12 = end.hour % 12 == 0 ? 12 : end.hour % 12;
  final min = end.minute.toString().padLeft(2, '0');
  final period = end.hour >= 12 ? 'PM' : 'AM';
  return '$hour12:$min $period';
}

String formatEpochClock(int epochMillis) {
  final dt = DateTime.fromMillisecondsSinceEpoch(epochMillis);
  final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final min = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  return '$hour12:$min $period';
}
