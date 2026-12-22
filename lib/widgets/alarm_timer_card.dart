import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/alarm_models.dart';
import '../services/alarm_service.dart';
import '../theme/app_theme.dart';
import 'alarm_tone_sheet.dart';

class AlarmTimerCard extends StatefulWidget {
  final AlarmService alarmService;

  const AlarmTimerCard({
    super.key,
    required this.alarmService,
  });

  @override
  State<AlarmTimerCard> createState() => _AlarmTimerCardState();
}

class _AlarmTimerCardState extends State<AlarmTimerCard> {
  static const List<int> _presetMinutes = [15, 30, 45, 60];

  int _selectedPreset = 15;
  bool _isCustomSelected = false;
  late final TextEditingController _customMinutesController;
  String? _customErrorText;

  @override
  void initState() {
    super.initState();
    _customMinutesController = TextEditingController(text: '10');
  }

  @override
  void dispose() {
    _customMinutesController.dispose();
    super.dispose();
  }

  int? get _effectiveMinutes {
    if (!_isCustomSelected) return _selectedPreset;
    final parsed = int.tryParse(_customMinutesController.text.trim());
    if (parsed == null || parsed < 1) return null;
    return parsed;
  }

  void _selectPreset(int minutes) {
    setState(() {
      _isCustomSelected = false;
      _selectedPreset = minutes;
      _customErrorText = null;
    });
  }

  void _selectCustom() {
    setState(() {
      _isCustomSelected = true;
      _customErrorText = null;
    });
  }

  void _adjustCustomMinutes(int delta) {
    final current = int.tryParse(_customMinutesController.text.trim()) ?? 10;
    final next = (current + delta).clamp(1, 1440);
    setState(() {
      _customMinutesController.text = next.toString();
      _customMinutesController.selection = TextSelection.collapsed(
        offset: _customMinutesController.text.length,
      );
      _customErrorText = null;
    });
  }

  Future<void> _startAlarm() async {
    final minutes = _effectiveMinutes;
    if (minutes == null) {
      setState(() {
        _customErrorText = 'Enter 1 minute or more';
      });
      return;
    }
    setState(() {
      _customErrorText = null;
    });

    await widget.alarmService.startAlarm(minutes);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Alarm set for ${AlarmService.formatMinutesLabel(minutes)}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.alarmService,
      builder: (context, _) {
        final active = widget.alarmService.activeAlarm;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: active?.isRinging == true
                  ? AppColors.primary
                  : AppColors.border,
              width: active?.isRinging == true ? 1.6 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadow.withValues(alpha: 0.06),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: active == null
              ? _buildSetupView(context)
              : _buildActiveView(context, active),
        );
      },
    );
  }

  Widget _buildSetupView(BuildContext context) {
    final tone = widget.alarmService.selectedTone;
    final isPreviewing = widget.alarmService.previewingToneId == tone.id;
    final effectiveMinutes = _effectiveMinutes;
    final startLabel = effectiveMinutes != null
        ? 'Start Alarm (${AlarmService.formatMinutesLabel(effectiveMinutes)})'
        : 'Start Alarm';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primarySoft,
              ),
              child: const Icon(
                Icons.alarm_rounded,
                size: 21,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quick Alarm',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    'Choose a preset or enter custom minutes',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final minutes in _presetMinutes)
              _DurationChip(
                label: AlarmService.formatMinutesLabel(minutes),
                selected: !_isCustomSelected && _selectedPreset == minutes,
                onTap: () => _selectPreset(minutes),
              ),
            _DurationChip(
              label: 'Other',
              icon: Icons.tune_rounded,
              selected: _isCustomSelected,
              onTap: _selectCustom,
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: _isCustomSelected
              ? Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _StepperButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Decrease 1 minute',
                        onPressed: () => _adjustCustomMinutes(-1),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _customMinutesController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: InputDecoration(
                            labelText: 'Custom Minutes',
                            hintText: 'e.g. 10, 11, 12',
                            suffixText: 'min',
                            errorText: _customErrorText,
                          ),
                          onChanged: (_) {
                            if (_customErrorText != null) {
                              setState(() => _customErrorText = null);
                            } else {
                              setState(() {});
                            }
                          },
                          onSubmitted: (_) => _startAlarm(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StepperButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Increase 1 minute',
                        onPressed: () => _adjustCustomMinutes(1),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: isPreviewing ? 'Stop Preview' : 'Preview Tone',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                onPressed: () => widget.alarmService.togglePreviewTone(tone),
                icon: Icon(
                  isPreviewing
                      ? Icons.stop_circle_rounded
                      : Icons.volume_up_rounded,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Alarm Tone',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      tone.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => showAlarmToneSheet(context, widget.alarmService),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                label: const Text('Tone'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryDark,
                  backgroundColor: AppColors.primarySoft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _startAlarm,
          icon: const Icon(Icons.notifications_active_outlined, size: 20),
          label: Text(startLabel),
        ),
      ],
    );
  }

  Widget _buildActiveView(BuildContext context, ActiveAlarm active) {
    final tone = widget.alarmService.findToneById(active.toneId) ??
        widget.alarmService.selectedTone;
    final remaining = widget.alarmService.remainingSeconds;
    final progress = widget.alarmService.progress;

    if (active.isRinging) {
      return Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primarySoft,
            ),
            child: const Icon(
              Icons.notifications_active_rounded,
              size: 34,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            "Time's Up!",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${AlarmService.formatMinutesLabel(active.durationMinutes)} alarm • ${tone.name}',
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => widget.alarmService.snoozeAlarm(minutes: 5),
                  icon: const Icon(Icons.snooze_rounded, size: 18),
                  label: const Text('Snooze 5m'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => widget.alarmService.dismissRinging(),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Dismiss'),
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                active.isPaused ? 'PAUSED' : 'ALARM SET',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => showAlarmToneSheet(context, widget.alarmService),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.music_note_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      tone.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          AlarmService.formatCountdown(remaining),
          style: const TextStyle(
            fontSize: 42,
            fontWeight: FontWeight.w700,
            letterSpacing: -1,
            color: AppColors.textPrimary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          active.isPaused
              ? '${AlarmService.formatMinutesLabel(active.durationMinutes)} timer paused'
              : 'Rings at ${AlarmService.formatClockTime(active.endTimeMillis)}',
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: AppColors.primarySoft,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: active.isPaused
                    ? widget.alarmService.resumeAlarm
                    : widget.alarmService.pauseAlarm,
                icon: Icon(
                  active.isPaused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded,
                  size: 20,
                ),
                label: Text(active.isPaused ? 'Resume' : 'Pause'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextButton.icon(
                onPressed: widget.alarmService.cancelAlarm,
                icon: const Icon(Icons.close_rounded, size: 19),
                label: const Text('Cancel'),
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.background,
                  foregroundColor: AppColors.textSecondary,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DurationChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _DurationChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? AppColors.primaryDark : AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.primaryDark : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _StepperButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 52,
            height: 54,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(icon, color: AppColors.primaryDark),
          ),
        ),
      ),
    );
  }
}
