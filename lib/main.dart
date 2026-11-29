import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SilentTimerApp());
}

class SilentTimerApp extends StatefulWidget {
  const SilentTimerApp({super.key});

  @override
  State<SilentTimerApp> createState() => _SilentTimerAppState();
}

class _SilentTimerAppState extends State<SilentTimerApp> {
  static const String _themePreferenceKey = 'silent_timer_theme_mode';
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString(_themePreferenceKey);
      if (!mounted) return;
      setState(() {
        _themeMode = switch (saved) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
      });
    } catch (_) {
      // Keep default system theme if preferences are unavailable.
    }
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    try {
      final preferences = await SharedPreferences.getInstance();
      final value = switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };
      await preferences.setString(_themePreferenceKey, value);
    } catch (_) {
      // The selected theme still applies for this app session.
    }
  }

  ThemeData _lightTheme() {
    const blue = Color(0xFF3478F6);
    const ink = Color(0xFF17253D);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF5F8FF),
      colorScheme: ColorScheme.fromSeed(
        seedColor: blue,
        brightness: Brightness.light,
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF5F8FF),
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFFE2EAF8)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF5F8FF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFD9E4F7)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFD9E4F7)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: blue, width: 1.6),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  ThemeData _darkTheme() {
    const electricBlue = Color(0xFF00BFFF);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.black,
      colorScheme: ColorScheme.fromSeed(
        seedColor: electricBlue,
        brightness: Brightness.dark,
        surface: const Color(0xFF0C0C0F),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF0C0C0F),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF18364A)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF101014),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF254257)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF254257)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: electricBlue, width: 1.6),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Silent Timer',
      debugShowCheckedModeBanner: false,
      theme: _lightTheme(),
      darkTheme: _darkTheme(),
      themeMode: _themeMode,
      home: SilentTimerHome(
        themeMode: _themeMode,
        onThemeModeChanged: _setThemeMode,
      ),
    );
  }
}

