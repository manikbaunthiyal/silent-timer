import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:silent_timer/main.dart';

void main() {
  const channel = MethodChannel('com.manik.silenttimer/silent_timer');

  int remainingMs = 0;
  int? startedMinutes;
  bool stopCalled = false;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    remainingMs = 0;
    startedMinutes = null;
    stopCalled = false;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      switch (call.method) {
        case 'hasPermission':
        case 'canScheduleExactAlarms':
        case 'hasNotificationPermission':
        case 'isIgnoringBatteryOptimizations':
          return true;
        case 'getRemainingTime':
          return remainingMs;
        case 'getLaunchAction':
          return null;
        case 'startTimer':
          final args = call.arguments as Map<dynamic, dynamic>;
          startedMinutes = args['minutes'] as int;
          remainingMs = startedMinutes! * 60 * 1000;
          return true;
        case 'stopTimer':
          stopCalled = true;
          remainingMs = 0;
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

    await tester.tap(find.text('5 min'));
    await tester.pumpAndSettle();

    expect(startedMinutes, 5);
    expect(find.text('QUIET TIME IN PROGRESS'), findsOneWidget);
    expect(find.text('05:00'), findsOneWidget);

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
}
