import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/alarm_models.dart';

class TonePickResult {
  final bool supported;
  final String? name;
  final String? source;

  const TonePickResult({
    required this.supported,
    this.name,
    this.source,
  });
}

abstract class AlarmPlatformBridge {
  Future<void> requestNotificationPermission();
  Future<void> scheduleAlarm({
    required int id,
    required int triggerAtMillis,
    required String label,
    required String toneSource,
  });
  Future<void> cancelAlarm(int id);
  Future<void> previewTone(String toneSource);
  Future<void> playAlarmTone(String toneSource);
  Future<void> stopTone(int id);
  Future<TonePickResult> pickAudioFile();
  Future<TonePickResult> pickSystemRingtone();
}

class MethodChannelAlarmPlatformBridge implements AlarmPlatformBridge {
  static const MethodChannel _channel = MethodChannel('com.test.helloworld/alarm');

  @override
  Future<void> requestNotificationPermission() async {
    try {
      await _channel.invokeMethod('requestNotificationPermission');
    } on MissingPluginException {
      // Non-Android / test environment.
    } on PlatformException {
      // Ignore gracefully if permission flow is unavailable.
    }
  }

  @override
  Future<void> scheduleAlarm({
    required int id,
    required int triggerAtMillis,
    required String label,
    required String toneSource,
  }) async {
    try {
      await _channel.invokeMethod('scheduleAlarm', {
        'id': id,
        'triggerAtMillis': triggerAtMillis,
        'label': label,
        'toneSource': toneSource,
      });
    } on MissingPluginException {
      // Handled by in-app Dart countdown timer.
    } on PlatformException {
      // Fallback to in-app countdown.
    }
  }

  @override
  Future<void> cancelAlarm(int id) async {
    try {
      await _channel.invokeMethod('cancelAlarm', {'id': id});
    } on MissingPluginException {
      // Non-Android / test environment.
    } on PlatformException {
      // Ignore gracefully.
    }
  }

  @override
  Future<void> previewTone(String toneSource) async {
    try {
      await _channel.invokeMethod('previewTone', {'toneSource': toneSource});
    } on MissingPluginException {
      await SystemSound.play(SystemSoundType.alert);
    } on PlatformException {
      // Ignore gracefully.
    }
  }

  @override
  Future<void> playAlarmTone(String toneSource) async {
    try {
      await _channel.invokeMethod('playAlarmTone', {'toneSource': toneSource});
    } on MissingPluginException {
      await SystemSound.play(SystemSoundType.alert);
    } on PlatformException {
      // Ignore gracefully.
    }
  }

  @override
  Future<void> stopTone(int id) async {
    try {
      await _channel.invokeMethod('stopTone', {'id': id});
    } on MissingPluginException {
      // Non-Android / test environment.
    } on PlatformException {
      // Ignore gracefully.
    }
  }

  @override
  Future<TonePickResult> pickAudioFile() => _invokePicker('pickAudioFile');

  @override
  Future<TonePickResult> pickSystemRingtone() =>
      _invokePicker('pickSystemRingtone');

  Future<TonePickResult> _invokePicker(String method) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(method);
      if (result == null) {
        return const TonePickResult(supported: true);
      }
      return TonePickResult(
        supported: true,
        name: result['name'] as String?,
        source: result['source'] as String?,
      );
    } on MissingPluginException {
      return const TonePickResult(supported: false);
    } on PlatformException {
      return const TonePickResult(supported: false);
    }
  }
}

class AlarmService extends ChangeNotifier {
  static const String _customTonesKey = 'custom_alarm_tones';
  static const String _selectedToneIdKey = 'selected_alarm_tone_id';
  static const String _activeAlarmKey = 'active_alarm';
  static const int defaultAlarmId = 1001;

  final SharedPreferences _prefs;
  final AlarmPlatformBridge _bridge;
  final DateTime Function() _nowProvider;

  final StreamController<ActiveAlarm> _triggeredController =
      StreamController<ActiveAlarm>.broadcast();

