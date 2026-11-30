import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:silent_timer/main.dart';

void main() {
  const channel = MethodChannel('com.manik.silenttimer/silent_timer');

  int remainingMs = 0;
  int totalDurationMs = 0;
  int? startedMinutes;
  bool stopCalled = false;
  bool hasPermission = true;
  bool openSettingsCalled = false;
  String savedThemeMode = 'system';
  String savedLayoutStyle = 'clock';
  int savedExtraPresetMinutes = 0;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    remainingMs = 0;
    totalDurationMs = 0;
    startedMinutes = null;
    stopCalled = false;
    hasPermission = true;
    openSettingsCalled = false;
    savedThemeMode = 'system';
    savedLayoutStyle = 'clock';
    savedExtraPresetMinutes = 0;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      switch (call.method) {
        case 'hasPermission':
          return hasPermission;
        case 'canScheduleExactAlarms':
        case 'hasNotificationPermission':
        case 'isIgnoringBatteryOptimizations':
          return true;
        case 'openPermissionSettings':
          openSettingsCalled = true;
          return true;
        case 'getRemainingTime':
          return remainingMs;
        case 'getTotalDurationMs':
          return totalDurationMs;
        case 'getThemeMode':
          return savedThemeMode;
        case 'setThemeMode':
          final args = call.arguments as Map<dynamic, dynamic>;
          savedThemeMode = args['mode'] as String;
          return true;
        case 'getLayoutStyle':
          return savedLayoutStyle;
        case 'setLayoutStyle':
          final args = call.arguments as Map<dynamic, dynamic>;
          savedLayoutStyle = args['style'] as String;
          return true;
        case 'getExtraPresetMinutes':
          return savedExtraPresetMinutes;
        case 'setExtraPresetMinutes':
          final args = call.arguments as Map<dynamic, dynamic>;
          savedExtraPresetMinutes = args['minutes'] as int;
          return true;
        case 'getLaunchAction':
          return null;
        case 'startTimer':
          final args = call.arguments as Map<dynamic, dynamic>;
          startedMinutes = args['minutes'] as int;
          totalDurationMs = startedMinutes! * 60 * 1000;
          remainingMs = totalDurationMs;
          return true;
        case 'stopTimer':
          stopCalled = true;
          remainingMs = 0;
          totalDurationMs = 0;
          return true;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('Starts and stops preset timer cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    expect(find.text('Silent Timer'), findsOneWidget);
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Vibration · DND Off'), findsOneWidget);

    await tester.tap(find.text('5 min'));
    await tester.pumpAndSettle();

    expect(startedMinutes, 5);
    expect(find.text('05:00'), findsOneWidget);
    expect(find.text('Stop Timer'), findsOneWidget);

    await tester.tap(find.text('Stop Timer'));
    await tester.pumpAndSettle();

    expect(stopCalled, isTrue);
    expect(find.text('Ready'), findsOneWidget);
  });

  testWidgets('Custom duration tab validates bounds', (WidgetTester tester) async {
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();

    expect(find.text('Start 10 min'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '2000');
    await tester.pump();

    expect(find.text('Enter a whole number between 1 and 1440.'), findsOneWidget);
    expect(find.text('Enter valid time'), findsOneWidget);
  });

  testWidgets('Permission missing prompts settings access', (WidgetTester tester) async {
    hasPermission = false;
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    expect(find.text('Sound access required'), findsOneWidget);
    expect(find.text('Grant sound mode access'), findsOneWidget);

    await tester.tap(find.text('Grant sound mode access'));
    await tester.pumpAndSettle();

    expect(openSettingsCalled, isTrue);
  });

  testWidgets('Light theme persists even when system theme is dark',
      (WidgetTester tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Light'));
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(savedThemeMode, 'light');
    expect(
      Theme.of(tester.element(find.text('Silent Timer'))).brightness,
      Brightness.light,
    );

    // Simulate a cold app restart while phone system theme remains dark.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.text('Silent Timer'))).brightness,
      Brightness.light,
    );
  });

  testWidgets(
      'Switches between Cupertino Clock and Minimalist Control in Settings and persists',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Minimalist Control'));
    await tester.tap(find.text('Minimalist Control'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(savedLayoutStyle, 'minimal');
    expect(find.text('VIBRATION ONLY'), findsOneWidget);
    expect(find.text('15m'), findsOneWidget);
    expect(find.text('Start 15 min'), findsOneWidget);

    // Simulate cold restart and verify Option C stays active.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    expect(find.text('VIBRATION ONLY'), findsOneWidget);
    expect(find.text('Start 15 min'), findsOneWidget);

    // Select 30m pill, start, and stop timer in Minimalist Control.
    await tester.tap(find.text('30m'));
    await tester.pumpAndSettle();
    expect(find.text('Start 30 min'), findsOneWidget);

    await tester.tap(find.text('Start 30 min'));
    await tester.pumpAndSettle();

    expect(startedMinutes, 30);
    expect(find.text('QUIET TIME ACTIVE'), findsOneWidget);
    expect(find.text('30:00'), findsOneWidget);
    expect(find.text('Stop & Restore Sound'), findsOneWidget);

    await tester.tap(find.text('Stop & Restore Sound'));
    await tester.pumpAndSettle();

    expect(stopCalled, isTrue);
    expect(find.text('Ready'), findsOneWidget);

    // Switch back to Option A — Cupertino Clock.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Cupertino Clock'));
    await tester.tap(find.text('Cupertino Clock'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(savedLayoutStyle, 'clock');
    expect(find.text('5 min'), findsOneWidget);
  });

  testWidgets('Adds, validates, uses, and clears 1 extra preset in Settings',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    final presetField = find.byKey(const ValueKey('extra_preset_input'));
    await tester.ensureVisible(presetField);

    // Reject duplicate of a default preset.
    await tester.enterText(presetField, '5');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('5 min is already a default preset.'), findsOneWidget);
    expect(savedExtraPresetMinutes, 0);

    // Reject out-of-range value.
    await tester.enterText(presetField, '2000');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a whole number between 1 and 1440.'),
      findsOneWidget,
    );

    // Save valid extra preset (25 min).
    await tester.enterText(presetField, '25');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(savedExtraPresetMinutes, 25);
    expect(find.text('Saved 25 min as your extra preset.'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Option A shows 25 min in the quick preset grid and starts timer.
    expect(find.text('25 min'), findsOneWidget);
    await tester.ensureVisible(find.text('25 min'));
    await tester.tap(find.text('25 min'));
    await tester.pumpAndSettle();
    expect(startedMinutes, 25);
    expect(find.text('25:00'), findsOneWidget);

    await tester.ensureVisible(find.text('Stop Timer'));
    await tester.tap(find.text('Stop Timer'));
    await tester.pumpAndSettle();

    // Option C shows 25m chip and selects it for Start CTA.
    await tester.ensureVisible(find.byTooltip('Settings'));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Minimalist Control'));
    await tester.tap(find.text('Minimalist Control'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Start 25 min'));
    expect(find.text('25m'), findsOneWidget);
    expect(find.text('Start 25 min'), findsOneWidget);

    // Clear extra preset in Settings.
    await tester.ensureVisible(find.byTooltip('Settings'));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Clear'));
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(savedExtraPresetMinutes, 0);

    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('25m'), findsNothing);
    expect(find.text('Start 15 min'), findsOneWidget);
  });

  testWidgets('Triggers haptic feedback on interactions, not on startup',
      (WidgetTester tester) async {
    final haptics = <String?>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform,
            (MethodCall call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments as String?);
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();
    expect(haptics, isEmpty);

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(haptics.last, 'HapticFeedbackType.selectionClick');

    await tester.tap(find.text('Start 10 min'));
    await tester.pumpAndSettle();
    expect(haptics.last, 'HapticFeedbackType.mediumImpact');

    await tester.tap(find.text('Stop Timer'));
    await tester.pumpAndSettle();
    expect(haptics.last, 'HapticFeedbackType.mediumImpact');

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(haptics.last, 'HapticFeedbackType.lightImpact');
  });
}