class SilentTimerHome extends StatefulWidget {
  const SilentTimerHome({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<SilentTimerHome> createState() => _SilentTimerHomeState();
}

class _SilentTimerHomeState extends State<SilentTimerHome>
    with WidgetsBindingObserver {
  static const platform = MethodChannel('com.manik.silenttimer/silent_timer');

  final List<int> durations = [5, 15, 30, 60, 120];
  final TextEditingController customMinutesController =
      TextEditingController(text: '10');

  bool hasPermission = false;
  bool canExactAlarms = true;
  bool hasNotificationPermission = true;
  bool ignoringBatteryOptimizations = true;
  bool busy = false;
  bool _handlingTileLaunch = false;
  bool _askedNotificationOnce = false;
  bool _appResumed = true;
  String status = 'Checking permission...';
  int remainingSeconds = 0;
  int customMinutes = 10;
  Timer? countdownTimer;
  int selectedTab = 0;

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  Color get accent => isDark
      ? const Color(0xFF00BFFF)
      : const Color(0xFF3478F6);
  Color get muted => isDark
      ? const Color(0xFF9AB0BF)
      : const Color(0xFF687B98);
  Color get panelColor =>
      isDark ? const Color(0xFF0C0C0F) : Colors.white;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    initialize();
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
    await handleTileLaunch();
  }

  Future<void> handleTileLaunch() async {
    if (_handlingTileLaunch || !mounted) return;

    try {
      final action =
          await platform.invokeMethod<String>('getLaunchAction');
      if (action != 'com.manik.silenttimer.CHOOSE_DURATION') return;

      await platform.invokeMethod<bool>('clearLaunchAction');
      if (!mounted) return;

      _handlingTileLaunch = true;
      try {
        final selectedMinutes = await showModalBottomSheet<int>(
          context: context,
          showDragHandle: true,
          isScrollControlled: false,
          builder: (sheetContext) {
            final options = <int>[5, 15, 30, 60, 120, 480];
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(8, 4, 8, 12),
                      child: Text(
                        'Start Silent Timer',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    ...options.map((minutes) {
                      final label = durationLabel(minutes);
                      return ListTile(
                        leading: const Icon(Icons.timer_outlined),
                        title: Text(label),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.pop(sheetContext, minutes),
                      );
                    }),
                  ],
                ),
              ),
            );
          },
        );

        if (selectedMinutes != null && mounted) {
          await startTimer(selectedMinutes);
        }
      } finally {
        _handlingTileLaunch = false;
      }
    } on MissingPluginException {
      _handlingTileLaunch = false;
    } on PlatformException {
      _handlingTileLaunch = false;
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

  Future<bool> _invokeBoolOr(String method, bool fallback) async {
    try {
      return await platform.invokeMethod<bool>(method) ?? fallback;
    } on MissingPluginException {
      return fallback;
    } on PlatformException {
      return fallback;
    }
  }

  Future<void> checkPermission() async {
    try {
      final granted =
          await platform.invokeMethod<bool>('hasPermission') ?? false;
      final exactAlarms = await _invokeBoolOr('canScheduleExactAlarms', true);
      final notifications =
          await _invokeBoolOr('hasNotificationPermission', true);
      final batteryUnrestricted =
          await _invokeBoolOr('isIgnoringBatteryOptimizations', true);

      if (!mounted) return;
      setState(() {
        hasPermission = granted;
        canExactAlarms = exactAlarms;
        hasNotificationPermission = notifications;
        ignoringBatteryOptimizations = batteryUnrestricted;
        if (!granted) {
          status = 'Permission required to change sound mode';
        } else if (remainingSeconds == 0) {
          status = 'Ready when you are';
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
      final milliseconds =
          await platform.invokeMethod<int>('getRemainingTime') ?? 0;
      if (!mounted) return;
      final seconds = (milliseconds / 1000).ceil();
      final wasActive = remainingSeconds > 0;
      setState(() {
        remainingSeconds = seconds;
        if (seconds > 0) {
          status = 'Your quiet time is in progress';
        } else if (wasActive && hasPermission) {
          status = 'Timer finished; sound mode restored';
        } else if (hasPermission &&
            status == 'Checking permission...') {
          status = 'Ready when you are';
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

  Future<void> openExactAlarmSettings() => _openNativeSettings(
        'openExactAlarmSettings',
        'Could not open alarm settings',
      );

  Future<void> openBatterySettings() => _openNativeSettings(
        'openBatteryOptimizationSettings',
        'Could not open battery settings',
      );

  Future<void> requestNotificationPermission() async {
    try {
      await platform.invokeMethod('requestNotificationPermission');
    } on PlatformException {
      // Timer still works without notification permission.
    }
  }

  Future<void> startTimer(int minutes) async {
    if (minutes < 1 || minutes > 1440) {
      setState(() => status = 'Choose between 1 and 1440 minutes');
      return;
    }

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
        await refreshCountdown();
        if (!mounted) return;
        setState(() => status = 'Your quiet time is in progress');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Timer started for ${durationLabel(minutes)}'),
          ),
        );
      } else {
        setState(() => status = 'Grant access in Settings, then try again');
      }

      await checkPermission();
      await refreshCountdown();
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(
        () => status = 'Error: ${e.message ?? 'Unable to start timer'}',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stopTimer() async {
    if (busy) return;

    setState(() => busy = true);
    try {
      final stopped = await platform.invokeMethod<bool>('stopTimer') ?? false;
      if (!mounted) return;

      await refreshCountdown();
      if (!mounted) return;

      setState(() {
        remainingSeconds = 0;
        status = stopped
            ? 'Timer stopped; previous sound mode restored'
            : 'Timer stopped, but sound mode could not be restored';
      });
      _syncUiTicker();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            stopped ? 'Timer stopped' : 'Check sound mode access in Settings',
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

  void updateCustomMinutes(String value) {
    final parsed = int.tryParse(value.trim());
    setState(() => customMinutes = parsed ?? 0);
  }

  String durationLabel(int minutes) {
    if (minutes < 60) return '$minutes min';
    if (minutes == 60) return '1 hour';
    if (minutes % 60 == 0) return '${minutes ~/ 60} hours';
    return '$minutes min';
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

  Future<void> showThemeSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: panelColor,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Appearance',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text('Choose how Silent Timer looks.', style: TextStyle(color: muted)),
                const SizedBox(height: 16),
                _themeOption(
                  context: sheetContext,
                  mode: ThemeMode.light,
                  title: 'Day mode',
                  subtitle: 'White and soft blue',
                  icon: Icons.light_mode_rounded,
                ),
                _themeOption(
                  context: sheetContext,
                  mode: ThemeMode.dark,
                  title: 'Dark mode',
                  subtitle: 'Pure black and electric blue',
                  icon: Icons.dark_mode_rounded,
                ),
                _themeOption(
                  context: sheetContext,
                  mode: ThemeMode.system,
                  title: 'System default',
                  subtitle: 'Follow your phone theme',
                  icon: Icons.settings_suggest_rounded,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _themeOption({
    required BuildContext context,
    required ThemeMode mode,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = widget.themeMode == mode;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, color: selected ? accent : muted),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: selected
          ? Icon(Icons.check_circle_rounded, color: accent)
          : const Icon(Icons.circle_outlined),
      onTap: () {
        widget.onThemeModeChanged(mode);
        Navigator.pop(context);
      },
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(Icons.timer_rounded, color: accent, size: 27),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Silent Timer',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              Text(
                'YOUR PEACEFUL SPACE',
                style: TextStyle(
                  color: muted,
                  fontSize: 10,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Appearance settings',
          onPressed: showThemeSettings,
          icon: const Icon(Icons.palette_outlined),
        ),
      ],
    );
  }

  Widget _buildBackgroundFixes() {
    final actions = <Widget>[];
    if (!ignoringBatteryOptimizations) {
      actions.add(
        ActionChip(
          avatar: Icon(Icons.battery_saver_rounded, size: 16, color: accent),
          label: const Text('Allow background running'),
          onPressed: openBatterySettings,
        ),
      );
    }
    if (!canExactAlarms) {
      actions.add(
        ActionChip(
          avatar: Icon(Icons.alarm_rounded, size: 16, color: accent),
          label: const Text('Allow exact alarms'),
          onPressed: openExactAlarmSettings,
        ),
      );
    }
    if (!hasNotificationPermission) {
      actions.add(
        ActionChip(
          avatar: Icon(Icons.notifications_active_outlined, size: 16, color: accent),
          label: const Text('Show timer notification'),
          onPressed: requestNotificationPermission,
        ),
      );
    }
    if (actions.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: actions,
      ),
    );
  }

  Widget _buildTimerCard() {
    final active = remainingSeconds > 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.13),
                shape: BoxShape.circle,
              ),
              child: Icon(
                active ? Icons.vibration_rounded : Icons.spa_rounded,
                size: 30,
                color: accent,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              active ? 'QUIET TIME IN PROGRESS' : 'READY FOR SOME QUIET?',
              style: TextStyle(
                color: muted,
                fontSize: 11,
                letterSpacing: 1.35,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              active ? formatTime(remainingSeconds) : 'Ready',
              style: TextStyle(
                fontSize: active ? 48 : 34,
                height: 1.15,
                letterSpacing: active ? 1 : 0,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (active) ...[
              const SizedBox(height: 5),
              Text('remaining', style: TextStyle(color: muted)),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: busy ? null : stopTimer,
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Text('Stop Timer'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: Colors.redAccent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF071923)
                    : const Color(0xFFEDF4FF),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.vibration_rounded, size: 16, color: accent),
                  const SizedBox(width: 6),
                  Text(
                    'Vibration mode',
                    style: TextStyle(
                      color: accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(width: 1, height: 14, color: accent.withValues(alpha: 0.4)),
                  const SizedBox(width: 12),
                  Icon(Icons.do_not_disturb_off_rounded, size: 16, color: accent),
                  const SizedBox(width: 5),
                  Text(
                    'DND OFF',
                    style: TextStyle(
                      color: accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(status, textAlign: TextAlign.center, style: TextStyle(color: muted)),
            if (!hasPermission) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: openSettings,
                  icon: const Icon(Icons.settings_rounded),
                  label: const Text('Grant sound mode access'),
                ),
              ),
            ] else
              _buildBackgroundFixes(),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(subtitle, style: TextStyle(color: muted, fontSize: 13)),
      ],
    );
  }

  Widget _buildDurationCard(int minutes) {
    final label = durationLabel(minutes);
    final icon = minutes < 30
        ? Icons.bolt_rounded
        : minutes < 60
            ? Icons.schedule_rounded
            : Icons.hourglass_bottom_rounded;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: busy || !hasPermission ? null : () => startTimer(minutes),
      child: Opacity(
        opacity: busy || !hasPermission ? 0.5 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 15),
          decoration: BoxDecoration(
            color: panelColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF18364A)
                  : const Color(0xFFE2EAF8),
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: accent, size: 22),
              const SizedBox(height: 9),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Quick duration', 'Pick a preset and get back to it.'),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: durations.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 92,
          ),
          itemBuilder: (_, index) => _buildDurationCard(durations[index]),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => setState(() => selectedTab = 1),
            icon: const Icon(Icons.tune_rounded),
            label: const Text('Set a custom duration'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCustomTab() {
    final valid = customMinutes >= 1 && customMinutes <= 1440;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Custom duration', 'Set any time from 1 minute to 24 hours.'),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: customMinutesController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    labelText: 'Duration in minutes',
                    hintText: 'For example, 45',
                    suffixText: 'min',
                  ),
                  onChanged: updateCustomMinutes,
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [10, 20, 45, 90, 180].map((minutes) {
                    return ActionChip(
                      label: Text('$minutes min'),
                      onPressed: () {
                        customMinutesController.text = '$minutes';
                        setState(() => customMinutes = minutes);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: busy || !hasPermission || !valid
                      ? null
                      : () => startTimer(customMinutes),
                  icon: const Icon(Icons.timer_rounded),
                  label: Text(
                    valid ? 'Start ${durationLabel(customMinutes)}' : 'Enter valid time',
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
                if (!valid) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Enter a whole number between 1 and 1440.',
                    style: TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomInfo() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.check_circle_outline_rounded, color: accent, size: 20),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            'When the timer ends, your previous sound mode is restored automatically, even in the background.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.4),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            _buildHeader(),
            const SizedBox(height: 22),
            _buildTimerCard(),
            const SizedBox(height: 26),
            Row(
              children: [
                Expanded(
                  child: _TabChoice(
                    title: 'Quick',
                    icon: Icons.bolt_rounded,
                    selected: selectedTab == 0,
                    onTap: () => setState(() => selectedTab = 0),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TabChoice(
                    title: 'Custom',
                    icon: Icons.tune_rounded,
                    selected: selectedTab == 1,
                    onTap: () => setState(() => selectedTab = 1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: KeyedSubtree(
                key: ValueKey(selectedTab),
                child: selectedTab == 0 ? _buildQuickTab() : _buildCustomTab(),
              ),
            ),
            const SizedBox(height: 24),
            _buildBottomInfo(),
            const SizedBox(height: 10),
            Center(
              child: TextButton.icon(
                onPressed: initialize,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Refresh status'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabChoice extends StatelessWidget {
  const _TabChoice({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? const Color(0xFF00BFFF) : const Color(0xFF3478F6);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: dark ? 0.16 : 0.10)
              : (dark ? const Color(0xFF0C0C0F) : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? accent
                : (dark ? const Color(0xFF18364A) : const Color(0xFFE2EAF8)),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: selected ? accent : null),
            const SizedBox(width: 7),
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? accent : null)),
          ],
        ),
      ),
    );
  }
}