  List<AlarmTone> _customTones = [];
  late String _selectedToneId;
  ActiveAlarm? _activeAlarm;
  String? _previewingToneId;
  Timer? _countdownTimer;
  Timer? _previewTimer;

  AlarmService({
    required this._prefs,
    AlarmPlatformBridge? bridge,
    DateTime Function()? nowProvider,
  })  : _bridge = bridge ?? MethodChannelAlarmPlatformBridge(),
        _nowProvider = nowProvider ?? DateTime.now {
    _loadState();
  }

  Stream<ActiveAlarm> get onAlarmTriggered => _triggeredController.stream;

  List<AlarmTone> get allTones => [
        ...AlarmTone.builtInTones,
        ..._customTones,
      ];

  List<AlarmTone> get customTones => List.unmodifiable(_customTones);

  AlarmTone get selectedTone {
    return findToneById(_selectedToneId) ?? AlarmTone.builtInTones.first;
  }

  String get selectedToneId => selectedTone.id;

  ActiveAlarm? get activeAlarm => _activeAlarm;

  String? get previewingToneId => _previewingToneId;

  bool get hasActiveAlarm => _activeAlarm != null;

  bool get isRinging => _activeAlarm?.isRinging ?? false;

  AlarmTone? findToneById(String id) {
    for (final tone in allTones) {
      if (tone.id == id) return tone;
    }
    return null;
  }

  int get remainingSeconds {
    final alarm = _activeAlarm;
    if (alarm == null) return 0;
    if (alarm.isRinging) return 0;
    if (alarm.isPaused) {
      return alarm.remainingSecondsWhenPaused ?? 0;
    }
    final diffMs = alarm.endTimeMillis - _nowProvider().millisecondsSinceEpoch;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil();
  }

  double get progress {
    final alarm = _activeAlarm;
    if (alarm == null || alarm.totalSeconds <= 0) return 0.0;
    final remaining = remainingSeconds.clamp(0, alarm.totalSeconds);
    return 1.0 - (remaining / alarm.totalSeconds);
  }

  void _loadState() {
    final tonesRaw = _prefs.getString(_customTonesKey);
    if (tonesRaw != null && tonesRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(tonesRaw) as List<dynamic>;
        _customTones = decoded
            .map((e) => AlarmTone.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _customTones = [];
      }
    }

    _selectedToneId =
        _prefs.getString(_selectedToneIdKey) ?? AlarmTone.builtInTones.first.id;
    if (findToneById(_selectedToneId) == null) {
      _selectedToneId = AlarmTone.builtInTones.first.id;
    }

    final alarmRaw = _prefs.getString(_activeAlarmKey);
    if (alarmRaw != null && alarmRaw.isNotEmpty) {
      try {
        final saved = ActiveAlarm.fromJson(
          jsonDecode(alarmRaw) as Map<String, dynamic>,
        );
        if (saved.isPaused || saved.isRinging) {
          _activeAlarm = saved;
        } else {
          final nowMs = _nowProvider().millisecondsSinceEpoch;
          if (saved.endTimeMillis > nowMs) {
            _activeAlarm = saved;
            _startTicker();
          } else {
            // Expired while app was closed; clear stale countdown cleanly.
            _prefs.remove(_activeAlarmKey);
          }
        }
      } catch (_) {
        _prefs.remove(_activeAlarmKey);
      }
    }
  }

  Future<void> startAlarm(int minutes) async {
    if (minutes < 1) return;

    await _stopPreviewInternal();
    await _bridge.requestNotificationPermission();

    final tone = selectedTone;
    final now = _nowProvider();
    final endTimeMillis =
        now.millisecondsSinceEpoch + (minutes * 60 * 1000);

    final alarm = ActiveAlarm(
      id: defaultAlarmId,
      durationMinutes: minutes,
      endTimeMillis: endTimeMillis,
      toneId: tone.id,
    );

    _activeAlarm = alarm;
    await _saveActiveAlarm();
    await _bridge.scheduleAlarm(
      id: alarm.id,
      triggerAtMillis: endTimeMillis,
      label: '${formatMinutesLabel(minutes)} timer finished',
      toneSource: tone.source,
    );

    _startTicker();
    notifyListeners();
  }

