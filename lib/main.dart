import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'automation_sheets.dart';
import 'liquid_glass.dart';

const MethodChannel _silentTimerChannel =
    MethodChannel('com.manik.silenttimer/silent_timer');

const List<int> _defaultDurations = [5, 15, 30, 60, 120];

enum LayoutStyle { clock, minimal }

enum MuteTargetMode { vibrate, silent }

enum RestoreMode { previous, ring }

enum CompletionHaptic { double, single, off }

ThemeMode _parseThemeMode(String? saved) => switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

LayoutStyle _parseLayoutStyle(String? saved) => switch (saved) {
      'minimal' => LayoutStyle.minimal,
      _ => LayoutStyle.clock,
    };

MuteTargetMode _parseTargetMode(String? saved) => switch (saved) {
      'silent' => MuteTargetMode.silent,
      _ => MuteTargetMode.vibrate,
    };

RestoreMode _parseRestoreMode(String? saved) => switch (saved) {
      'ring' => RestoreMode.ring,
      _ => RestoreMode.previous,
    };

CompletionHaptic _parseCompletionHaptic(String? saved) => switch (saved) {
      'single' => CompletionHaptic.single,
      'off' => CompletionHaptic.off,
      _ => CompletionHaptic.double,
    };

int _sanitizeExtraPreset(int? raw) {
  if (raw == null ||
      raw < 1 ||
      raw > 1440 ||
      _defaultDurations.contains(raw)) {
    return 0;
  }
  return raw;
}

List<int> _sanitizeRecentDurations(List<dynamic>? raw) {
  if (raw == null) return const [];
  return raw
      .whereType<int>()
      .where((m) => m >= 1 && m <= 1440 && !_defaultDurations.contains(m))
      .toSet()
      .take(3)
      .toList();
}

Future<T> _invokePrefsOr<T>(
  String method,
  T fallback,
) async {
  try {
    final result = await _silentTimerChannel.invokeMethod<T>(method);
    return result ?? fallback;
  } catch (_) {
    return fallback;
  }
}

String _formatDurationLabel(int minutes) {
  if (minutes < 60) return '$minutes min';
  if (minutes == 60) return '1 hour';
  if (minutes % 60 == 0) return '${minutes ~/ 60} hours';
  return '$minutes min';
}

Future<({
  ThemeMode themeMode,
  LayoutStyle layoutStyle,
  int extraPresetMinutes,
  MuteTargetMode targetMode,
  RestoreMode restoreMode,
  CompletionHaptic completionHaptic,
  List<int> recentDurations,
})> _readInitialPrefs() async {
  final results = await Future.wait<Object?>([
    _invokePrefsOr<String>('getThemeMode', 'system'),
    _invokePrefsOr<String>('getLayoutStyle', 'clock'),
    _invokePrefsOr<int>('getExtraPresetMinutes', 0),
    _invokePrefsOr<String>('getTargetMode', 'vibrate'),
    _invokePrefsOr<String>('getRestoreMode', 'previous'),
    _invokePrefsOr<String>('getCompletionHaptic', 'double'),
    _invokePrefsOr<List<dynamic>>('getRecentDurations', const []),
  ]);
  return (
    themeMode: _parseThemeMode(results[0] as String?),
    layoutStyle: _parseLayoutStyle(results[1] as String?),
    extraPresetMinutes: _sanitizeExtraPreset(results[2] as int?),
    targetMode: _parseTargetMode(results[3] as String?),
    restoreMode: _parseRestoreMode(results[4] as String?),
    completionHaptic: _parseCompletionHaptic(results[5] as String?),
    recentDurations: _sanitizeRecentDurations(results[6] as List<dynamic>?),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final initialPrefs = await _readInitialPrefs();
  runApp(
    SilentTimerApp(
      initialThemeMode: initialPrefs.themeMode,
      initialLayoutStyle: initialPrefs.layoutStyle,
      initialExtraPresetMinutes: initialPrefs.extraPresetMinutes,
      initialTargetMode: initialPrefs.targetMode,
      initialRestoreMode: initialPrefs.restoreMode,
      initialCompletionHaptic: initialPrefs.completionHaptic,
      initialRecentDurations: initialPrefs.recentDurations,
    ),
  );
}

class SilentTimerApp extends StatefulWidget {
  const SilentTimerApp({
    super.key,
    this.initialThemeMode,
    this.initialLayoutStyle,
    this.initialExtraPresetMinutes,
    this.initialTargetMode,
    this.initialRestoreMode,
    this.initialCompletionHaptic,
    this.initialRecentDurations,
  });

  final ThemeMode? initialThemeMode;
  final LayoutStyle? initialLayoutStyle;
  final int? initialExtraPresetMinutes;
  final MuteTargetMode? initialTargetMode;
  final RestoreMode? initialRestoreMode;
  final CompletionHaptic? initialCompletionHaptic;
  final List<int>? initialRecentDurations;

  @override
  State<SilentTimerApp> createState() => _SilentTimerAppState();
}

class _SilentTimerAppState extends State<SilentTimerApp> {
  late ThemeMode _themeMode;
  late LayoutStyle _layoutStyle;
  late int _extraPresetMinutes;
  late MuteTargetMode _targetMode;
  late RestoreMode _restoreMode;
  late CompletionHaptic _completionHaptic;
  late List<int> _recentDurations;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode ?? ThemeMode.system;
    _layoutStyle = widget.initialLayoutStyle ?? LayoutStyle.clock;
    _extraPresetMinutes =
        _sanitizeExtraPreset(widget.initialExtraPresetMinutes);
    _targetMode = widget.initialTargetMode ?? MuteTargetMode.vibrate;
    _restoreMode = widget.initialRestoreMode ?? RestoreMode.previous;
    _completionHaptic =
        widget.initialCompletionHaptic ?? CompletionHaptic.double;
    _recentDurations = widget.initialRecentDurations ?? const [];

    if (widget.initialThemeMode == null ||
        widget.initialLayoutStyle == null ||
        widget.initialExtraPresetMinutes == null ||
        widget.initialTargetMode == null ||
        widget.initialRestoreMode == null ||
        widget.initialCompletionHaptic == null ||
        widget.initialRecentDurations == null) {
      _loadSavedPrefs();
    }
  }

  Future<void> _loadSavedPrefs() async {
    final loaded = await _readInitialPrefs();
    if (!mounted) return;
    setState(() {
      _themeMode = widget.initialThemeMode ?? loaded.themeMode;
      _layoutStyle = widget.initialLayoutStyle ?? loaded.layoutStyle;
      _extraPresetMinutes = _sanitizeExtraPreset(
        widget.initialExtraPresetMinutes ?? loaded.extraPresetMinutes,
      );
      _targetMode = widget.initialTargetMode ?? loaded.targetMode;
      _restoreMode = widget.initialRestoreMode ?? loaded.restoreMode;
      _completionHaptic =
          widget.initialCompletionHaptic ?? loaded.completionHaptic;
      _recentDurations = widget.initialRecentDurations ?? loaded.recentDurations;
    });
  }

  Future<void> _persistPref(String method, Map<String, Object> args) async {
    try {
      await _silentTimerChannel.invokeMethod<bool>(method, args);
    } catch (_) {
      // The selected setting still applies for this app session.
    }
  }

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
    _persistPref('setThemeMode', {'mode': mode.name});
  }

  void _setLayoutStyle(LayoutStyle style) {
    setState(() => _layoutStyle = style);
    _persistPref('setLayoutStyle', {'style': style.name});
  }

  void _setExtraPresetMinutes(int minutes) {
    final sanitized = _sanitizeExtraPreset(minutes);
    setState(() => _extraPresetMinutes = sanitized);
    _persistPref('setExtraPresetMinutes', {'minutes': sanitized});
  }

  void _setTargetMode(MuteTargetMode mode) {
    setState(() => _targetMode = mode);
    _persistPref('setTargetMode', {'mode': mode.name});
  }

  void _setRestoreMode(RestoreMode mode) {
    setState(() => _restoreMode = mode);
    _persistPref('setRestoreMode', {'mode': mode.name});
  }

  void _setCompletionHaptic(CompletionHaptic pattern) {
    setState(() => _completionHaptic = pattern);
    _persistPref('setCompletionHaptic', {'pattern': pattern.name});
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = isDark ? const Color(0xFF0A84FF) : const Color(0xFF007AFF);
    final error = isDark ? const Color(0xFFFF453A) : const Color(0xFFFF3B30);
    final onSurface = isDark ? Colors.white : const Color(0xFF141B29);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor:
          isDark ? Colors.black : const Color(0xFFF2F5FA),
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: primary,
        onPrimary: Colors.white,
        secondary: primary,
        onSecondary: Colors.white,
        error: error,
        onError: Colors.white,
        surface: isDark ? const Color(0xFF161B26) : Colors.white,
        onSurface: onSurface,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: isDark ? 0 : 4,
        backgroundColor: isDark ? const Color(0xFF1A202E) : const Color(0xFFFDFEFF),
        contentTextStyle: TextStyle(
          color: onSurface,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.18)
                : const Color(0xFF9EB0CC).withValues(alpha: 0.45),
            width: 0.85,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Silent Timer',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: _themeMode,
      home: SilentTimerHome(
        themeMode: _themeMode,
        onThemeModeChanged: _setThemeMode,
        layoutStyle: _layoutStyle,
        onLayoutStyleChanged: _setLayoutStyle,
        extraPresetMinutes: _extraPresetMinutes,
        onExtraPresetChanged: _setExtraPresetMinutes,
        targetMode: _targetMode,
        onTargetModeChanged: _setTargetMode,
        restoreMode: _restoreMode,
        onRestoreModeChanged: _setRestoreMode,
        completionHaptic: _completionHaptic,
        onCompletionHapticChanged: _setCompletionHaptic,
        recentDurations: _recentDurations,
      ),
    );
  }
}

