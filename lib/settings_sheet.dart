import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'automation_sheets.dart';
import 'liquid_glass.dart';
import 'timer_bridge.dart';

class SettingsSheet extends StatefulWidget {
  const SettingsSheet({
    super.key,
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
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  late ThemeMode _themeMode;
  late LayoutStyle _layoutStyle;
  late int _extraPreset;
  late MuteTargetMode _targetMode = widget.initialTargetMode;
  late RestoreMode _restoreMode = widget.initialRestoreMode;
  late CompletionHaptic _completionHaptic = widget.initialCompletionHaptic;
  late Future<List<int>> _countsFuture = _fetchAutomationCounts();
  late Future<ReliabilityHealth?> _healthFuture = getReliabilityHealth();
  late final TextEditingController _presetController;
  String? _presetError;
  bool _presetSavedNotice = false;
  String? _backupNotice;
  bool _backupIsError = false;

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
    if (defaultDurations.contains(parsed)) {
      HapticFeedback.vibrate();
      setState(() {
        _presetError =
            '${formatDurationLabel(parsed)} is already a default preset.';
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

  Future<void> _handleExportBackup() async {
    HapticFeedback.lightImpact();
    final res = await exportBackupJson();
    if (!mounted) return;
    if (res.status == 'saved') {
      HapticFeedback.mediumImpact();
      setState(() {
        _backupIsError = false;
        _backupNotice =
            'Saved ${res.schedulesCount} schedule(s), ${res.geofencesCount} place(s).';
      });
    }
  }

  Future<void> _handleImportBackup() async {
    HapticFeedback.lightImpact();
    final res = await importBackupJson();
    if (!mounted) return;
    if (res.status == 'restored') {
      HapticFeedback.mediumImpact();
      setState(() {
        _backupIsError = false;
        _backupNotice =
            'Restored ${res.schedulesCount} schedule(s), ${res.geofencesCount} place(s).';
        _countsFuture = _fetchAutomationCounts();
        _healthFuture = getReliabilityHealth();
      });
    } else if (res.status == 'invalid') {
      HapticFeedback.vibrate();
      setState(() {
        _backupIsError = true;
        _backupNotice = 'Invalid or oversized backup file.';
      });
    }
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
                            'Saved ${formatDurationLabel(_extraPreset)} as your extra preset.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: sheetGreen,
                            ),
                          )
                        else
                          Text(
                            _extraPreset > 0
                                ? 'Active extra preset: ${formatDurationLabel(_extraPreset)}'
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
                  FutureBuilder<List<int>>(
                    future: _countsFuture,
                    builder: (context, countSnap) {
                      final counts = countSnap.data ?? const [0, 0];
                      return FutureBuilder<ReliabilityHealth?>(
                        future: _healthFuture,
                        builder: (context, healthSnap) {
                          final health = healthSnap.data;
                          if (health == null) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _sectionLabel(
                                'RELIABILITY HEALTH',
                                textSecondary,
                              ),
                              _buildHealthStrip(
                                p: p,
                                health: health,
                                hasGeofences: counts[1] > 0,
                              ),
                              const SizedBox(height: 18),
                            ],
                          );
                        },
                      );
                    },
                  ),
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
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: LiquidPressScale(
                          child: LiquidGlassSurface(
                            borderRadius: 14,
                            blurSigma: 0,
                            elevated: true,
                            child: Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _handleExportBackup,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.file_upload_outlined,
                                        size: 17,
                                        color: sheetBlue,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Export Backup',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: titleColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: LiquidPressScale(
                          child: LiquidGlassSurface(
                            borderRadius: 14,
                            blurSigma: 0,
                            elevated: true,
                            child: Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _handleImportBackup,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.file_download_outlined,
                                        size: 17,
                                        color: sheetBlue,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Import Backup',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: titleColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_backupNotice != null) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        _backupNotice!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _backupIsError ? sheetRed : sheetGreen,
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

  Widget _buildHealthStrip({
    required LiquidPalette p,
    required ReliabilityHealth health,
    required bool hasGeofences,
  }) {
    final items = <({String label, bool ok, String target})>[
      (
        label: 'Battery Optimization',
        ok: health.ignoringBatteryOptimizations,
        target: 'battery',
      ),
      (
        label: 'Exact Alarms',
        ok: health.canScheduleExactAlarms,
        target: 'exact_alarm',
      ),
      (
        label: 'DND Access',
        ok: health.dndAccessGranted,
        target: 'dnd',
      ),
      if (hasGeofences || !health.backgroundLocationGranted)
        (
          label: 'Background Location',
          ok: health.backgroundLocationGranted,
          target: 'location',
        ),
      (
        label: 'Live Updates',
        ok: health.promotedNotificationsAllowed,
        target: 'notifications',
      ),
    ];

    return LiquidGlassSurface(
      borderRadius: 18,
      blurSigma: 0,
      elevated: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: items.map((item) {
          final color = item.ok ? p.green : p.orange;
          return LiquidPressScale(
            enabled: !item.ok,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: item.ok
                  ? null
                  : () async {
                      HapticFeedback.lightImpact();
                      await openReliabilitySetting(item.target);
                      if (mounted) {
                        setState(() {
                          _healthFuture = getReliabilityHealth();
                        });
                      }
                    },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: p.isDark ? 0.16 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: color.withValues(alpha: p.isDark ? 0.45 : 0.35),
                    width: 0.7,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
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