  Future<void> pauseAlarm() async {
    final alarm = _activeAlarm;
    if (alarm == null || alarm.isPaused || alarm.isRinging) return;

    final remaining = remainingSeconds;
    _countdownTimer?.cancel();
    _countdownTimer = null;

    _activeAlarm = alarm.copyWith(
      isPaused: true,
      remainingSecondsWhenPaused: remaining,
    );
    await _saveActiveAlarm();
    await _bridge.cancelAlarm(alarm.id);
    notifyListeners();
  }

  Future<void> resumeAlarm() async {
    final alarm = _activeAlarm;
    if (alarm == null || !alarm.isPaused || alarm.isRinging) return;

    final remaining = alarm.remainingSecondsWhenPaused ?? 0;
    if (remaining <= 0) {
      await _triggerAlarm(alarm);
      return;
    }

    final newEndMs =
        _nowProvider().millisecondsSinceEpoch + (remaining * 1000);
    final tone = findToneById(alarm.toneId) ?? selectedTone;

    _activeAlarm = alarm.copyWith(
      endTimeMillis: newEndMs,
      isPaused: false,
      clearPausedSeconds: true,
    );
    await _saveActiveAlarm();
    await _bridge.scheduleAlarm(
      id: alarm.id,
      triggerAtMillis: newEndMs,
      label: '${formatMinutesLabel(alarm.durationMinutes)} timer finished',
      toneSource: tone.source,
    );
    _startTicker();
    notifyListeners();
  }

  Future<void> cancelAlarm() async {
    final alarm = _activeAlarm;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _activeAlarm = null;
    await _prefs.remove(_activeAlarmKey);
    await _bridge.cancelAlarm(alarm?.id ?? defaultAlarmId);
    notifyListeners();
  }

  Future<void> snoozeAlarm({int minutes = 5}) async {
    await dismissRinging(notify: false);
    await startAlarm(minutes);
  }

  Future<void> dismissRinging({bool notify = true}) async {
    final alarm = _activeAlarm;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _activeAlarm = null;
    await _prefs.remove(_activeAlarmKey);
    await _bridge.stopTone(alarm?.id ?? defaultAlarmId);
    if (notify) {
      notifyListeners();
    }
  }

  Future<void> selectTone(String toneId) async {
    if (findToneById(toneId) == null) return;
    _selectedToneId = toneId;
    await _prefs.setString(_selectedToneIdKey, toneId);

    // If an alarm is currently active and running, reschedule with the new tone.
    final alarm = _activeAlarm;
    if (alarm != null && !alarm.isRinging) {
      final tone = selectedTone;
      _activeAlarm = alarm.copyWith(toneId: tone.id);
      await _saveActiveAlarm();
      if (!alarm.isPaused && remainingSeconds > 0) {
        await _bridge.scheduleAlarm(
          id: alarm.id,
          triggerAtMillis: alarm.endTimeMillis,
          label: '${formatMinutesLabel(alarm.durationMinutes)} timer finished',
          toneSource: tone.source,
        );
      }
    }

    notifyListeners();
  }

  Future<void> togglePreviewTone(AlarmTone tone) async {
    if (_previewingToneId == tone.id) {
      await _stopPreviewInternal();
      notifyListeners();
      return;
    }

    await _stopPreviewInternal();
    _previewingToneId = tone.id;
    notifyListeners();
    await _bridge.previewTone(tone.source);

    _previewTimer = Timer(const Duration(milliseconds: 3500), () {
      if (_previewingToneId == tone.id) {
        _previewingToneId = null;
        notifyListeners();
      }
    });
  }