class SilentTimerHome extends StatefulWidget {
  const SilentTimerHome({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.layoutStyle,
    required this.onLayoutStyleChanged,
    required this.extraPresetMinutes,
    required this.onExtraPresetChanged,
    required this.targetMode,
    required this.onTargetModeChanged,
    required this.restoreMode,
    required this.onRestoreModeChanged,
    required this.completionHaptic,
    required this.onCompletionHapticChanged,
    required this.recentDurations,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final LayoutStyle layoutStyle;
  final ValueChanged<LayoutStyle> onLayoutStyleChanged;
  final int extraPresetMinutes;
  final ValueChanged<int> onExtraPresetChanged;
  final MuteTargetMode targetMode;
  final ValueChanged<MuteTargetMode> onTargetModeChanged;
  final RestoreMode restoreMode;
  final ValueChanged<RestoreMode> onRestoreModeChanged;
  final CompletionHaptic completionHaptic;
  final ValueChanged<CompletionHaptic> onCompletionHapticChanged;
  final List<int> recentDurations;

  @override
  State<SilentTimerHome> createState() => _SilentTimerHomeState();
}

class _SilentTimerHomeState extends State<SilentTimerHome>
    with WidgetsBindingObserver {
  static const MethodChannel platform = _silentTimerChannel;

  final TextEditingController customMinutesController =
      TextEditingController(text: '10');

  bool hasPermission = false;
  bool canExactAlarms = true;
  bool hasNotificationPermission = true;
  bool ignoringBatteryOptimizations = true;
  bool busy = false;
  bool _handlingTileLaunch = false;
  bool _handlingSharedLocation = false;
  bool _askedNotificationOnce = false;
  bool _appResumed = true;

  String status = 'Checking permission...';
  String activeSource = '';
  String activeLabel = '';
  int remainingSeconds = 0;
  int remainingMs = 0;
  int totalDurationMs = 0;
  int customMinutes = 10;
  int selectedMinimalMinutes = 15;
  List<int> recentCustomDurations = const [];
  Timer? countdownTimer;
  int selectedTab = 0;

  LiquidPalette get _palette => LiquidPalette.of(context);
  bool get isDark => _palette.isDark;
  Color get iosBlue => _palette.blue;
  Color get iosCyan => _palette.cyan;
  Color get iosRed => _palette.red;
  Color get iosGreen => _palette.green;
  Color get iosOrange => _palette.orange;
  Color get textPrimary => _palette.textPrimary;
  Color get textSecondary => _palette.textSecondary;

  bool get _isMutedActive => remainingSeconds > 0 || activeSource.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    recentCustomDurations = widget.recentDurations;
    if (recentCustomDurations.isNotEmpty) {
      customMinutes = recentCustomDurations.first;
      customMinutesController.text = '$customMinutes';
    }
    _restoreTotalDuration();
    initialize();
  }

  @override
  void didUpdateWidget(SilentTimerHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.extraPresetMinutes != oldWidget.extraPresetMinutes) {
      if (widget.extraPresetMinutes > 0) {
        selectedMinimalMinutes = widget.extraPresetMinutes;
      } else if (!_defaultDurations.contains(selectedMinimalMinutes)) {
        selectedMinimalMinutes = 15;
      }
    }
    if (widget.recentDurations != oldWidget.recentDurations &&
        widget.recentDurations.isNotEmpty &&
        recentCustomDurations.isEmpty) {
      recentCustomDurations = widget.recentDurations;
      if (customMinutesController.text == '10' && customMinutes == 10) {
        customMinutes = recentCustomDurations.first;
        customMinutesController.text = '$customMinutes';
      }
    }
  }

  Future<void> _restoreTotalDuration() async {
    try {
      final saved = await platform.invokeMethod<int>('getTotalDurationMs') ?? 0;
      if (mounted && saved > 0) {
        setState(() => totalDurationMs = saved);
      }
    } catch (_) {
      // Optional visual ring scale only.
    }
  }

