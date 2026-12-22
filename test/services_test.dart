import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:helloworld/models/alarm_models.dart';
import 'package:helloworld/services/alarm_service.dart';
import 'package:helloworld/services/user_storage_service.dart';
import 'package:helloworld/utils/greeting_utils.dart';

class FakeAlarmPlatformBridge implements AlarmPlatformBridge {
  int scheduledCount = 0;
  int cancelledCount = 0;
  int? lastScheduledId;
  int? lastTriggerAtMillis;
  String? lastToneSource;
  String? lastPreviewedSource;
  String? lastPlayedAlarmSource;
  bool stoppedTone = false;
  TonePickResult nextAudioPickResult = const TonePickResult(supported: false);
  TonePickResult nextRingtonePickResult = const TonePickResult(supported: false);

  @override
  Future<void> requestNotificationPermission() async {}

  @override
  Future<void> scheduleAlarm({
    required int id,
    required int triggerAtMillis,
    required String label,
    required String toneSource,
  }) async {
    scheduledCount++;
    lastScheduledId = id;
    lastTriggerAtMillis = triggerAtMillis;
    lastToneSource = toneSource;
  }

  @override
  Future<void> cancelAlarm(int id) async {
    cancelledCount++;
  }

  @override
  Future<void> previewTone(String toneSource) async {
    lastPreviewedSource = toneSource;
  }

  @override
  Future<void> playAlarmTone(String toneSource) async {
    lastPlayedAlarmSource = toneSource;
  }

  @override
  Future<void> stopTone(int id) async {
    stoppedTone = true;
  }

  @override
  Future<TonePickResult> pickAudioFile() async => nextAudioPickResult;

