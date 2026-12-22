import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:helloworld/services/user_storage_service.dart';
import 'package:helloworld/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Shows OnboardingScreen when user name is not set',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await UserStorageService.getInstance();

    await tester.pumpWidget(MyApp(storageService: storage));
    await tester.pumpAndSettle();

    expect(find.text('Welcome!'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets(
      'Submitting name on OnboardingScreen saves name and shows HomeScreen',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await UserStorageService.getInstance();

    await tester.pumpWidget(MyApp(storageService: storage));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'Jordan');
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Jordan'), findsWidgets);
    expect(storage.getUserName(), equals('Jordan'));
  });

  testWidgets('Shows HomeScreen directly when user name is already set',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'user_name': 'Taylor'});
    final storage = await UserStorageService.getInstance();

    await tester.pumpWidget(MyApp(storageService: storage));
    await tester.pumpAndSettle();

    expect(find.text('Welcome!'), findsNothing);
    expect(find.textContaining('Taylor'), findsWidgets);
  });

  testWidgets('Allows editing user name from profile action icon',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'user_name': 'Morgan'});
    final storage = await UserStorageService.getInstance();

    await tester.pumpWidget(MyApp(storageService: storage));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit).first);
    await tester.pumpAndSettle();

    expect(find.text('Edit Profile Name'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Your Name'),
      'Casey',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(storage.getUserName(), equals('Casey'));
    expect(find.textContaining('Casey'), findsWidgets);
  });

  testWidgets('Displays preset durations and supports custom Other minutes',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'user_name': 'Mahesh'});
    final storage = await UserStorageService.getInstance();

    await tester.pumpWidget(MyApp(storageService: storage));
    await tester.pumpAndSettle();

    expect(find.text('15 min'), findsOneWidget);
    expect(find.text('30 min'), findsOneWidget);
    expect(find.text('45 min'), findsOneWidget);
    expect(find.text('1 hour'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);

    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();

    final customField = find.widgetWithText(TextField, 'Custom Minutes');
    expect(customField, findsOneWidget);

    await tester.enterText(customField, '12');
    await tester.pumpAndSettle();

    expect(find.text('Start Alarm (12 min)'), findsOneWidget);

    await tester.ensureVisible(find.text('Start Alarm (12 min)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Alarm (12 min)'));
    await tester.pumpAndSettle();

    expect(find.text('ALARM SET'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);

    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Quick Alarm'), findsOneWidget);
  });

  testWidgets('Allows opening Alarm Tone sheet and adding a custom tone',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'user_name': 'Mahesh'});
    final storage = await UserStorageService.getInstance();

    await tester.pumpWidget(MyApp(storageService: storage));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Tone'));
    await tester.tap(find.text('Tone'));
    await tester.pumpAndSettle();

    expect(find.text('Alarm Tones'), findsOneWidget);
    expect(find.text('Calm Chime'), findsWidgets);
    expect(find.text('Glacier Bell'), findsOneWidget);

    await tester.tap(find.text('Add Alarm Tone'));
    await tester.pumpAndSettle();

    expect(find.text('Add Custom Alarm Tone'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tone Name'),
      'Frost Bell',
    );
    await tester.tap(find.text('Add Tone'));
    await tester.pumpAndSettle();

    expect(find.text('Frost Bell'), findsWidgets);
  });
}
