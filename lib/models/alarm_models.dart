class AlarmTone {
  final String id;
  final String name;
  final String source;
  final bool isCustom;

  const AlarmTone({
    required this.id,
    required this.name,
    required this.source,
    this.isCustom = false,
  });

  static const List<AlarmTone> builtInTones = [
    AlarmTone(
      id: 'calm_chime',
      name: 'Calm Chime',
      source: 'builtin:calm_chime',
    ),
    AlarmTone(
      id: 'glacier_bell',
      name: 'Glacier Bell',
      source: 'builtin:glacier_bell',
    ),
    AlarmTone(
      id: 'nordic_mist',
      name: 'Nordic Mist',
      source: 'builtin:nordic_mist',
    ),
    AlarmTone(
      id: 'gentle_pulse',
      name: 'Gentle Pulse',
      source: 'builtin:gentle_pulse',
    ),
  ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'source': source,
        'isCustom': isCustom,
      };

  factory AlarmTone.fromJson(Map<String, dynamic> json) {
    return AlarmTone(
      id: json['id'] as String,
      name: json['name'] as String,
      source: json['source'] as String,
      isCustom: (json['isCustom'] as bool?) ?? true,
    );
  }
}

class ActiveAlarm {
  final int id;
  final int durationMinutes;
  final int endTimeMillis;
  final String toneId;
  final bool isPaused;
  final int? remainingSecondsWhenPaused;
  final bool isRinging;

  const ActiveAlarm({
    required this.id,
    required this.durationMinutes,
    required this.endTimeMillis,
    required this.toneId,
    this.isPaused = false,
    this.remainingSecondsWhenPaused,
    this.isRinging = false,
  });

  int get totalSeconds => durationMinutes * 60;

  ActiveAlarm copyWith({
    int? id,
    int? durationMinutes,
    int? endTimeMillis,
    String? toneId,
    bool? isPaused,
    int? remainingSecondsWhenPaused,
    bool clearPausedSeconds = false,
    bool? isRinging,
  }) {
    return ActiveAlarm(
      id: id ?? this.id,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      endTimeMillis: endTimeMillis ?? this.endTimeMillis,
      toneId: toneId ?? this.toneId,
      isPaused: isPaused ?? this.isPaused,
      remainingSecondsWhenPaused: clearPausedSeconds
          ? null
          : (remainingSecondsWhenPaused ?? this.remainingSecondsWhenPaused),
      isRinging: isRinging ?? this.isRinging,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'durationMinutes': durationMinutes,
        'endTimeMillis': endTimeMillis,
        'toneId': toneId,
        'isPaused': isPaused,
        'remainingSecondsWhenPaused': remainingSecondsWhenPaused,
        'isRinging': isRinging,
      };

  factory ActiveAlarm.fromJson(Map<String, dynamic> json) {
    return ActiveAlarm(
      id: json['id'] as int,
      durationMinutes: json['durationMinutes'] as int,
      endTimeMillis: json['endTimeMillis'] as int,
      toneId: json['toneId'] as String,
      isPaused: (json['isPaused'] as bool?) ?? false,
      remainingSecondsWhenPaused: json['remainingSecondsWhenPaused'] as int?,
      isRinging: (json['isRinging'] as bool?) ?? false,
    );
  }
}