  @override
  Future<TonePickResult> pickSystemRingtone() async => nextRingtonePickResult;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UserStorageService Tests', () {
    test('getUserName returns null when empty', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await UserStorageService.getInstance();
      expect(storage.getUserName(), isNull);
      expect(storage.hasUserName, isFalse);
    });

    test('saveUserName stores username and updates hasUserName', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await UserStorageService.getInstance();

      final success = await storage.saveUserName('Alex');
      expect(success, isTrue);
      expect(storage.getUserName(), equals('Alex'));
      expect(storage.hasUserName, isTrue);
    });

    test('saveUserName ignores empty or whitespace names', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await UserStorageService.getInstance();

      final success = await storage.saveUserName('   ');
      expect(success, isFalse);
      expect(storage.getUserName(), isNull);
    });
  });

  group('GreetingUtils Tests', () {
    test('Morning greeting between 5am and 11:59am', () {
      final morningTime = DateTime(2025, 1, 1, 8, 30);
      final info = GreetingUtils.getGreetingInfo(morningTime, 'Sam');
      expect(info.title, contains('Good Morning, Sam!'));
      expect(info.category, equals(TimeOfDayCategory.morning));
    });

    test('Afternoon greeting between 12pm and 4:59pm', () {
      final afternoonTime = DateTime(2025, 1, 1, 14, 0);
      final info = GreetingUtils.getGreetingInfo(afternoonTime, 'Sam');
      expect(info.title, contains('Good Afternoon, Sam!'));
      expect(info.category, equals(TimeOfDayCategory.afternoon));
    });

    test('Evening greeting between 5pm and 9:59pm', () {
      final eveningTime = DateTime(2025, 1, 1, 19, 15);
      final info = GreetingUtils.getGreetingInfo(eveningTime, 'Sam');
      expect(info.title, contains('Good Evening, Sam!'));
      expect(info.category, equals(TimeOfDayCategory.evening));
    });

    test('Night greeting between 10pm and 4:59am', () {
      final nightTime = DateTime(2025, 1, 1, 23, 0);
      final info = GreetingUtils.getGreetingInfo(nightTime, 'Sam');
      expect(info.title, contains('Good Night, Sam!'));
      expect(info.category, equals(TimeOfDayCategory.night));
    });
  });

  group('AlarmService Tests', () {
    test('Starts preset and custom alarms and formats countdown', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await UserStorageService.getInstance();
      final bridge = FakeAlarmPlatformBridge();
      var now = DateTime(2026, 12, 18, 16, 0, 0);

      final alarmService = AlarmService(
        prefs: storage.prefs,
        bridge: bridge,
        nowProvider: () => now,
      );

      await alarmService.startAlarm(15);
      expect(alarmService.hasActiveAlarm, isTrue);
      expect(alarmService.remainingSeconds, equals(900));
      expect(bridge.scheduledCount, equals(1));
      expect(AlarmService.formatCountdown(900), equals('15:00'));

      // Advance 5 minutes
      now = now.add(const Duration(minutes: 5));
      expect(alarmService.remainingSeconds, equals(600));

      // Pause and resume after 2 minutes
      await alarmService.pauseAlarm();
      expect(alarmService.activeAlarm?.isPaused, isTrue);
      expect(bridge.cancelledCount, equals(1));

      now = now.add(const Duration(minutes: 2));
      expect(alarmService.remainingSeconds, equals(600));

      await alarmService.resumeAlarm();
      expect(alarmService.activeAlarm?.isPaused, isFalse);
      expect(bridge.scheduledCount, equals(2));

      await alarmService.cancelAlarm();
      expect(alarmService.hasActiveAlarm, isFalse);
      expect(bridge.cancelledCount, equals(2));

      alarmService.dispose();
    });

    test('Triggers alarm on expiration, supports snooze and dismiss', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await UserStorageService.getInstance();
      final bridge = FakeAlarmPlatformBridge();
      var now = DateTime(2026, 12, 18, 16, 0, 0);

      final alarmService = AlarmService(
        prefs: storage.prefs,
        bridge: bridge,
        nowProvider: () => now,
      );

      ActiveAlarm? triggered;
      final sub = alarmService.onAlarmTriggered.listen((a) => triggered = a);

      await alarmService.startAlarm(11);
      expect(alarmService.remainingSeconds, equals(660));

      now = now.add(const Duration(minutes: 11));
      await alarmService.checkExpiration();
      await Future<void>.delayed(Duration.zero);

      expect(triggered, isNotNull);
      expect(alarmService.isRinging, isTrue);
      expect(bridge.lastPlayedAlarmSource, equals('builtin:calm_chime'));

      await alarmService.snoozeAlarm(minutes: 5);
      expect(alarmService.isRinging, isFalse);
      expect(alarmService.activeAlarm?.durationMinutes, equals(5));
      expect(alarmService.remainingSeconds, equals(300));

      await alarmService.dismissRinging();
      expect(alarmService.hasActiveAlarm, isFalse);
      expect(bridge.stoppedTone, isTrue);

      await sub.cancel();
      alarmService.dispose();
    });

    test('Adds, selects, persists, and removes custom alarm tones', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await UserStorageService.getInstance();
      final bridge = FakeAlarmPlatformBridge();

      final service1 = AlarmService(
        prefs: storage.prefs,
        bridge: bridge,
      );

      final added = await service1.addCustomTone(
        name: 'Arctic Wind',
        source: 'builtin:nordic_mist',
      );
      expect(service1.selectedTone.id, equals(added.id));
      expect(service1.customTones.length, equals(1));
      service1.dispose();

      // Verify persistence in a new AlarmService instance
      final service2 = AlarmService(
        prefs: storage.prefs,
        bridge: bridge,
      );
      expect(service2.customTones.length, equals(1));
      expect(service2.selectedTone.name, equals('Arctic Wind'));

      await service2.removeCustomTone(added.id);
      expect(service2.customTones, isEmpty);
      expect(service2.selectedTone.id, equals(AlarmTone.builtInTones.first.id));
      service2.dispose();
    });
  });
}
