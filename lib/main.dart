import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'automation_sheets.dart';
import 'home_cupertino_layout.dart';
import 'home_minimal_layout.dart';
import 'liquid_glass.dart';
import 'settings_sheet.dart';
import 'timer_bridge.dart';

export 'timer_bridge.dart'
    show LayoutStyle, MuteTargetMode, RestoreMode, CompletionHaptic;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final initialPrefs = await readInitialPrefs();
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
        sanitizeExtraPreset(widget.initialExtraPresetMinutes);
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
    final loaded = await readInitialPrefs();
    if (!mounted) return;
    setState(() {
      _themeMode = widget.initialThemeMode ?? loaded.themeMode;
      _layoutStyle = widget.initialLayoutStyle ?? loaded.layoutStyle;
      _extraPresetMinutes = sanitizeExtraPreset(
        widget.initialExtraPresetMinutes ?? loaded.extraPresetMinutes,
      );
      _targetMode = widget.initialTargetMode ?? loaded.targetMode;
      _restoreMode = widget.initialRestoreMode ?? loaded.restoreMode;
      _completionHaptic =
          widget.initialCompletionHaptic ?? loaded.completionHaptic;
      _recentDurations = widget.initialRecentDurations ?? loaded.recentDurations;
    });
  }

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
    persistPref('setThemeMode', {'mode': mode.name});
  }

  void _setLayoutStyle(LayoutStyle style) {
    setState(() => _layoutStyle = style);
    persistPref('setLayoutStyle', {'style': style.name});
  }

  void _setExtraPresetMinutes(int minutes) {
    final sanitized = sanitizeExtraPreset(minutes);
    setState(() => _extraPresetMinutes = sanitized);
    persistPref('setExtraPresetMinutes', {'minutes': sanitized});
  }

  void _setTargetMode(MuteTargetMode mode) {
    setState(() => _targetMode = mode);
    persistPref('setTargetMode', {'mode': mode.name});
  }

  void _setRestoreMode(RestoreMode mode) {
    setState(() => _restoreMode = mode);
    persistPref('setRestoreMode', {'mode': mode.name});
  }

  void _setCompletionHaptic(CompletionHaptic pattern) {
    setState(() => _completionHaptic = pattern);
    persistPref('setCompletionHaptic', {'pattern': pattern.name});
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
        backgroundColor:
            isDark ? const Color(0xFF1A202E) : const Color(0xFFFDFEFF),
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
  static const MethodChannel platform = silentTimerChannel;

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
  String? activeAutomationReason;
  NextAlarmClockInfo? nextAlarmClock;
  int remainingSeconds = 0;
  int remainingMs = 0;
  int totalDurationMs = 0;
  int customMinutes = 10;
  int selectedMinimalMinutes = 15;
  List<int> recentCustomDurations = const [];
  Timer? countdownTimer;
  int selectedTab = 0;
  final ValueNotifier<CountdownSnapshot> _countdownNotifier =
      ValueNotifier<CountdownSnapshot>(const CountdownSnapshot());

  void _publishCountdownSnapshot() {
    final next = CountdownSnapshot(
      remainingMs: remainingMs,
      remainingSeconds: remainingSeconds,
      totalDurationMs: totalDurationMs,
      ringProgress: _ringProgress,
      status: status,
    );
    if (_countdownNotifier.value != next) {
      _countdownNotifier.value = next;
    }
  }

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
      } else if (!defaultDurations.contains(selectedMinimalMinutes)) {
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
        totalDurationMs = saved;
        _publishCountdownSnapshot();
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
    await _refreshNextAlarmClock();
    await _refreshRecentDurations();
    await handleTileLaunch();
    await handleSharedLocationLaunch();
  }

  Future<void> _refreshNextAlarmClock() async {
    final alarm = await getNextAlarmClock();
    if (!mounted) return;
    setState(() => nextAlarmClock = alarm);
  }

  Future<void> _refreshRecentDurations() async {
    try {
      final raw =
          await platform.invokeMethod<List<dynamic>>('getRecentDurations');
      final cleaned = sanitizeRecentDurations(raw);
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
                                      formatDurationLabel(options[i]),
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
      final raw = await invokePrefsOr<Map<dynamic, dynamic>?>(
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
    _countdownNotifier.dispose();
    customMinutesController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> checkPermission() async {
    try {
      final granted =
          await platform.invokeMethod<bool>('hasPermission') ?? false;
      final exactAlarms =
          await invokePrefsOr<bool>('canScheduleExactAlarms', true);
      final notifications =
          await invokePrefsOr<bool>('hasNotificationPermission', true);
      final batteryUnrestricted =
          await invokePrefsOr<bool>('isIgnoringBatteryOptimizations', true);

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
      _publishCountdownSnapshot();
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => status = 'Sound controls unavailable on this platform');
      _publishCountdownSnapshot();
    } on PlatformException {
      if (!mounted) return;
      setState(() => status = 'Could not check permission');
      _publishCountdownSnapshot();
    }
  }

  Future<void> refreshCountdown() async {
    try {
      int milliseconds = 0;
      int knownTotal = totalDurationMs;
      String nextSource = '';
      String nextLabel = '';
      String? nextReason;

      final activeMap =
          await invokePrefsOr<Map<dynamic, dynamic>?>('getActiveState', null);
      if (activeMap != null) {
        final snapshot = TimerStatusSnapshot.fromMap(activeMap);
        milliseconds = snapshot.remainingMs;
        if (snapshot.totalDurationMs > 0) knownTotal = snapshot.totalDurationMs;
        nextSource = snapshot.source;
        nextLabel = snapshot.label;
        nextReason = snapshot.activeAutomationReason;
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
      final structuralChanged = (remainingSeconds > 0) != (seconds > 0) ||
          activeSource != nextSource ||
          activeLabel != nextLabel ||
          activeAutomationReason != nextReason;

      void applyUpdate() {
        remainingMs = milliseconds;
        remainingSeconds = seconds;
        activeSource = nextSource;
        activeLabel = nextLabel;
        activeAutomationReason = nextReason;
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
      }

      if (structuralChanged) {
        setState(applyUpdate);
      } else {
        applyUpdate();
      }
      _publishCountdownSnapshot();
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
      _publishCountdownSnapshot();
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
      _publishCountdownSnapshot();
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
        totalDurationMs = minutes * 60 * 1000;
      } else {
        status = 'Grant access in Settings, then try again';
      }
      _publishCountdownSnapshot();

      await checkPermission();
      await refreshCountdown();
      await _refreshRecentDurations();
      if (!mounted || !started) return;

      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text('Timer started for ${formatDurationLabel(minutes)}'),
          ),
        );
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(
        () => status = 'Error: ${e.message ?? 'Unable to start timer'}',
      );
      _publishCountdownSnapshot();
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
      _publishCountdownSnapshot();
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
      _publishCountdownSnapshot();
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
      builder: (_) => SettingsSheet(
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
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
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
              'Restores at ${formatEndsAtClock(customMinutes)}',
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _primaryButton(
          label: valid
              ? 'Start ${formatDurationLabel(customMinutes)}'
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

  Widget? _buildNextAlarmChip() {
    final alarm = nextAlarmClock;
    if (alarm == null || _isMutedActive || !hasPermission || busy) {
      return null;
    }
    return LiquidPressScale(
      child: LiquidGlassSurface(
        borderRadius: 20,
        blurSigma: 12,
        elevated: true,
        tintColor: iosCyan,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => startTimer(alarm.remainingMinutes),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.alarm_rounded, size: 15, color: iosCyan),
                  const SizedBox(width: 6),
                  Text(
                    'Until ${formatEpochClock(alarm.triggerTimeMillis)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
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
  }

  Widget? _buildAutomationReasonPill() {
    final reason = activeAutomationReason;
    if (reason == null || reason.isEmpty) return null;
    return LiquidGlassSurface(
      borderRadius: 18,
      blurSigma: 12,
      tintColor: iosBlue,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Text(
        'Active: $reason',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: iosBlue,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final header = _buildHeader();
    final footer = _buildFooter();
    final backgroundHelpers = _buildBackgroundHelpers();
    final nextAlarmChip = _buildNextAlarmChip();
    final automationReasonPill = _buildAutomationReasonPill();
    final customTab = _buildCustomTab();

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
                      ? HomeMinimalLayout(
                          header: header,
                          footer: footer,
                          backgroundHelpers: backgroundHelpers,
                          nextAlarmChip: nextAlarmChip,
                          automationReasonPill: automationReasonPill,
                          customTab: customTab,
                          choiceChipBuilder: ({
                            required label,
                            required selected,
                            required onTap,
                            bool isExtra = false,
                          }) =>
                              _buildChoiceChip(
                            label: label,
                            selected: selected,
                            onTap: onTap,
                            isExtra: isExtra,
                          ),
                          primaryButtonBuilder: _primaryButton,
                          stopButtonBuilder: _stopButton,
                          extendPillBuilder: _extendPill,
                          targetMode: widget.targetMode,
                          countdownListenable: _countdownNotifier,
                          hasActiveTimer: remainingSeconds > 0,
                          isMutedActive: _isMutedActive,
                          activeSource: activeSource,
                          activeLabel: activeLabel,
                          hasPermission: hasPermission,
                          busy: busy,
                          selectedTab: selectedTab,
                          extraPresetMinutes: widget.extraPresetMinutes,
                          selectedMinimalMinutes: selectedMinimalMinutes,
                          onSelectTab: (index) =>
                              setState(() => selectedTab = index),
                          onSelectMinimalMinutes: (minutes) =>
                              setState(() => selectedMinimalMinutes = minutes),
                          onStartTimer: startTimer,
                          onOpenSettings: openSettings,
                        )
                      : HomeCupertinoLayout(
                          header: header,
                          footer: footer,
                          backgroundHelpers: backgroundHelpers,
                          nextAlarmChip: nextAlarmChip,
                          automationReasonPill: automationReasonPill,
                          customTab: customTab,
                          stopButtonBuilder: (label) => _stopButton(label),
                          extendPillBuilder: _extendPill,
                          primaryButtonBuilder: ({
                            required label,
                            required onPressed,
                          }) =>
                              _primaryButton(
                            label: label,
                            onPressed: onPressed,
                          ),
                          countdownListenable: _countdownNotifier,
                          hasActiveTimer: remainingSeconds > 0,
                          isMutedActive: _isMutedActive,
                          activeLabel: activeLabel,
                          hasPermission: hasPermission,
                          busy: busy,
                          selectedTab: selectedTab,
                          extraPresetMinutes: widget.extraPresetMinutes,
                          onSelectTab: (index) =>
                              setState(() => selectedTab = index),
                          onStartTimer: startTimer,
                          onOpenSettings: openSettings,
                        ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
