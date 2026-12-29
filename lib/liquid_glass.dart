import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared visual tokens for iOS Liquid Glass surfaces in Light and OLED Dark.
class LiquidPalette {
  const LiquidPalette({
    required this.isDark,
    required this.canvasBg,
    required this.glassFill,
    required this.glassElevated,
    required this.glassStrong,
    required this.sheetFill,
    required this.rimHighlight,
    required this.rimSubtle,
    required this.blue,
    required this.cyan,
    required this.indigo,
    required this.red,
    required this.green,
    required this.orange,
    required this.textPrimary,
    required this.textSecondary,
    required this.trackBg,
    required this.thumbBg,
  });

  factory LiquidPalette.of(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return LiquidPalette(
      isDark: dark,
      canvasBg: dark ? Colors.black : const Color(0xFFF2F5FA),
      glassFill: dark
          ? const Color(0xFF161B26).withValues(alpha: 0.64)
          : Colors.white.withValues(alpha: 0.72),
      glassElevated: dark
          ? const Color(0xFF1E2534).withValues(alpha: 0.72)
          : Colors.white.withValues(alpha: 0.84),
      glassStrong: dark
          ? const Color(0xFF262E40).withValues(alpha: 0.82)
          : Colors.white.withValues(alpha: 0.92),
      sheetFill: dark
          ? const Color(0xFF141822).withValues(alpha: 0.86)
          : const Color(0xFFF6F8FC).withValues(alpha: 0.88),
      rimHighlight: dark
          ? Colors.white.withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.92),
      rimSubtle: dark
          ? Colors.white.withValues(alpha: 0.11)
          : const Color(0xFF9EB0CC).withValues(alpha: 0.34),
      blue: colors.primary,
      cyan: dark ? const Color(0xFF38BDF8) : const Color(0xFF1AA7FF),
      indigo: dark ? const Color(0xFF6E6BF2) : const Color(0xFF5856D6),
      red: colors.error,
      green: const Color(0xFF30D158),
      orange: dark ? const Color(0xFFFF9F0A) : const Color(0xFFFF9500),
      textPrimary: colors.onSurface,
      textSecondary:
          dark ? const Color(0xFF98A1B3) : const Color(0xFF6B7384),
      trackBg: dark
          ? const Color(0xFF1B2130).withValues(alpha: 0.72)
          : const Color(0xFFDCE4F2).withValues(alpha: 0.65),
      thumbBg: dark
          ? const Color(0xFF2B3448).withValues(alpha: 0.88)
          : Colors.white.withValues(alpha: 0.94),
    );
  }

  final bool isDark;
  final Color canvasBg;
  final Color glassFill;
  final Color glassElevated;
  final Color glassStrong;
  final Color sheetFill;
  final Color rimHighlight;
  final Color rimSubtle;
  final Color blue;
  final Color cyan;
  final Color indigo;
  final Color red;
  final Color green;
  final Color orange;
  final Color textPrimary;
  final Color textSecondary;
  final Color trackBg;
  final Color thumbBg;
}

/// Shows a translucent iOS-style modal bottom sheet with uniform spring timing.
Future<T?> showLiquidModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.56 : 0.24),
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 360),
      reverseDuration: Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ),
    builder: builder,
  );
}

/// Ambient canvas with true OLED blacks (or porcelain light) and shifting radial
/// color blooms behind frosted glass controls.
class LiquidBackdrop extends StatelessWidget {
  const LiquidBackdrop({
    super.key,
    required this.active,
    required this.silentMode,
    required this.automationActive,
    required this.permissionMissing,
    required this.child,
  });

  final bool active;
  final bool silentMode;
  final bool automationActive;
  final bool permissionMissing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = LiquidPalette.of(context);
    final topColor = permissionMissing
        ? p.orange
        : (silentMode ? p.indigo : (active ? p.cyan : p.blue));
    final bottomColor = permissionMissing
        ? p.red
        : (automationActive ? p.cyan : (silentMode ? p.blue : p.cyan));

    final topAlpha = p.isDark
        ? (active ? 0.22 : 0.13)
        : (active ? 0.20 : 0.12);
    final bottomAlpha = p.isDark
        ? (active ? 0.16 : 0.10)
        : (active ? 0.16 : 0.10);

    return DecoratedBox(
      decoration: BoxDecoration(color: p.canvasBg),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: IgnorePointer(
              child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeInOutCubic,
                      top: active ? h * 0.06 : h * 0.10,
                      left: active ? w * 0.05 : -w * 0.04,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeInOutCubic,
                        width: w * 0.88,
                        height: w * 0.88,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              topColor.withValues(alpha: topAlpha),
                              topColor.withValues(alpha: topAlpha * 0.35),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.48, 1.0],
                          ),
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeInOutCubic,
                      bottom: active ? h * 0.02 : -h * 0.04,
                      right: active ? -w * 0.06 : -w * 0.12,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeInOutCubic,
                        width: w * 0.92,
                        height: w * 0.92,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              bottomColor.withValues(alpha: bottomAlpha),
                              bottomColor.withValues(alpha: bottomAlpha * 0.28),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.50, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Frosted Liquid Glass surface with translucent sheen gradient and specular rim.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 18,
    this.padding,
    this.fillColor,
    this.tintColor,
    this.borderColor,
    this.borderWidth = 0.9,
    this.blurSigma = 12,
    this.enableBlur = false,
    this.elevated = false,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? fillColor;
  final Color? tintColor;
  final Color? borderColor;
  final double borderWidth;
  final double blurSigma;
  final bool enableBlur;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final p = LiquidPalette.of(context);
    final radius = BorderRadius.circular(borderRadius);
    final baseFill = fillColor ?? (elevated ? p.glassElevated : p.glassFill);
    final topFill = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: p.isDark ? 0.20 : 0.14),
            baseFill,
          )
        : Color.alphaBlend(
            Colors.white.withValues(alpha: p.isDark ? 0.07 : 0.28),
            baseFill,
          );
    final bottomFill = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: p.isDark ? 0.09 : 0.07),
            baseFill,
          )
        : baseFill;

    final rimColor = borderColor ??
        (tintColor != null
            ? tintColor!.withValues(alpha: p.isDark ? 0.45 : 0.36)
            : p.rimSubtle);

    final body = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topFill, bottomFill],
        ),
        border: Border.all(color: rimColor, width: borderWidth),
        boxShadow: p.isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : [
                BoxShadow(
                  color: const Color(0xFF5A7199).withValues(alpha: 0.09),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: child,
    );

    final effectiveSigma = (!enableBlur ||
            (MediaQuery.maybeDisableAnimationsOf(context) ?? false))
        ? 0.0
        : blurSigma.clamp(0.0, 12.0);
    if (effectiveSigma <= 0) {
      return ClipRRect(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: body,
      );
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: effectiveSigma,
            sigmaY: effectiveSigma,
            tileMode: TileMode.clamp,
          ),
          child: body,
        ),
      ),
    );
  }
}

