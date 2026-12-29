import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:silent_timer/automation_sheets.dart';
import 'package:silent_timer/liquid_glass.dart';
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
  String savedTargetMode = 'vibrate';
  String savedRestoreMode = 'previous';
  String savedCompletionHaptic = 'double';
  List<int> recentDurations = <int>[];
  List<Map<String, dynamic>> schedules = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> geofences = <Map<String, dynamic>>[];
  Map<String, dynamic>? pendingSharedLocation;
  bool mapPickerOpened = false;
  String activeSource = '';
  String activeLabel = '';
  String? activeAutomationReason;
  Map<String, dynamic>? nextAlarmClock;
  Map<String, dynamic>? reliabilityHealth;
  String? openedReliabilityTarget;
  String? skippedScheduleId;
  bool? skippedScheduleValue;
  bool exportBackupCalled = false;
  bool importBackupCalled = false;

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
    savedTargetMode = 'vibrate';
    savedRestoreMode = 'previous';
    savedCompletionHaptic = 'double';
    recentDurations = <int>[];
    schedules = <Map<String, dynamic>>[];
    geofences = <Map<String, dynamic>>[];
    pendingSharedLocation = null;
    mapPickerOpened = false;
    activeSource = '';
    activeLabel = '';
    activeAutomationReason = null;
    nextAlarmClock = null;
    reliabilityHealth = {
      'ignoringBatteryOptimizations': true,
      'canScheduleExactAlarms': true,
      'dndAccessGranted': true,
      'backgroundLocationGranted': true,
      'promotedNotificationsAllowed': true,
      'allHealthy': true,
    };
    openedReliabilityTarget = null;
    skippedScheduleId = null;
    skippedScheduleValue = null;
    exportBackupCalled = false;
    importBackupCalled = false;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      switch (call.method) {
        case 'hasPermission':
          return hasPermission;
        case 'canScheduleExactAlarms':
        case 'hasNotificationPermission':
        case 'canPostPromotedNotifications':
        case 'isIgnoringBatteryOptimizations':
        case 'hasLocationPermission':
        case 'hasBackgroundLocationPermission':
        case 'requestLocationPermission':
        case 'requestBackgroundLocationPermission':
          return true;
        case 'openPermissionSettings':
          openSettingsCalled = true;
          return true;
        case 'getRemainingTime':
          return remainingMs;
        case 'getTotalDurationMs':
          return totalDurationMs;
        case 'getActiveState':
          return {
            'remainingMs': remainingMs,
            'totalDurationMs': totalDurationMs,
            'source': activeSource,
            'label': activeLabel,
            'activeAutomationReason': activeAutomationReason,
          };
        case 'getNextAlarmClock':
          return nextAlarmClock;
        case 'getReliabilityHealth':
          return reliabilityHealth;
        case 'openReliabilitySetting':
          final args = call.arguments as Map<dynamic, dynamic>;
          openedReliabilityTarget = args['target'] as String?;
          return true;
        case 'skipNextSchedule':
          final args = call.arguments as Map<dynamic, dynamic>;
          skippedScheduleId = args['id'] as String?;
          skippedScheduleValue = args['skip'] as bool?;
          for (int i = 0; i < schedules.length; i++) {
            if (schedules[i]['id'] == skippedScheduleId) {
              schedules[i] = {
                ...schedules[i],
                'skipNextOccurrence': skippedScheduleValue ?? false,
              };
              return schedules[i];
            }
          }
          return null;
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
        case 'getTargetMode':
          return savedTargetMode;
        case 'setTargetMode':
          final args = call.arguments as Map<dynamic, dynamic>;
          savedTargetMode = args['mode'] as String;
          return true;
        case 'getRestoreMode':
          return savedRestoreMode;
        case 'setRestoreMode':
          final args = call.arguments as Map<dynamic, dynamic>;
          savedRestoreMode = args['mode'] as String;
          return true;
        case 'getCompletionHaptic':
          return savedCompletionHaptic;
        case 'setCompletionHaptic':
          final args = call.arguments as Map<dynamic, dynamic>;
          savedCompletionHaptic = args['pattern'] as String;
          return true;
        case 'getRecentDurations':
          return recentDurations;
        case 'getSchedules':
          return schedules;
        case 'saveSchedules':
          final args = call.arguments as Map<dynamic, dynamic>;
          schedules = (args['schedules'] as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          return true;
        case 'getGeofences':
          return geofences;
        case 'saveGeofences':
          final args = call.arguments as Map<dynamic, dynamic>;
          geofences = (args['geofences'] as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          return true;
        case 'getCurrentLocation':
          return {'latitude': 12.9716, 'longitude': 77.5946, 'accuracy': 12};
        case 'searchLocation':
          return [
            {
              'name': 'Connaught Place',
              'address': 'Connaught Place, New Delhi',
              'latitude': 28.6315,
              'longitude': 77.2167,
            },
          ];
        case 'openMapPicker':
          mapPickerOpened = true;
          return true;
        case 'getPendingSharedLocation':
          return pendingSharedLocation;
        case 'clearPendingSharedLocation':
          pendingSharedLocation = null;
          return true;
        case 'getLaunchAction':
          return null;
        case 'exportBackupJson':
          exportBackupCalled = true;
          return {
            'status': 'saved',
            'schedulesCount': schedules.length,
            'geofencesCount': geofences.length,
          };
        case 'importBackupJson':
          importBackupCalled = true;
          return {
            'status': 'restored',
            'schedulesCount': 1,
            'geofencesCount': 1,
          };
        case 'startTimer':
          final args = call.arguments as Map<dynamic, dynamic>;
          startedMinutes = args['minutes'] as int;
          totalDurationMs = startedMinutes! * 60 * 1000;
          remainingMs = totalDurationMs;
          activeSource = 'manual';
          return true;
        case 'extendTimer':
          final args = call.arguments as Map<dynamic, dynamic>;
          final deltaMs = (args['minutes'] as int) * 60 * 1000;
          remainingMs += deltaMs;
          totalDurationMs += deltaMs;
          return true;
        case 'stopTimer':
          stopCalled = true;
          remainingMs = 0;
          totalDurationMs = 0;
          activeSource = '';
          activeLabel = '';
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

  testWidgets('Extends active timer by +5m and shows end-time preview',
      (WidgetTester tester) async {
    recentDurations = [35];
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(find.text('35 min'), findsOneWidget);
    expect(find.textContaining('Restores at '), findsOneWidget);

    await tester.tap(find.text('35 min'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start 35 min'));
    await tester.pumpAndSettle();
    expect(find.text('35:00'), findsOneWidget);

    await tester.tap(find.text('+5m'));
    await tester.pumpAndSettle();
    expect(find.text('40:00'), findsOneWidget);
  });

  testWidgets('Configures sound & haptics and saves schedule/place rules',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    final layoutLeft = tester.getTopLeft(find.text('LAYOUT')).dx;
    expect(tester.getTopLeft(find.text('APPEARANCE')).dx, layoutLeft);
    expect(tester.getTopLeft(find.text('EXTRA QUICK PRESET')).dx, layoutLeft);
    expect(tester.getTopLeft(find.text('SOUND & HAPTICS')).dx, layoutLeft);
    expect(tester.getTopLeft(find.text('AUTOMATION')).dx, layoutLeft);

    await tester.ensureVisible(find.text('Full Silent'));
    await tester.tap(find.text('Full Silent'));
    await tester.pumpAndSettle();
    expect(savedTargetMode, 'silent');

    await tester.ensureVisible(find.text('Always Ring'));
    await tester.tap(find.text('Always Ring'));
    await tester.pumpAndSettle();
    expect(savedRestoreMode, 'ring');

    await tester.ensureVisible(find.text('Off'));
    await tester.tap(find.text('Off'));
    await tester.pumpAndSettle();
    expect(savedCompletionHaptic, 'off');

    await tester.ensureVisible(find.text('Schedules'));
    await tester.tap(find.text('Schedules'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Schedule'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.startsWith('Label') ?? false),
      ),
      'Focus Block',
    );
    await tester.ensureVisible(find.text('Save Schedule'));
    await tester.tap(find.text('Save Schedule'));
    await tester.pumpAndSettle();
    expect(schedules.length, 1);
    expect(schedules.first['label'], 'Focus Block');

    await tester.tap(find.text('Done').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Location Places'));
    await tester.tap(find.text('Location Places'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.startsWith('Place name') ?? false),
      ),
      'Office',
    );
    await tester.tap(find.text('Current GPS'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Time Window'));
    await tester.tap(find.text('Time Window'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Place'));
    await tester.tap(find.text('Save Place'));
    await tester.pumpAndSettle();
    expect(geofences.length, 1);
    expect(geofences.first['name'], 'Office');
    expect(geofences.first['startMinutes'], 540);
    expect(geofences.first['endMinutes'], 1020);
  });

  test('Parses coordinates and labels from Google Maps and geo links', () {
    final gmapsPin = parseLocationInput(
      'https://www.google.com/maps/place/Test/@28.5000,77.1000,15z/data=!3d28.613939!4d77.209021',
    );
    expect(gmapsPin.latitude, closeTo(28.613939, 1e-6));
    expect(gmapsPin.longitude, closeTo(77.209021, 1e-6));

    final geo = parseLocationInput('geo:19.0760,72.8777?q=19.0760,72.8777(Mumbai+Central)');
    expect(geo.latitude, closeTo(19.0760, 1e-4));
    expect(geo.longitude, closeTo(72.8777, 1e-4));
    expect(geo.label, 'Mumbai Central');

    final bare = parseLocationInput('28.613900, 77.209000');
    expect(bare.hasCoordinates, isTrue);

    final shortShare = parseLocationInput('India Gate\nhttps://maps.app.goo.gl/xyz123');
    expect(shortShare.hasCoordinates, isFalse);
    expect(shortShare.isShortMapLink, isTrue);
    expect(shortShare.label, 'India Gate');
  });

  testWidgets('Supports Search, Maps picker, and shared Google Maps pin import',
      (WidgetTester tester) async {
    pendingSharedLocation = {
      'raw': 'geo:28.631500,77.216700?q=28.631500,77.216700(Connaught Place)',
      'title': '',
    };
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    expect(find.text('New Location Place'), findsOneWidget);
    expect(find.text('Connaught Place'), findsOneWidget);
    expect(find.text('28.631500'), findsOneWidget);
    expect(find.text('77.216700'), findsOneWidget);

    await tester.tap(find.text('Maps'));
    await tester.pumpAndSettle();
    expect(mapPickerOpened, isTrue);

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.text('Location found'), findsOneWidget);

    await tester.ensureVisible(find.text('Save Place'));
    await tester.tap(find.text('Save Place'));
    await tester.pumpAndSettle();
    expect(geofences.length, 1);
    expect(geofences.first['name'], 'Connaught Place');
  });

  testWidgets('Renders Liquid Glass surfaces cleanly in Light and OLED Dark',
      (WidgetTester tester) async {
    Future<void> verifyGlassForBrightness(Brightness brightness) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpWidget(const SilentTimerApp());
      await tester.pumpAndSettle();

      expect(find.byType(LiquidBackdrop), findsOneWidget);
      expect(find.byType(LiquidGlassSurface), findsWidgets);
      expect(find.byType(LiquidSegmentedControl<int>), findsOneWidget);

      await tester.tap(find.text('5 min'));
      await tester.pumpAndSettle();
      expect(find.text('05:00'), findsOneWidget);

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(LiquidSheetShell), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Stop Timer'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    }

    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await verifyGlassForBrightness(Brightness.dark);
    await verifyGlassForBrightness(Brightness.light);
  });

  testWidgets('Until Next Alarm chip renders and starts timer',
      (WidgetTester tester) async {
    final alarmTime = DateTime(2026, 12, 29, 6, 30);
    nextAlarmClock = {
      'triggerTimeMillis': alarmTime.millisecondsSinceEpoch,
      'remainingMinutes': 42,
    };

    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    expect(find.text('Until 6:30 AM'), findsOneWidget);
    await tester.tap(find.text('Until 6:30 AM'));
    await tester.pumpAndSettle();

    expect(startedMinutes, 42);
  });

  testWidgets('Reliability Health Check shows amber item and opens setting',
      (WidgetTester tester) async {
    reliabilityHealth = {
      'ignoringBatteryOptimizations': false,
      'canScheduleExactAlarms': true,
      'dndAccessGranted': true,
      'backgroundLocationGranted': true,
      'promotedNotificationsAllowed': true,
      'allHealthy': false,
    };

    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('RELIABILITY HEALTH'), findsOneWidget);
    await tester.ensureVisible(find.text('Battery Optimization'));
    await tester.tap(find.text('Battery Optimization'));
    await tester.pumpAndSettle();

    expect(openedReliabilityTarget, 'battery');
  });

  testWidgets('SchedulesSheet Skip next invokes skipNextSchedule',
      (WidgetTester tester) async {
    schedules = [
      {
        'id': 'sch_1',
        'label': 'Morning Standup',
        'daysMask': 31,
        'startMinutes': 540,
        'endMinutes': 600,
        'targetMode': 'vibrate',
        'restoreMode': 'previous',
        'enabled': true,
        'skipNextOccurrence': false,
      },
    ];

    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Schedules'));
    await tester.tap(find.text('Schedules'));
    await tester.pumpAndSettle();

    expect(find.text('Skip next'), findsOneWidget);
    await tester.tap(find.text('Skip next'));
    await tester.pumpAndSettle();

    expect(skippedScheduleId, 'sch_1');
    expect(skippedScheduleValue, isTrue);
    expect(find.text('Skipping next'), findsOneWidget);
  });

  testWidgets('SettingsSheet Export and Import Backup invoke SAF handlers',
      (WidgetTester tester) async {
    schedules = [
      {
        'id': 'sch_1',
        'label': 'Focus',
        'daysMask': 31,
        'startMinutes': 540,
        'endMinutes': 600,
        'targetMode': 'vibrate',
        'restoreMode': 'previous',
        'enabled': true,
      },
    ];
    await tester.pumpWidget(const SilentTimerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Export Backup'));
    await tester.tap(find.text('Export Backup'));
    await tester.pumpAndSettle();

    expect(exportBackupCalled, isTrue);
    expect(find.text('Saved 1 schedule(s), 0 place(s).'), findsOneWidget);

    await tester.ensureVisible(find.text('Import Backup'));
    await tester.tap(find.text('Import Backup'));
    await tester.pumpAndSettle();

    expect(importBackupCalled, isTrue);
    expect(find.text('Restored 1 schedule(s), 1 place(s).'), findsOneWidget);
  });
}