  Future<void> stopPreview() async {
    await _stopPreviewInternal();
    notifyListeners();
  }

  Future<void> _stopPreviewInternal() async {
    _previewTimer?.cancel();
    _previewTimer = null;
    if (_previewingToneId != null) {
      _previewingToneId = null;
      await _bridge.stopTone(defaultAlarmId);
    }
  }

  Future<TonePickResult> pickAndAddDeviceTone() async {
    final res = await _bridge.pickAudioFile();
    if (res.supported && res.name != null && res.source != null) {
      await addCustomTone(name: res.name!, source: res.source!);
    }
    return res;
  }

  Future<TonePickResult> pickAndAddSystemRingtone() async {
    final res = await _bridge.pickSystemRingtone();
    if (res.supported && res.name != null && res.source != null) {
      await addCustomTone(name: res.name!, source: res.source!);
    }
    return res;
  }

  Future<AlarmTone> addCustomTone({
    required String name,
    required String source,
  }) async {
    final trimmedName = name.trim();
    final id = 'custom_${_nowProvider().microsecondsSinceEpoch}';
    final tone = AlarmTone(
      id: id,
      name: trimmedName.isEmpty ? 'Custom Tone' : trimmedName,
      source: source.trim(),
      isCustom: true,
    );
    _customTones = [..._customTones, tone];
    await _saveCustomTones();
    await selectTone(tone.id);
    return tone;
  }

  Future<void> removeCustomTone(String toneId) async {
    _customTones = _customTones.where((t) => t.id != toneId).toList();
    await _saveCustomTones();
    if (_selectedToneId == toneId) {
      await selectTone(AlarmTone.builtInTones.first.id);
    } else {
      notifyListeners();
    }
  }

  void _startTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final alarm = _activeAlarm;
      if (alarm == null || alarm.isPaused || alarm.isRinging) return;

      if (remainingSeconds <= 0) {
        _triggerAlarm(alarm);
      } else {
        notifyListeners();
      }
    });
  }

  Future<void> _triggerAlarm(ActiveAlarm alarm) async {
    _countdownTimer?.cancel();
    _countdownTimer = null;

    final ringing = alarm.copyWith(isRinging: true, isPaused: false);
    _activeAlarm = ringing;
    await _saveActiveAlarm();

    final tone = findToneById(ringing.toneId) ?? selectedTone;
    await _bridge.playAlarmTone(tone.source);

    if (!_triggeredController.isClosed) {
      _triggeredController.add(ringing);
    }
    notifyListeners();
  }

  /// Exposes manual tick check for deterministic tests if needed.
  @visibleForTesting
  Future<void> checkExpiration() async {
    final alarm = _activeAlarm;
    if (alarm == null || alarm.isPaused || alarm.isRinging) return;
    if (remainingSeconds <= 0) {
      await _triggerAlarm(alarm);
    }
  }

  Future<void> _saveCustomTones() async {
    final encoded = jsonEncode(_customTones.map((t) => t.toJson()).toList());
    await _prefs.setString(_customTonesKey, encoded);
  }

  Future<void> _saveActiveAlarm() async {
    if (_activeAlarm == null) {
      await _prefs.remove(_activeAlarmKey);
    } else {
      await _prefs.setString(
        _activeAlarmKey,
        jsonEncode(_activeAlarm!.toJson()),
      );
    }
  }

  static String formatMinutesLabel(int minutes) {
    if (minutes == 60) return '1 hour';
    if (minutes > 60 && minutes % 60 == 0) {
      final hours = minutes ~/ 60;
      return '$hours hours';
    }
    return '$minutes min';
  }

  static String formatCountdown(int totalSeconds) {
    final clamped = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = clamped ~/ 3600;
    final minutes = (clamped % 3600) ~/ 60;
    final seconds = clamped % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  static String formatClockTime(int epochMillis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMillis);
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _previewTimer?.cancel();
    _triggeredController.close();
    super.dispose();
  }
}
