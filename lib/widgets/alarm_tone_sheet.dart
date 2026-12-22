import 'package:flutter/material.dart';

import '../models/alarm_models.dart';
import '../services/alarm_service.dart';
import '../theme/app_theme.dart';

Future<void> showAlarmToneSheet(
  BuildContext context,
  AlarmService alarmService,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => AlarmToneSheet(alarmService: alarmService),
  );
}

class AlarmToneSheet extends StatelessWidget {
  final AlarmService alarmService;

  const AlarmToneSheet({super.key, required this.alarmService});

  Future<void> _handlePickAudioFile(BuildContext context) async {
    final result = await alarmService.pickAndAddDeviceTone();
    if (!context.mounted) return;

    if (!result.supported) {
      await _showManualCustomToneDialog(context);
      return;
    }

    if (result.name != null && result.source != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added tone "${result.name}"')),
      );
    }
  }

  Future<void> _handlePickSystemRingtone(BuildContext context) async {
    final result = await alarmService.pickAndAddSystemRingtone();
    if (!context.mounted) return;

    if (!result.supported) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('System ringtone picker is available on Android devices.'),
        ),
      );
      return;
    }

    if (result.name != null && result.source != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added tone "${result.name}"')),
      );
    }
  }

  Future<void> _showManualCustomToneDialog(BuildContext context) async {
    final nameController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String baseSource = AlarmTone.builtInTones.first.source;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text(
                'Add Custom Alarm Tone',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: nameController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Tone Name',
                        hintText: 'e.g. Morning Focus Bell',
                        prefixIcon: Icon(Icons.music_note_outlined),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a tone name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: baseSource,
                      decoration: const InputDecoration(
                        labelText: 'Sound Profile',
                        prefixIcon: Icon(Icons.graphic_eq_rounded),
                      ),
                      items: AlarmTone.builtInTones
                          .map(
                            (tone) => DropdownMenuItem<String>(
                              value: tone.source,
                              child: Text(tone.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => baseSource = value);
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (formKey.currentState?.validate() ?? false) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
                  child: const Text('Add Tone'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true && nameController.text.trim().isNotEmpty) {
      final created = await alarmService.addCustomTone(
        name: nameController.text.trim(),
        source: baseSource,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added tone "${created.name}"')),
        );
      }
    }
    nameController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: alarmService,
        builder: (context, _) {
          final tones = alarmService.allTones;
          final selectedId = alarmService.selectedToneId;
          final previewingId = alarmService.previewingToneId;

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primarySoft,
                      ),
                      child: const Icon(
                        Icons.music_note_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alarm Tones',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Select a calm tone or add your own',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        alarmService.stopPreview();
                        Navigator.of(context).pop();
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: tones.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final tone = tones[index];
                        final isSelected = tone.id == selectedId;
                        final isPreviewing = tone.id == previewingId;

                        return Material(
                          color: isSelected
                              ? AppColors.primarySoft
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => alarmService.selectTone(tone.id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    tooltip: isPreviewing
                                        ? 'Stop Preview'
                                        : 'Preview Tone',
                                    onPressed: () =>
                                        alarmService.togglePreviewTone(tone),
                                    icon: Icon(
                                      isPreviewing
                                          ? Icons.stop_circle_rounded
                                          : Icons.play_circle_outline_rounded,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tone.name,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          tone.isCustom
                                              ? 'Custom tone'
                                              : 'Built-in calm tone',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (tone.isCustom)
                                    IconButton(
                                      tooltip: 'Delete custom tone',
                                      onPressed: () =>
                                          alarmService.removeCustomTone(tone.id),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 20,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  Icon(
                                    isSelected
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.textSecondary
                                            .withValues(alpha: 0.5),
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
                const SizedBox(height: 16),
                const Divider(color: AppColors.border, height: 1),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _handlePickAudioFile(context),
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: const Text('Add Alarm Tone'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () => _handlePickSystemRingtone(context),
                      icon: const Icon(Icons.library_music_outlined, size: 18),
                      label: const Text('System'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