  void _syncUiTicker() {
    if (remainingSeconds > 0 && _appResumed) {
      countdownTimer ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => refreshCountdown(),
      );
    } else {
      _stopUiTicker();
    }
  }

  void _stopUiTicker() {
    countdownTimer?.cancel();
    countdownTimer = null;
  }

  Future<void> initialize() async {
    await checkPermission();
    await refreshCountdown();
    await _refreshRecentDurations();
    await handleTileLaunch();
    await handleSharedLocationLaunch();
  }

  Future<void> _refreshRecentDurations() async {
    try {
      final raw = await platform.invokeMethod<List<dynamic>>('getRecentDurations');
      final cleaned = _sanitizeRecentDurations(raw);
      if (mounted && cleaned.isNotEmpty) {
        setState(() => recentCustomDurations = cleaned);
      }
    } catch (_) {
      // Optional recent history only.
    }
  }

  Future<void> handleTileLaunch() async {
    if (_handlingTileLaunch || !mounted) return;

    _handlingTileLaunch = true;
    try {
      final action = await platform.invokeMethod<String>('getLaunchAction');
      if (action != 'com.manik.silenttimer.CHOOSE_DURATION') return;

      await platform.invokeMethod<bool>('clearLaunchAction');
      if (!mounted) return;

      final selectedMinutes = await showLiquidModalSheet<int>(
        context: context,
        builder: (sheetContext) {
          final p = LiquidPalette.of(sheetContext);
          const options = <int>[5, 15, 30, 60, 120, 480];
          return LiquidSheetShell(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: p.textSecondary.withValues(alpha: 0.42),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      'Start Silent Timer',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.35,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  LiquidGlassSurface(
                    borderRadius: 18,
                    blurSigma: 0,
                    elevated: true,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < options.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 0.5,
                                thickness: 0.5,
                                indent: 16,
                                color: p.rimSubtle,
                              ),
                            InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Navigator.pop(sheetContext, options[i]);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      _formatDurationLabel(options[i]),
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    const Spacer(),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: p.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

      if (selectedMinutes != null && mounted) {
        await startTimer(selectedMinutes);
      }
    } on MissingPluginException {
      // Ignored on platforms without Quick Settings tile integration.
    } on PlatformException {
      // Ignored if launch intent action could not be read.
    } finally {
      _handlingTileLaunch = false;
    }
  }

  Future<void> handleSharedLocationLaunch() async {
    if (_handlingSharedLocation || !mounted) return;

    _handlingSharedLocation = true;
    try {
      final raw = await _invokePrefsOr<Map<dynamic, dynamic>?>(
        'getPendingSharedLocation',
        null,
      );
      if (raw == null || !mounted) return;

      await platform.invokeMethod<bool>('clearPendingSharedLocation');
      if (!mounted) return;

      final payload = Map<String, dynamic>.from(raw);
      await showLiquidModalSheet<void>(
        context: context,
        builder: (_) => GeofencesSheet(
          channel: platform,
          defaultTargetMode: widget.targetMode.name,
          defaultRestoreMode: widget.restoreMode.name,
          initialSharedLocation: payload,
        ),
      );
      if (mounted) {
        await refreshCountdown();
      }
    } on MissingPluginException {
      // Ignored on platforms without shared-location intent handling.
    } on PlatformException {
      // Ignored if shared payload could not be read cleanly.
    } finally {
      _handlingSharedLocation = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appResumed = true;
      initialize();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _appResumed = false;
      _stopUiTicker();
    }
  }

  @override
  void dispose() {
    _stopUiTicker();
    customMinutesController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> checkPermission() async {
    try {
      final granted =
          await platform.invokeMethod<bool>('hasPermission') ?? false;
      final exactAlarms =
          await _invokePrefsOr<bool>('canScheduleExactAlarms', true);
      final notifications =
          await _invokePrefsOr<bool>('hasNotificationPermission', true);
      final batteryUnrestricted =
          await _invokePrefsOr<bool>('isIgnoringBatteryOptimizations', true);

      if (!mounted) return;
      setState(() {
        hasPermission = granted;
        canExactAlarms = exactAlarms;
        hasNotificationPermission = notifications;
        ignoringBatteryOptimizations = batteryUnrestricted;
        if (!granted) {
          status = 'Permission required to change sound mode';
        } else if (remainingSeconds == 0) {
          status = 'Tap a duration';
        }
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => status = 'Sound controls unavailable on this platform');
    } on PlatformException {
      if (!mounted) return;
      setState(() => status = 'Could not check permission');
    }
  }

  Future<void> refreshCountdown() async {
    try {
      int milliseconds = 0;
      int knownTotal = totalDurationMs;
      String nextSource = '';
      String nextLabel = '';

      final activeMap =
          await _invokePrefsOr<Map<dynamic, dynamic>?>('getActiveState', null);
      if (activeMap != null) {
        milliseconds = (activeMap['remainingMs'] as num?)?.toInt() ?? 0;
        final nativeTotal = (activeMap['totalDurationMs'] as num?)?.toInt() ?? 0;
        if (nativeTotal > 0) knownTotal = nativeTotal;
        nextSource = (activeMap['source'] as String?) ?? '';
        nextLabel = (activeMap['label'] as String?) ?? '';
      } else {
        milliseconds = await platform.invokeMethod<int>('getRemainingTime') ?? 0;
        if (milliseconds > 0 && knownTotal <= 0) {
          try {
            knownTotal =
                await platform.invokeMethod<int>('getTotalDurationMs') ?? 0;
          } catch (_) {
            // Optional visual ring scale only.
          }
        }
      }

      if (!mounted) return;
      final seconds = (milliseconds / 1000).ceil();
      final wasActive = remainingSeconds > 0 || activeSource.isNotEmpty;
      setState(() {
        remainingMs = milliseconds;
        remainingSeconds = seconds;
        activeSource = nextSource;
        activeLabel = nextLabel;
        if (seconds > 0) {
          totalDurationMs = math.max(knownTotal, milliseconds);
          status = 'Restores at ${_formatEndTime(seconds)}';
        } else if (nextSource.startsWith('geofence:')) {
          totalDurationMs = 0;
          final place = nextLabel.isEmpty ? 'location' : nextLabel;
          status = 'Quiet while at $place';
        } else if (wasActive && hasPermission) {
          totalDurationMs = 0;
          status = 'Sound mode restored';
        } else if (hasPermission && status == 'Checking permission...') {
          status = 'Tap a duration';
        }
      });
      _syncUiTicker();
    } on MissingPluginException {
      _stopUiTicker();
    } on PlatformException {
      // Keep the screen usable if native timer status is unavailable.
    }
  }

  Future<void> _openNativeSettings(String method, String errorText) async {
    HapticFeedback.lightImpact();
    try {
      await platform.invokeMethod(method);
    } on PlatformException {
      if (!mounted) return;
      setState(() => status = errorText);
    }
  }

  Future<void> openSettings() => _openNativeSettings(
        'openPermissionSettings',
        'Could not open permission settings',
      );

  Future<void> requestNotificationPermission() async {
    HapticFeedback.lightImpact();
    try {
      await platform.invokeMethod('requestNotificationPermission');
    } on PlatformException {
      // Timer still works without notification permission.
    }
  }

  Future<void> startTimer(int minutes) async {
    if (minutes < 1 || minutes > 1440) {
      HapticFeedback.vibrate();
      setState(() => status = 'Choose between 1 and 1440 minutes');
      return;
    }

    HapticFeedback.mediumImpact();
    if (!hasNotificationPermission && !_askedNotificationOnce) {
      _askedNotificationOnce = true;
      await requestNotificationPermission();
    }

    setState(() => busy = true);
    try {
      final started = await platform.invokeMethod<bool>(
            'startTimer',
            {'minutes': minutes},
          ) ??
          false;

      if (!mounted) return;
      if (started) {
        setState(() => totalDurationMs = minutes * 60 * 1000);
      } else {
        setState(() => status = 'Grant access in Settings, then try again');
      }

      await checkPermission();
      await refreshCountdown();
      await _refreshRecentDurations();
      if (!mounted || !started) return;

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text('Timer started for ${_formatDurationLabel(minutes)}'),
          ),
        );
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(
        () => status = 'Error: ${e.message ?? 'Unable to start timer'}',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> extendTimer(int extraMinutes) async {
    if (busy || remainingSeconds <= 0) return;

    HapticFeedback.mediumImpact();
    setState(() => busy = true);
    try {
      final extended = await platform.invokeMethod<bool>(
            'extendTimer',
            {'minutes': extraMinutes},
          ) ??
          false;
      if (!mounted) return;
      if (extended) {
        await refreshCountdown();
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(content: Text('Extended by +$extraMinutes min')),
          );
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => status = 'Error: ${e.message ?? 'Unable to extend timer'}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stopTimer() async {
    if (busy) return;

    HapticFeedback.mediumImpact();
    setState(() => busy = true);
    try {
      final stopped = await platform.invokeMethod<bool>('stopTimer') ?? false;
      if (!mounted) return;

      setState(() {
        totalDurationMs = 0;
        activeSource = '';
        activeLabel = '';
      });
      await refreshCountdown();
      if (!mounted) return;

      setState(() {
        remainingMs = 0;
        remainingSeconds = 0;
        activeSource = '';
        activeLabel = '';
        status = stopped
            ? 'Timer stopped; previous sound mode restored'
            : 'Timer stopped, but sound mode could not be restored';
      });
      _syncUiTicker();

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              stopped
                  ? 'Timer stopped'
                  : 'Check sound mode access in Settings',
            ),
          ),
        );
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => status = 'Error: ${e.message ?? 'Unable to stop timer'}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _shortDurationLabel(int minutes) {
    if (minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    if (rem == 0) return '${hours}h';
    return '${hours}h ${rem}m';
  }

  String formatTime(int totalSeconds) {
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

  String _formatEndTime(int secondsFromNow) {
    final end = DateTime.now().add(Duration(seconds: secondsFromNow));
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(end),
    );
  }

  double get _ringProgress {
    if (remainingSeconds <= 0) return 0;
    if (totalDurationMs <= 0) return 1;
    return (remainingMs / totalDurationMs).clamp(0.0, 1.0);
  }

  Future<void> showSettings() async {
    await showLiquidModalSheet<void>(
      context: context,
      builder: (_) => _SettingsSheet(
        channel: platform,
        initialThemeMode: widget.themeMode,
        initialLayoutStyle: widget.layoutStyle,
        initialExtraPreset: widget.extraPresetMinutes,
        initialTargetMode: widget.targetMode,
        initialRestoreMode: widget.restoreMode,
        initialCompletionHaptic: widget.completionHaptic,
        onThemeModeChanged: widget.onThemeModeChanged,
        onLayoutStyleChanged: widget.onLayoutStyleChanged,
        onExtraPresetChanged: widget.onExtraPresetChanged,
        onTargetModeChanged: widget.onTargetModeChanged,
        onRestoreModeChanged: widget.onRestoreModeChanged,
        onCompletionHapticChanged: widget.onCompletionHapticChanged,
      ),
    );
    if (mounted) {
      await checkPermission();
      await refreshCountdown();
    }
  }

  Widget _primaryButton({
    required String label,
    required VoidCallback? onPressed,
    double radius = 16,
  }) {
    final enabled = onPressed != null;
    return LiquidPressScale(
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: LiquidGlassSurface(
          borderRadius: radius,
          blurSigma: 14,
          fillColor: iosBlue.withValues(alpha: isDark ? 0.85 : 0.92),
          tintColor: iosCyan,
          borderColor: Colors.white.withValues(alpha: isDark ? 0.28 : 0.55),
          borderWidth: 1.0,
          child: SizedBox(
            width: double.infinity,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: onPressed,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: radius >= 24 ? 15 : 14,
                    horizontal: 16,
                  ),
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: radius >= 24 ? 15.5 : 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stopButton(String label, {bool expand = false}) {
    final enabled = !busy;
    final button = LiquidPressScale(
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.5,
        child: LiquidGlassSurface(
          borderRadius: 28,
          blurSigma: 14,
          fillColor: iosRed.withValues(alpha: isDark ? 0.20 : 0.12),
          tintColor: iosRed,
          borderColor: iosRed.withValues(alpha: isDark ? 0.48 : 0.36),
          borderWidth: 0.9,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(28),
              onTap: enabled ? stopTimer : null,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: expand ? 15 : 13,
                ),
                child: Center(
                  widthFactor: expand ? null : 1.0,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: expand ? 15.5 : 15,
                      fontWeight: FontWeight.w600,
                      color: iosRed,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }

  String _formatEndsAt(int minutes) {
    final end = DateTime.now().add(Duration(minutes: minutes));
    final hour12 = end.hour % 12 == 0 ? 12 : end.hour % 12;
    final min = end.minute.toString().padLeft(2, '0');
    final period = end.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  Widget _extendPill(int minutes) {
    return LiquidPressScale(
      enabled: !busy,
      child: LiquidGlassSurface(
        borderRadius: 28,
        blurSigma: 14,
        fillColor: iosBlue.withValues(alpha: isDark ? 0.18 : 0.12),
        tintColor: iosBlue,
        borderColor: iosBlue.withValues(alpha: isDark ? 0.45 : 0.34),
        borderWidth: 0.9,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: busy
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    extendTimer(minutes);
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Text(
                '+${minutes}m',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: iosBlue,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final isAuto = activeSource.startsWith('schedule:') ||
        activeSource.startsWith('geofence:');
    final dotColor = !hasPermission
        ? iosOrange
        : (isAuto ? iosBlue : iosGreen);
    final badgeText = !hasPermission
        ? 'Sound access required'
        : activeSource.startsWith('schedule:')
            ? 'Schedule Active'
            : activeSource.startsWith('geofence:')
                ? 'Location Active'
                : widget.targetMode == MuteTargetMode.silent
                    ? 'Full Silent Mode'
                    : 'Vibration · DND Off';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Silent Timer',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              LiquidGlassSurface(
                borderRadius: 20,
                blurSigma: 12,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                tintColor: !hasPermission
                    ? iosOrange
                    : (isAuto ? iosCyan : null),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  child: Row(
                    key: ValueKey('$badgeText-$isAuto-$hasPermission'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: dotColor.withValues(alpha: 0.55),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        LiquidPressScale(
          scaleDown: 0.92,
          child: LiquidGlassSurface(
            borderRadius: 22,
            blurSigma: 14,
            elevated: true,
            borderColor: _palette.rimHighlight.withValues(
              alpha: isDark ? 0.24 : 0.80,
            ),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Material(
                type: MaterialType.transparency,
                child: IconButton(
                  tooltip: 'Settings',
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    showSettings();
                  },
                  icon: Icon(
                    Icons.settings_outlined,
                    size: 20,
                    color: textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimerDial() {
    final active = remainingSeconds > 0;

    return Column(
      children: [
        SizedBox(
          width: 224,
          height: 224,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: _ringProgress),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            builder: (context, animatedProgress, child) {
              return CustomPaint(
                painter: _CupertinoRingPainter(
                  progress: animatedProgress,
                  isDark: isDark,
                  trackColor: _palette.trackBg,
                  rimColor: _palette.rimHighlight,
                  startColor: const Color(0xFF0A84FF),
                  endColor: const Color(0xFF38BDF8),
                ),
                child: child,
              );
            },
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.94, end: 1.0)
                              .animate(animation),
                          child: child,
                        ),
                      ),
                      child: Text(
                        active
                            ? formatTime(remainingSeconds)
                            : (_isMutedActive ? 'Quiet' : 'Ready'),
                        key: ValueKey(
                          active
                              ? 'time'
                              : (_isMutedActive ? 'quiet' : 'ready'),
                        ),
                        style: TextStyle(
                          fontSize: active
                              ? (remainingSeconds >= 3600 ? 38 : 48)
                              : 40,
                          fontWeight: FontWeight.w300,
                          letterSpacing: -1.0,
                          height: 1.05,
                          color: textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      status,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: textSecondary,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (active) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _stopButton('Stop Timer')),
              const SizedBox(width: 10),
              _extendPill(5),
            ],
          ),
        ] else if (_isMutedActive) ...[
          const SizedBox(height: 16),
          Text(
            activeLabel.isNotEmpty
                ? 'Active: $activeLabel'
                : 'Quiet rule active',
            style: TextStyle(fontSize: 13, color: iosBlue),
          ),
          const SizedBox(height: 12),
          _stopButton('Stop & Restore Sound'),
        ],
        if (!hasPermission) ...[
          const SizedBox(height: 20),
          _primaryButton(
            label: 'Grant sound mode access',
            onPressed: openSettings,
          ),
        ] else
          _buildBackgroundHelpers(),
      ],
    );
  }

  Widget _buildBackgroundHelpers() {
    final helpers = <({IconData icon, String label, VoidCallback onTap})>[];
    if (!ignoringBatteryOptimizations) {
      helpers.add((
        icon: Icons.battery_saver_rounded,
        label: 'Allow background running',
        onTap: () => _openNativeSettings(
          'openBatteryOptimizationSettings',
          'Could not open battery settings',
        ),
      ));
    }
    if (!canExactAlarms) {
      helpers.add((
        icon: Icons.alarm_rounded,
        label: 'Allow exact alarms',
        onTap: () => _openNativeSettings(
          'openExactAlarmSettings',
          'Could not open alarm settings',
        ),
      ));
    }
    if (!hasNotificationPermission) {
      helpers.add((
        icon: Icons.notifications_none_rounded,
        label: 'Show timer notification',
        onTap: requestNotificationPermission,
      ));
    }
    if (helpers.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: helpers.map((item) {
          return LiquidPressScale(
            child: LiquidGlassSurface(
              borderRadius: 20,
              blurSigma: 12,
              elevated: true,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: item.onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(item.icon, size: 14, color: iosBlue),
                        const SizedBox(width: 6),
                        Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildQuickGridButton({
    required String label,
    required VoidCallback? onTap,
    required bool disabled,
    bool isCustomPreset = false,
  }) {
    return LiquidPressScale(
      enabled: !disabled && onTap != null,
      child: LiquidGlassSurface(
        borderRadius: 16,
        blurSigma: 14,
        elevated: true,
        tintColor: isCustomPreset ? iosBlue : null,
        borderColor: isCustomPreset
            ? iosBlue.withValues(alpha: isDark ? 0.58 : 0.45)
            : _palette.rimHighlight.withValues(alpha: isDark ? 0.16 : 0.72),
        borderWidth: isCustomPreset ? 1.0 : 0.85,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Stack(
              children: [
                Center(
                  child: Opacity(
                    opacity: disabled ? 0.42 : 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isCustomPreset ? iosBlue : textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (isCustomPreset)
                  Positioned(
                    top: 7,
                    right: 7,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: iosBlue.withValues(alpha: disabled ? 0.42 : 0.9),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickTab() {
    final disabled = busy || !hasPermission;
    final extra = widget.extraPresetMinutes;
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.9,
      children: [
        ..._defaultDurations.map(
          (minutes) => _buildQuickGridButton(
            label: _formatDurationLabel(minutes),
            onTap: disabled ? null : () => startTimer(minutes),
            disabled: disabled,
          ),
        ),
        if (extra > 0)
          _buildQuickGridButton(
            label: _formatDurationLabel(extra),
            isCustomPreset: true,
            onTap: disabled ? null : () => startTimer(extra),
            disabled: disabled,
          )
        else
          LiquidPressScale(
            child: Semantics(
              label: 'Custom duration',
              button: true,
              child: LiquidGlassSurface(
                borderRadius: 16,
                blurSigma: 14,
                elevated: true,
                borderColor: _palette.rimHighlight.withValues(
                  alpha: isDark ? 0.16 : 0.72,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => selectedTab = 1);
                    },
                    child: Center(
                      child: Icon(
                        Icons.more_horiz_rounded,
                        size: 22,
                        color: textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCustomTab() {
    final valid = customMinutes >= 1 && customMinutes <= 1440;
    final disabled = busy || !hasPermission || !valid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LiquidGlassSurface(
          borderRadius: 18,
          blurSigma: 16,
          elevated: true,
          borderColor: _palette.rimHighlight.withValues(
            alpha: isDark ? 0.18 : 0.78,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Text(
                      'Minutes',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: customMinutesController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: '1–1440',
                          hintStyle: TextStyle(color: textSecondary),
                          suffixText: ' min',
                          suffixStyle: TextStyle(
                            color: textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onChanged: (value) => setState(
                          () => customMinutes = int.tryParse(value.trim()) ?? 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 0.5,
                thickness: 0.5,
                indent: 16,
                color: _palette.rimSubtle,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ...recentCustomDurations,
                    ...[10, 20, 45, 90, 180]
                        .where((m) => !recentCustomDurations.contains(m)),
                  ].take(5).map((minutes) {
                    return _buildChoiceChip(
                      label: '$minutes min',
                      selected: customMinutes == minutes,
                      compact: true,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        customMinutesController.text = '$minutes';
                        setState(() => customMinutes = minutes);
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        if (valid && !_isMutedActive) ...[
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Restores at ${_formatEndsAt(customMinutes)}',
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _primaryButton(
          label: valid
              ? 'Start ${_formatDurationLabel(customMinutes)}'
              : 'Enter valid time',
          onPressed: disabled ? null : () => startTimer(customMinutes),
        ),
        if (!valid) ...[
          const SizedBox(height: 8),
          Text(
            'Enter a whole number between 1 and 1440.',
            style: TextStyle(color: iosRed, fontSize: 12.5),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  Widget _buildFooter() {
    return Column(
      children: [
        Text(
          'Restores your previous sound mode automatically, even when locked.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: textSecondary,
            fontSize: 12,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: () {
            HapticFeedback.selectionClick();
            initialize();
          },
          style: TextButton.styleFrom(
            foregroundColor: iosBlue,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            'Refresh status',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  Widget _buildClockLayout() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: _buildTimerDial(),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LiquidSegmentedControl<int>(
              options: const {0: 'Quick', 1: 'Custom'},
              selected: selectedTab,
              onSelect: (index) => setState(() => selectedTab = index),
            ),
            const SizedBox(height: 14),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: KeyedSubtree(
                  key: ValueKey(selectedTab),
                  child: selectedTab == 0 ? _buildQuickTab() : _buildCustomTab(),
                ),
              ),
            ),
            const SizedBox(height: 22),
            _buildFooter(),
          ],
        ),
      ],
    );
  }

  Widget _buildMinimalHero() {
    final active = remainingSeconds > 0;
    final isAuto = activeSource.startsWith('schedule:') ||
        activeSource.startsWith('geofence:');
    final kicker = !hasPermission
        ? 'PERMISSION REQUIRED'
        : activeSource.startsWith('schedule:')
            ? 'SCHEDULE ACTIVE'
            : activeSource.startsWith('geofence:')
                ? 'LOCATION ACTIVE'
                : active
                    ? 'QUIET TIME ACTIVE'
                    : widget.targetMode == MuteTargetMode.silent
                        ? 'FULL SILENT'
                        : 'VIBRATION ONLY';
    final kickerColor = !hasPermission
        ? iosOrange
        : ((active || isAuto)
            ? (isDark ? iosCyan : iosBlue)
            : textSecondary);
    final caption = active
        ? status
        : isAuto
            ? (activeLabel.isNotEmpty ? activeLabel : 'Automation rule active')
            : (!hasPermission
                ? 'Allow sound mode access below'
                : (status == 'Tap a duration'
                    ? 'Select a duration below · 15m ends ${_formatEndsAt(15)}'
                    : status));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LiquidGlassSurface(
          borderRadius: 20,
          blurSigma: 12,
          tintColor: (active || isAuto || !hasPermission) ? kickerColor : null,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Text(
            kicker,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.4,
              color: kickerColor,
            ),
          ),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(animation),
              child: child,
            ),
          ),
          child: Text(
            active ? formatTime(remainingSeconds) : (isAuto ? 'Quiet' : 'Ready'),
            key: ValueKey(
              active ? 'min-time' : (isAuto ? 'min-quiet' : 'min-ready'),
            ),
            style: TextStyle(
              fontSize: active ? (remainingSeconds >= 3600 ? 52 : 68) : 60,
              fontWeight: FontWeight.w200,
              letterSpacing: -2.0,
              height: 1.0,
              color: textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (active) ...[
          const SizedBox(height: 22),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: _ringProgress),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              final clamped = value.clamp(0.0, 1.0);
              return Container(
                width: 232,
                height: 8,
                decoration: BoxDecoration(
                  color: _palette.trackBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _palette.rimSubtle,
                    width: 0.6,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: clamped,
                  heightFactor: 1.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        colors: [iosBlue, iosCyan],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: iosCyan.withValues(
                            alpha: isDark ? 0.55 : 0.40,
                          ),
                          blurRadius: 10,
                          spreadRadius: 0.5,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
        const SizedBox(height: 14),
        Text(
          caption,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: textSecondary,
            height: 1.3,
          ),
        ),
        if (hasPermission) _buildBackgroundHelpers(),
      ],
    );
  }

  Widget _buildChoiceChip({
    required String label,
    required bool selected,
    required VoidCallback? onTap,
    bool isExtra = false,
    bool compact = false,
  }) {
    final radius = compact ? 18.0 : 22.0;
    return LiquidPressScale(
      enabled: onTap != null,
      child: LiquidGlassSurface(
        borderRadius: radius,
        blurSigma: compact ? 0 : 12,
        elevated: !compact && !selected,
        fillColor: selected
            ? iosBlue.withValues(alpha: isDark ? 0.22 : 0.14)
            : (compact
                ? _palette.trackBg.withValues(alpha: isDark ? 0.60 : 0.50)
                : null),
        tintColor: selected ? iosBlue : null,
        borderColor: selected
            ? iosBlue.withValues(alpha: isDark ? 0.78 : 0.68)
            : (isExtra
                ? iosBlue.withValues(alpha: 0.48)
                : _palette.rimSubtle),
        borderWidth: selected ? (compact ? 0.9 : 1.1) : 0.7,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 14,
                vertical: compact ? 6 : 9,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isExtra) ...[
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: iosBlue,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: compact ? 13 : 13.5,
                      fontWeight: selected && !compact
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: selected ? iosBlue : textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalControls() {
    final active = remainingSeconds > 0;
    if (!hasPermission) {
      return _primaryButton(
        label: 'Grant sound mode access',
        onPressed: openSettings,
        radius: 28,
      );
    }

    if (active) {
      return Row(
        children: [
          Expanded(child: _stopButton('Stop & Restore Sound', expand: true)),
          const SizedBox(width: 10),
          _extendPill(5),
        ],
      );
    }

    if (_isMutedActive) {
      return _stopButton('Stop & Restore Sound', expand: true);
    }

    final extra = widget.extraPresetMinutes;
    final presets = <int>[..._defaultDurations, if (extra > 0) extra];
    final effectiveMinutes =
        presets.contains(selectedMinimalMinutes) ? selectedMinimalMinutes : 15;

    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: selectedTab == 1
            ? Column(
                key: const ValueKey('min-custom'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() => selectedTab = 0);
                      },
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 13),
                      label: const Text(
                        'Quick presets',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: iosBlue,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildCustomTab(),
                ],
              )
            : Column(
                key: const ValueKey('min-quick'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...presets.map(
                        (minutes) => _buildChoiceChip(
                          label: _shortDurationLabel(minutes),
                          selected: effectiveMinutes == minutes,
                          isExtra: minutes == extra,
                          onTap: busy
                              ? null
                              : () {
                                  HapticFeedback.selectionClick();
                                  setState(
                                    () => selectedMinimalMinutes = minutes,
                                  );
                                },
                        ),
                      ),
                      _buildChoiceChip(
                        label: 'Custom',
                        selected: false,
                        onTap: busy
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                setState(() => selectedTab = 1);
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _primaryButton(
                    label: 'Start ${_formatDurationLabel(effectiveMinutes)}',
                    onPressed: busy ? null : () => startTimer(effectiveMinutes),
                    radius: 28,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildMinimalLayout() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: _buildMinimalHero(),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildMinimalControls(),
            const SizedBox(height: 22),
            _buildFooter(),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LiquidBackdrop(
        active: _isMutedActive,
        silentMode: widget.targetMode == MuteTargetMode.silent,
        automationActive: activeSource.startsWith('schedule:') ||
            activeSource.startsWith('geofence:'),
        permissionMissing: !hasPermission,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 34,
                  ),
                  child: widget.layoutStyle == LayoutStyle.minimal
                      ? _buildMinimalLayout()
                      : _buildClockLayout(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CupertinoRingPainter extends CustomPainter {
  const _CupertinoRingPainter({
    required this.progress,
    required this.isDark,
    required this.trackColor,
    required this.rimColor,
    required this.startColor,
    required this.endColor,
  });

  final double progress;
  final bool isDark;
  final Color trackColor;
  final Color rimColor;
  final Color startColor;
  final Color endColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 12;
    const strokeWidth = 9.0;
    final ringRect = Rect.fromCircle(center: center, radius: radius);

    // Subtle frosted inner lens disc for Liquid Glass depth.
    final lensPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.045 : 0.42),
          Colors.white.withValues(alpha: isDark ? 0.015 : 0.14),
          Colors.transparent,
        ],
        stops: const [0.0, 0.72, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius - 5));
    canvas.drawCircle(center, radius - 5, lensPaint);

    // Recessed frosted track groove + subtle inner shadow.
    final grooveShadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.42 : 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 1.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    canvas.drawCircle(center, radius, grooveShadowPaint);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    // Subtle specular rim glint around outer glass edge.
    final outerRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = SweepGradient(
        colors: [
          rimColor.withValues(alpha: isDark ? 0.30 : 0.85),
          rimColor.withValues(alpha: isDark ? 0.06 : 0.20),
          rimColor.withValues(alpha: isDark ? 0.18 : 0.48),
          rimColor.withValues(alpha: isDark ? 0.30 : 0.85),
        ],
        stops: const [0.0, 0.38, 0.72, 1.0],
        transform: const GradientRotation(-3 * math.pi / 4),
      ).createShader(
        Rect.fromCircle(center: center, radius: radius + strokeWidth / 2),
      );
    canvas.drawCircle(center, radius + strokeWidth / 2 - 0.5, outerRimPaint);

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped > 0.001) {
      final sweep = 2 * math.pi * clamped;
      const startAngle = -math.pi / 2;

      // Soft outer glow behind the active arc.
      final outerGlowPaint = Paint()
        ..color = endColor.withValues(alpha: isDark ? 0.32 : 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 7.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9.0);
      canvas.drawArc(ringRect, startAngle, sweep, false, outerGlowPaint);

      // Start cap circle in startColor for a seamless 12 o'clock origin.
      final startPoint = Offset(
        center.dx + radius * math.cos(startAngle),
        center.dy + radius * math.sin(startAngle),
      );
      canvas.drawCircle(
        startPoint,
        strokeWidth / 2,
        Paint()..color = startColor,
      );

      // Liquid SweepGradient arc (#0A84FF -> #38BDF8).
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt
        ..shader = SweepGradient(
          startAngle: 0.0,
          endAngle: math.max(sweep, 0.02),
          tileMode: TileMode.clamp,
          colors: [startColor, endColor],
          transform: const GradientRotation(startAngle),
        ).createShader(ringRect);
      canvas.drawArc(ringRect, startAngle, sweep, false, arcPaint);

      // Subtle specular highlight along the active liquid arc.
      final glintPaint = Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.34 : 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 1.5),
        startAngle,
        sweep,
        false,
        glintPaint,
      );

      // Glowing tip bead at the leading edge.
      final tipAngle = startAngle + sweep;
      final tipCenter = Offset(
        center.dx + radius * math.cos(tipAngle),
        center.dy + radius * math.sin(tipAngle),
      );
      canvas.drawCircle(
        tipCenter,
        9.0,
        Paint()
          ..color = endColor.withValues(alpha: isDark ? 0.52 : 0.38)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.5),
      );
      canvas.drawCircle(
        tipCenter,
        strokeWidth / 2 + 0.6,
        Paint()..color = endColor,
      );
      canvas.drawCircle(
        tipCenter,
        2.2,
        Paint()..color = Colors.white.withValues(alpha: 0.92),
      );
    }
  }

  @override
  bool shouldRepaint(_CupertinoRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isDark != isDark ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.rimColor != rimColor ||
        oldDelegate.startColor != startColor ||
        oldDelegate.endColor != endColor;
  }
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({
    required this.channel,
    required this.initialThemeMode,
    required this.initialLayoutStyle,
    required this.initialExtraPreset,
    required this.initialTargetMode,
    required this.initialRestoreMode,
    required this.initialCompletionHaptic,
    required this.onThemeModeChanged,
    required this.onLayoutStyleChanged,
    required this.onExtraPresetChanged,
    required this.onTargetModeChanged,
    required this.onRestoreModeChanged,
    required this.onCompletionHapticChanged,
  });

  final MethodChannel channel;
  final MuteTargetMode initialTargetMode;
  final RestoreMode initialRestoreMode;
  final CompletionHaptic initialCompletionHaptic;
  final ValueChanged<MuteTargetMode> onTargetModeChanged;
  final ValueChanged<RestoreMode> onRestoreModeChanged;
  final ValueChanged<CompletionHaptic> onCompletionHapticChanged;

  final ThemeMode initialThemeMode;
  final LayoutStyle initialLayoutStyle;
  final int initialExtraPreset;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<LayoutStyle> onLayoutStyleChanged;
  final ValueChanged<int> onExtraPresetChanged;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late ThemeMode _themeMode;
  late LayoutStyle _layoutStyle;
  late int _extraPreset;
  late MuteTargetMode _targetMode = widget.initialTargetMode;
  late RestoreMode _restoreMode = widget.initialRestoreMode;
  late CompletionHaptic _completionHaptic = widget.initialCompletionHaptic;
  late Future<List<int>> _countsFuture = _fetchAutomationCounts();
  late final TextEditingController _presetController;
  String? _presetError;
  bool _presetSavedNotice = false;

  Future<List<int>> _fetchAutomationCounts() async {
    try {
      final schedules =
          await widget.channel.invokeMethod<List<dynamic>>('getSchedules') ??
              const [];
      final geofences =
          await widget.channel.invokeMethod<List<dynamic>>('getGeofences') ??
              const [];
      return [schedules.length, geofences.length];
    } catch (_) {
      return const [0, 0];
    }
  }

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode;
    _layoutStyle = widget.initialLayoutStyle;
    _extraPreset = widget.initialExtraPreset;
    _presetController = TextEditingController(
      text: _extraPreset > 0 ? '$_extraPreset' : '',
    );
  }

  @override
  void dispose() {
    _presetController.dispose();
    super.dispose();
  }

  void _applyExtraPreset(int minutes, {bool showSaved = false}) {
    widget.onExtraPresetChanged(minutes);
    setState(() {
      _extraPreset = minutes;
      _presetError = null;
      _presetSavedNotice = showSaved;
    });
    FocusScope.of(context).unfocus();
  }

  void _saveExtraPreset() {
    final raw = _presetController.text.trim();
    if (raw.isEmpty) {
      HapticFeedback.mediumImpact();
      _applyExtraPreset(0);
      return;
    }

    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 1 || parsed > 1440) {
      HapticFeedback.vibrate();
      setState(() {
        _presetError = 'Enter a whole number between 1 and 1440.';
        _presetSavedNotice = false;
      });
      return;
    }
    if (_defaultDurations.contains(parsed)) {
      HapticFeedback.vibrate();
      setState(() {
        _presetError =
            '${_formatDurationLabel(parsed)} is already a default preset.';
        _presetSavedNotice = false;
      });
      return;
    }

    HapticFeedback.mediumImpact();
    _applyExtraPreset(parsed, showSaved: true);
  }

  void _clearExtraPreset() {
    HapticFeedback.mediumImpact();
    _presetController.clear();
    _applyExtraPreset(0);
  }

  Widget _sectionLabel(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          color: color,
        ),
      ),
    );
  }

  Widget _sheetActionButton(
    String label, {
    required Color bg,
    required Color fg,
    required VoidCallback onPressed,
    double horizontal = 14,
  }) {
    return LiquidPressScale(
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: 10),
          minimumSize: Size.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = LiquidPalette.of(context);
    final titleColor = p.textPrimary;
    final sheetBlue = p.blue;
    final sheetRed = p.red;
    final sheetGreen = p.green;
    final textSecondary = p.textSecondary;

    final layoutOptions = [
      (
        style: LayoutStyle.clock,
        title: 'Cupertino Clock',
        subtitle: 'Thin progress ring & preset grid',
        icon: Icons.timer_outlined,
      ),
      (
        style: LayoutStyle.minimal,
        title: 'Minimalist Control',
        subtitle: 'Whitespace focus & thumb-zone pills',
        icon: Icons.tune_rounded,
      ),
    ];

    final themeOptions = [
      (
        mode: ThemeMode.light,
        label: 'Light',
        icon: Icons.wb_sunny_outlined,
      ),
      (
        mode: ThemeMode.dark,
        label: 'OLED Dark',
        icon: Icons.nightlight_outlined,
      ),
      (
        mode: ThemeMode.system,
        label: 'System',
        icon: Icons.brightness_6_outlined,
      ),
    ];

    return LiquidSheetShell(
      includeKeyboardInset: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          liquidSheetHeader(
            context: context,
            title: 'Settings',
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionLabel('LAYOUT', textSecondary),
                  LiquidGlassSurface(
                    borderRadius: 18,
                    blurSigma: 0,
                    elevated: true,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < layoutOptions.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 0.5,
                                thickness: 0.5,
                                indent: 48,
                                color: p.rimSubtle,
                              ),
                            InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                final chosen = layoutOptions[i].style;
                                widget.onLayoutStyleChanged(chosen);
                                setState(() => _layoutStyle = chosen);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      layoutOptions[i].icon,
                                      size: 20,
                                      color: _layoutStyle ==
                                              layoutOptions[i].style
                                          ? sheetBlue
                                          : textSecondary,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            layoutOptions[i].title,
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w500,
                                              color: titleColor,
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            layoutOptions[i].subtitle,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (_layoutStyle == layoutOptions[i].style)
                                      Icon(
                                        Icons.check_rounded,
                                        size: 20,
                                        color: sheetBlue,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _sectionLabel('APPEARANCE', textSecondary),
                  LiquidGlassSurface(
                    borderRadius: 18,
                    blurSigma: 0,
                    elevated: true,
                    padding: const EdgeInsets.all(4),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Row(
                        children: themeOptions.map((item) {
                          final selected = _themeMode == item.mode;
                          return Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                widget.onThemeModeChanged(item.mode);
                                setState(() => _themeMode = item.mode);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                curve: Curves.easeOutCubic,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? sheetBlue.withValues(
                                          alpha: p.isDark ? 0.20 : 0.14,
                                        )
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                  border: selected
                                      ? Border.all(
                                          color: sheetBlue.withValues(
                                            alpha: 0.55,
                                          ),
                                          width: 0.8,
                                        )
                                      : null,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      item.icon,
                                      size: 16,
                                      color: selected
                                          ? sheetBlue
                                          : textSecondary,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: selected
                                              ? sheetBlue
                                              : titleColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _sectionLabel('EXTRA QUICK PRESET', textSecondary),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                        child: Text(
                          '1 custom slot',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  LiquidGlassSurface(
                    borderRadius: 18,
                    blurSigma: 0,
                    elevated: true,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: p.trackBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: p.rimSubtle,
                                    width: 0.6,
                                  ),
                                ),
                                child: TextField(
                                  key: const ValueKey('extra_preset_input'),
                                  controller: _presetController,
                                  keyboardType: TextInputType.number,
                                  textInputAction: TextInputAction.done,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onSubmitted: (_) => _saveExtraPreset(),
                                  onChanged: (_) {
                                    if (_presetError != null ||
                                        _presetSavedNotice) {
                                      setState(() {
                                        _presetError = null;
                                        _presetSavedNotice = false;
                                      });
                                    }
                                  },
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: titleColor,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    hintText: 'e.g. 25',
                                    hintStyle: TextStyle(
                                      color: textSecondary,
                                      fontWeight: FontWeight.w400,
                                    ),
                                    suffixText: 'min',
                                    suffixStyle: TextStyle(
                                      color: textSecondary,
                                      fontSize: 13.5,
                                    ),
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _sheetActionButton(
                              'Save',
                              bg: sheetBlue,
                              fg: Colors.white,
                              onPressed: _saveExtraPreset,
                            ),
                            if (_extraPreset > 0) ...[
                              const SizedBox(width: 6),
                              _sheetActionButton(
                                'Clear',
                                bg: sheetRed.withValues(alpha: 0.14),
                                fg: sheetRed,
                                horizontal: 12,
                                onPressed: _clearExtraPreset,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_presetError != null)
                          Text(
                            _presetError!,
                            style: TextStyle(
                              fontSize: 12,
                              color: sheetRed,
                            ),
                          )
                        else if (_presetSavedNotice && _extraPreset > 0)
                          Text(
                            'Saved ${_formatDurationLabel(_extraPreset)} as your extra preset.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: sheetGreen,
                            ),
                          )
                        else
                          Text(
                            _extraPreset > 0
                                ? 'Active extra preset: ${_formatDurationLabel(_extraPreset)}'
                                : 'Add 1 custom minute preset (1–1440) alongside defaults.',
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _sectionLabel('SOUND & HAPTICS', textSecondary),
                  LiquidGlassSurface(
                    borderRadius: 18,
                    blurSigma: 0,
                    elevated: true,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _buildSegmentedSetting<MuteTargetMode>(
                          'Mute Mode',
                          const {
                            MuteTargetMode.vibrate: 'Vibrate',
                            MuteTargetMode.silent: 'Full Silent',
                          },
                          _targetMode,
                          sheetBlue,
                          titleColor,
                          (v) {
                            setState(() => _targetMode = v);
                            widget.onTargetModeChanged(v);
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildSegmentedSetting<RestoreMode>(
                          'Restore To',
                          const {
                            RestoreMode.previous: 'Previous',
                            RestoreMode.ring: 'Always Ring',
                          },
                          _restoreMode,
                          sheetBlue,
                          titleColor,
                          (v) {
                            setState(() => _restoreMode = v);
                            widget.onRestoreModeChanged(v);
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildSegmentedSetting<CompletionHaptic>(
                          'End Haptic',
                          const {
                            CompletionHaptic.double: 'Double',
                            CompletionHaptic.single: 'Single',
                            CompletionHaptic.off: 'Off',
                          },
                          _completionHaptic,
                          sheetBlue,
                          titleColor,
                          (v) {
                            setState(() => _completionHaptic = v);
                            widget.onCompletionHapticChanged(v);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _sectionLabel('AUTOMATION', textSecondary),
                  FutureBuilder<List<int>>(
                    future: _countsFuture,
                    builder: (context, snapshot) {
                      final counts = snapshot.data ?? const [0, 0];
                      return LiquidGlassSurface(
                        borderRadius: 18,
                        blurSigma: 0,
                        elevated: true,
                        child: Material(
                          type: MaterialType.transparency,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildAutomationTile(
                                icon: Icons.schedule_rounded,
                                title: 'Schedules',
                                subtitle: counts[0] == 1
                                    ? '1 weekly rule'
                                    : '${counts[0]} weekly rules',
                                accent: sheetBlue,
                                titleColor: titleColor,
                                subtitleColor: textSecondary,
                                onTap: () async {
                                  HapticFeedback.lightImpact();
                                  await showLiquidModalSheet<void>(
                                    context: context,
                                    builder: (_) => SchedulesSheet(
                                      channel: widget.channel,
                                      defaultTargetMode: _targetMode.name,
                                      defaultRestoreMode: _restoreMode.name,
                                    ),
                                  );
                                  if (mounted) {
                                    setState(() {
                                      _countsFuture = _fetchAutomationCounts();
                                    });
                                  }
                                },
                              ),
                              Divider(
                                height: 0.5,
                                thickness: 0.5,
                                indent: 48,
                                color: p.rimSubtle,
                              ),
                              _buildAutomationTile(
                                icon: Icons.location_on_outlined,
                                title: 'Location Places',
                                subtitle: counts[1] == 1
                                    ? '1 saved place'
                                    : '${counts[1]} saved places',
                                accent: sheetBlue,
                                titleColor: titleColor,
                                subtitleColor: textSecondary,
                                onTap: () async {
                                  HapticFeedback.lightImpact();
                                  await showLiquidModalSheet<void>(
                                    context: context,
                                    builder: (_) => GeofencesSheet(
                                      channel: widget.channel,
                                      defaultTargetMode: _targetMode.name,
                                      defaultRestoreMode: _restoreMode.name,
                                    ),
                                  );
                                  if (mounted) {
                                    setState(() {
                                      _countsFuture = _fetchAutomationCounts();
                                    });
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedSetting<T>(
    String label,
    Map<T, String> options,
    T selected,
    Color accent,
    Color primaryText,
    ValueChanged<T> onSelect,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: primaryText,
          ),
        ),
        const SizedBox(height: 8),
        LiquidSegmentedControl<T>(
          options: options,
          selected: selected,
          onSelect: onSelect,
          accentColor: accent,
          useBlur: false,
          compact: true,
        ),
      ],
    );
  }

  Widget _buildAutomationTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    required Color titleColor,
    required Color subtitleColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: subtitleColor),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: subtitleColor),
          ],
        ),
      ),
    );
  }
}
