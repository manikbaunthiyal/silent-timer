import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'liquid_glass.dart';
import 'timer_bridge.dart';

class HomeMinimalLayout extends StatelessWidget {
  const HomeMinimalLayout({
    super.key,
    required this.header,
    required this.footer,
    required this.backgroundHelpers,
    required this.nextAlarmChip,
    required this.automationReasonPill,
    required this.customTab,
    required this.choiceChipBuilder,
    required this.primaryButtonBuilder,
    required this.stopButtonBuilder,
    required this.extendPillBuilder,
    required this.targetMode,
    required this.countdownListenable,
    required this.hasActiveTimer,
    required this.isMutedActive,
    required this.activeSource,
    required this.activeLabel,
    required this.hasPermission,
    required this.busy,
    required this.selectedTab,
    required this.extraPresetMinutes,
    required this.selectedMinimalMinutes,
    required this.onSelectTab,
    required this.onSelectMinimalMinutes,
    required this.onStartTimer,
    required this.onOpenSettings,
  });

  final Widget header;
  final Widget footer;
  final Widget backgroundHelpers;
  final Widget? nextAlarmChip;
  final Widget? automationReasonPill;
  final Widget customTab;
  final Widget Function({
    required String label,
    required bool selected,
    required VoidCallback? onTap,
    bool isExtra,
  }) choiceChipBuilder;
  final Widget Function({
    required String label,
    required VoidCallback? onPressed,
    double radius,
  }) primaryButtonBuilder;
  final Widget Function(String label, {bool expand}) stopButtonBuilder;
  final Widget Function(int minutes) extendPillBuilder;

  final MuteTargetMode targetMode;
  final ValueListenable<CountdownSnapshot> countdownListenable;
  final bool hasActiveTimer;
  final bool isMutedActive;
  final String activeSource;
  final String activeLabel;
  final bool hasPermission;
  final bool busy;
  final int selectedTab;
  final int extraPresetMinutes;
  final int selectedMinimalMinutes;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onSelectMinimalMinutes;
  final ValueChanged<int> onStartTimer;
  final VoidCallback onOpenSettings;

  Widget _buildHero(BuildContext context) {
    final palette = LiquidPalette.of(context);
    final isDark = palette.isDark;
    final isAuto = activeSource.startsWith('schedule:') ||
        activeSource.startsWith('geofence:');
    final kicker = !hasPermission
        ? 'PERMISSION REQUIRED'
        : activeSource.startsWith('schedule:')
            ? 'SCHEDULE ACTIVE'
            : activeSource.startsWith('geofence:')
                ? 'LOCATION ACTIVE'
                : hasActiveTimer
                    ? 'QUIET TIME ACTIVE'
                    : targetMode == MuteTargetMode.silent
                        ? 'FULL SILENT'
                        : 'VIBRATION ONLY';
    final kickerColor = !hasPermission
        ? palette.orange
        : ((hasActiveTimer || isAuto)
            ? (isDark ? palette.cyan : palette.blue)
            : palette.textSecondary);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LiquidGlassSurface(
          borderRadius: 20,
          blurSigma: 12,
          tintColor:
              (hasActiveTimer || isAuto || !hasPermission) ? kickerColor : null,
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
        RepaintBoundary(
          child: ValueListenableBuilder<CountdownSnapshot>(
            valueListenable: countdownListenable,
            builder: (context, snap, _) {
              final active = snap.remainingSeconds > 0;
              final caption = active
                  ? snap.status
                  : isAuto
                      ? (activeLabel.isNotEmpty
                          ? activeLabel
                          : 'Automation rule active')
                      : (!hasPermission
                          ? 'Allow sound mode access below'
                          : (snap.status == 'Tap a duration'
                              ? 'Select a duration below · 15m ends ${formatEndsAtClock(15)}'
                              : snap.status));
              return Column(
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
                          ? formatCountdownTime(snap.remainingSeconds)
                          : (isAuto ? 'Quiet' : 'Ready'),
                      key: ValueKey(
                        active
                            ? 'min-time'
                            : (isAuto ? 'min-quiet' : 'min-ready'),
                      ),
                      style: TextStyle(
                        fontSize:
                            active ? (snap.remainingSeconds >= 3600 ? 52 : 68) : 60,
                        fontWeight: FontWeight.w200,
                        letterSpacing: -2.0,
                        height: 1.0,
                        color: palette.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (active) ...[
                    const SizedBox(height: 22),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.0, end: snap.ringProgress),
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) {
                        final clamped = value.clamp(0.0, 1.0);
                        return Container(
                          width: 232,
                          height: 8,
                          decoration: BoxDecoration(
                            color: palette.trackBg,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: palette.rimSubtle,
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
                                  colors: [palette.blue, palette.cyan],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: palette.cyan.withValues(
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
                      color: palette.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (automationReasonPill != null) ...[
          const SizedBox(height: 10),
          automationReasonPill!,
        ],
        if (hasPermission) backgroundHelpers,
      ],
    );
  }

  Widget _buildControls(BuildContext context) {
    final palette = LiquidPalette.of(context);
    final active = hasActiveTimer;
    if (!hasPermission) {
      return primaryButtonBuilder(
        label: 'Grant sound mode access',
        onPressed: onOpenSettings,
        radius: 28,
      );
    }

    if (active) {
      return Row(
        children: [
          Expanded(
            child: stopButtonBuilder('Stop & Restore Sound', expand: true),
          ),
          const SizedBox(width: 10),
          extendPillBuilder(5),
        ],
      );
    }

    if (isMutedActive) {
      return stopButtonBuilder('Stop & Restore Sound', expand: true);
    }

    final presets = <int>[
      ...defaultDurations,
      if (extraPresetMinutes > 0) extraPresetMinutes,
    ];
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
                        onSelectTab(0);
                      },
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 13,
                      ),
                      label: const Text(
                        'Quick presets',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: palette.blue,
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
                  customTab,
                ],
              )
            : Column(
                key: const ValueKey('min-quick'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (nextAlarmChip != null) ...[
                    Center(child: nextAlarmChip!),
                    const SizedBox(height: 12),
                  ],
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...presets.map(
                        (minutes) => choiceChipBuilder(
                          label: shortDurationLabel(minutes),
                          selected: effectiveMinutes == minutes,
                          isExtra: minutes == extraPresetMinutes,
                          onTap: busy
                              ? null
                              : () {
                                  HapticFeedback.selectionClick();
                                  onSelectMinimalMinutes(minutes);
                                },
                        ),
                      ),
                      choiceChipBuilder(
                        label: 'Custom',
                        selected: false,
                        onTap: busy
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                onSelectTab(1);
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  primaryButtonBuilder(
                    label: 'Start ${formatDurationLabel(effectiveMinutes)}',
                    onPressed:
                        busy ? null : () => onStartTimer(effectiveMinutes),
                    radius: 28,
                  ),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: _buildHero(context),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildControls(context),
            const SizedBox(height: 22),
            footer,
          ],
        ),
      ],
    );
  }
}
