import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'liquid_glass.dart';
import 'timer_bridge.dart';

class HomeCupertinoLayout extends StatelessWidget {
  const HomeCupertinoLayout({
    super.key,
    required this.header,
    required this.footer,
    required this.backgroundHelpers,
    required this.nextAlarmChip,
    required this.automationReasonPill,
    required this.customTab,
    required this.stopButtonBuilder,
    required this.extendPillBuilder,
    required this.primaryButtonBuilder,
    required this.countdownListenable,
    required this.hasActiveTimer,
    required this.isMutedActive,
    required this.activeLabel,
    required this.hasPermission,
    required this.busy,
    required this.selectedTab,
    required this.extraPresetMinutes,
    required this.onSelectTab,
    required this.onStartTimer,
    required this.onOpenSettings,
  });

  final Widget header;
  final Widget footer;
  final Widget backgroundHelpers;
  final Widget? nextAlarmChip;
  final Widget? automationReasonPill;
  final Widget customTab;
  final Widget Function(String label) stopButtonBuilder;
  final Widget Function(int minutes) extendPillBuilder;
  final Widget Function({
    required String label,
    required VoidCallback? onPressed,
  }) primaryButtonBuilder;

  final ValueListenable<CountdownSnapshot> countdownListenable;
  final bool hasActiveTimer;
  final bool isMutedActive;
  final String activeLabel;
  final bool hasPermission;
  final bool busy;
  final int selectedTab;
  final int extraPresetMinutes;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<int> onStartTimer;
  final VoidCallback onOpenSettings;

  Widget _buildTimerDial(BuildContext context) {
    final palette = LiquidPalette.of(context);
    final isDark = palette.isDark;

    return Column(
      children: [
        RepaintBoundary(
          child: SizedBox(
            width: 224,
            height: 224,
            child: ValueListenableBuilder<CountdownSnapshot>(
              valueListenable: countdownListenable,
              builder: (context, snap, _) {
                final active = snap.remainingSeconds > 0;
                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.0, end: snap.ringProgress),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedProgress, child) {
                    return RepaintBoundary(
                      child: CustomPaint(
                        painter: CupertinoRingPainter(
                          progress: animatedProgress,
                          isDark: isDark,
                          trackColor: palette.trackBg,
                          rimColor: palette.rimHighlight,
                          startColor: const Color(0xFF0A84FF),
                          endColor: const Color(0xFF38BDF8),
                        ),
                        child: child,
                      ),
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
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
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
                                  : (isMutedActive ? 'Quiet' : 'Ready'),
                              key: ValueKey(
                                active
                                    ? 'time'
                                    : (isMutedActive ? 'quiet' : 'ready'),
                              ),
                              style: TextStyle(
                                fontSize: active
                                    ? (snap.remainingSeconds >= 3600 ? 38 : 48)
                                    : 40,
                                fontWeight: FontWeight.w300,
                                letterSpacing: -1.0,
                                height: 1.05,
                                color: palette.textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            snap.status,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: palette.textSecondary,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (hasActiveTimer) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: stopButtonBuilder('Stop Timer')),
              const SizedBox(width: 10),
              extendPillBuilder(5),
            ],
          ),
        ] else if (isMutedActive) ...[
          const SizedBox(height: 16),
          Text(
            activeLabel.isNotEmpty
                ? 'Active: $activeLabel'
                : 'Quiet rule active',
            style: TextStyle(fontSize: 13, color: palette.blue),
          ),
          const SizedBox(height: 12),
          stopButtonBuilder('Stop & Restore Sound'),
        ],
        if (automationReasonPill != null) ...[
          const SizedBox(height: 12),
          automationReasonPill!,
        ],
        if (!hasPermission) ...[
          const SizedBox(height: 20),
          primaryButtonBuilder(
            label: 'Grant sound mode access',
            onPressed: onOpenSettings,
          ),
        ] else
          backgroundHelpers,
      ],
    );
  }

  Widget _buildQuickGridButton(
    BuildContext context, {
    required String label,
    required VoidCallback? onTap,
    required bool disabled,
    bool isCustomPreset = false,
  }) {
    final palette = LiquidPalette.of(context);
    final isDark = palette.isDark;
    return LiquidPressScale(
      enabled: !disabled && onTap != null,
      child: LiquidGlassSurface(
        borderRadius: 16,
        blurSigma: 14,
        elevated: true,
        tintColor: isCustomPreset ? palette.blue : null,
        borderColor: isCustomPreset
            ? palette.blue.withValues(alpha: isDark ? 0.58 : 0.45)
            : palette.rimHighlight.withValues(alpha: isDark ? 0.16 : 0.72),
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
                            color: isCustomPreset
                                ? palette.blue
                                : palette.textPrimary,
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
                        color: palette.blue.withValues(
                          alpha: disabled ? 0.42 : 0.9,
                        ),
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

  Widget _buildQuickTab(BuildContext context) {
    final palette = LiquidPalette.of(context);
    final isDark = palette.isDark;
    final disabled = busy || !hasPermission;
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.9,
      children: [
        ...defaultDurations.map(
          (minutes) => _buildQuickGridButton(
            context,
            label: formatDurationLabel(minutes),
            onTap: disabled ? null : () => onStartTimer(minutes),
            disabled: disabled,
          ),
        ),
        if (extraPresetMinutes > 0)
          _buildQuickGridButton(
            context,
            label: formatDurationLabel(extraPresetMinutes),
            isCustomPreset: true,
            onTap: disabled ? null : () => onStartTimer(extraPresetMinutes),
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
                borderColor: palette.rimHighlight.withValues(
                  alpha: isDark ? 0.16 : 0.72,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelectTab(1);
                    },
                    child: Center(
                      child: Icon(
                        Icons.more_horiz_rounded,
                        size: 22,
                        color: palette.textSecondary,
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

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: _buildTimerDial(context),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (nextAlarmChip != null) ...[
              Center(child: nextAlarmChip!),
              const SizedBox(height: 12),
            ],
            LiquidSegmentedControl<int>(
              options: const {0: 'Quick', 1: 'Custom'},
              selected: selectedTab,
              onSelect: onSelectTab,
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
                  child: selectedTab == 0 ? _buildQuickTab(context) : customTab,
                ),
              ),
            ),
            const SizedBox(height: 22),
            footer,
          ],
        ),
      ],
    );
  }
}

class CupertinoRingPainter extends CustomPainter {
  const CupertinoRingPainter({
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

    // Recessed frosted track groove (lightweight concentric stroke, zero blur).
    final grooveShadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.28 : 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 2.0;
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

      // Soft concentric translucent glow behind the active arc (zero blur).
      final outerHaloPaint = Paint()
        ..color = endColor.withValues(alpha: isDark ? 0.11 : 0.09)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 9.0
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(ringRect, startAngle, sweep, false, outerHaloPaint);

      final innerHaloPaint = Paint()
        ..color = endColor.withValues(alpha: isDark ? 0.22 : 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 4.0
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(ringRect, startAngle, sweep, false, innerHaloPaint);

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
        10.5,
        Paint()..color = endColor.withValues(alpha: isDark ? 0.16 : 0.12),
      );
      canvas.drawCircle(
        tipCenter,
        7.5,
        Paint()..color = endColor.withValues(alpha: isDark ? 0.30 : 0.22),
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
  bool shouldRepaint(CupertinoRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isDark != isDark ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.rimColor != rimColor ||
        oldDelegate.startColor != startColor ||
        oldDelegate.endColor != endColor;
  }
}