/// Spring press scale wrapper that tracks raw pointers without stealing taps.
class LiquidPressScale extends StatefulWidget {
  const LiquidPressScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.scaleDown = 0.965,
  });

  final Widget child;
  final bool enabled;
  final double scaleDown;

  @override
  State<LiquidPressScale> createState() => _LiquidPressScaleState();
}

class _LiquidPressScaleState extends State<LiquidPressScale> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (!widget.enabled && next) return;
    if (_pressed == next) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: (_pressed && widget.enabled) ? widget.scaleDown : 1.0,
        duration: Duration(milliseconds: _pressed ? 85 : 220),
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

/// Sliding pill segmented control inspired by iOS 26 Liquid Glass capsules.
class LiquidSegmentedControl<T> extends StatelessWidget {
  const LiquidSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
    this.accentColor,
    this.useBlur = false,
    this.compact = false,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelect;
  final Color? accentColor;
  final bool useBlur;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = LiquidPalette.of(context);
    final accent = accentColor ?? p.blue;
    final entries = options.entries.toList(growable: false);
    final selectedIndex = entries.indexWhere((e) => e.key == selected);
    final count = entries.length;
    final alignX = count <= 1 || selectedIndex < 0
        ? 0.0
        : -1.0 + (2.0 * selectedIndex / (count - 1));

    return LiquidGlassSurface(
      borderRadius: compact ? 13 : 16,
      blurSigma: useBlur ? 12 : 0,
      enableBlur: useBlur,
      fillColor: p.trackBg,
      borderColor: p.rimSubtle,
      borderWidth: 0.7,
      padding: const EdgeInsets.all(3),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (selectedIndex >= 0)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(alignX, 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / count,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(compact ? 10 : 12.5),
                        color: p.thumbBg,
                        border: Border.all(
                          color: accent.withValues(alpha: p.isDark ? 0.42 : 0.28),
                          width: 0.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: p.isDark ? 0.28 : 0.08,
                            ),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Row(
            children: entries.map((entry) {
              final active = entry.key == selected;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (active) return;
                    HapticFeedback.selectionClick();
                    onSelect(entry.key);
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: compact ? 8 : 9,
                      horizontal: 4,
                    ),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 180),
                        style: TextStyle(
                          fontSize: compact ? 13 : 13.5,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: active
                              ? (accentColor ?? p.textPrimary)
                              : p.textSecondary,
                        ),
                        child: Text(
                          entry.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(growable: false),
          ),
        ],
      ),
    );
  }
}

/// Frosted modal bottom sheet frame shared across Settings and Automation sheets.
class LiquidSheetShell extends StatelessWidget {
  const LiquidSheetShell({
    super.key,
    required this.child,
    this.includeKeyboardInset = false,
  });

  final Widget child;
  final bool includeKeyboardInset;

  @override
  Widget build(BuildContext context) {
    final p = LiquidPalette.of(context);
    const radius = BorderRadius.vertical(top: Radius.circular(28));
    final sigma =
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? 0.0 : 12.0;

    final surface = Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(
              Colors.white.withValues(alpha: p.isDark ? 0.06 : 0.35),
              p.sheetFill,
            ),
            p.sheetFill,
          ],
        ),
        border: Border(
          top: BorderSide(color: p.rimHighlight, width: 1.0),
        ),
      ),
      child: SafeArea(top: false, child: child),
    );

    final clipped = ClipRRect(
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: sigma > 0
          ? RepaintBoundary(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: sigma,
                  sigmaY: sigma,
                  tileMode: TileMode.clamp,
                ),
                child: surface,
              ),
            )
          : surface,
    );

    if (!includeKeyboardInset) return clipped;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: clipped,
    );
  }
}

/// Standard frosted sheet drag handle and title header.
Widget liquidSheetHeader({
  required BuildContext context,
  required String title,
  String? actionLabel,
  VoidCallback? onAction,
  double titleSize = 20,
}) {
  final p = LiquidPalette.of(context);
  return Padding(
    padding: const EdgeInsets.fromLTRB(22, 10, 14, 6),
    child: Column(
      mainAxisSize: MainAxisSize.min,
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
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: titleSize,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.35,
                color: p.textPrimary,
              ),
            ),
            const Spacer(),
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: p.blue),
                child: Text(
                  actionLabel,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            TextButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.pop(context);
              },
              style: TextButton.styleFrom(
                foregroundColor: p.blue,
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Done',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
