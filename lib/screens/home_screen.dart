import 'dart:async';

import 'package:flutter/material.dart';
import '../models/alarm_models.dart';
import '../services/alarm_service.dart';
import '../services/user_storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/greeting_utils.dart';
import '../widgets/alarm_timer_card.dart';
import '../widgets/profile_edit_dialog.dart';

class HomeScreen extends StatefulWidget {
  final String initialUserName;
  final UserStorageService storageService;
  final AlarmService? alarmService;

  const HomeScreen({
    super.key,
    required this.initialUserName,
    required this.storageService,
    this.alarmService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late String _userName;
  late final AlarmService _alarmService;
  late final bool _ownsAlarmService;
  StreamSubscription<ActiveAlarm>? _alarmSub;
  bool _isAlarmDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _userName = widget.initialUserName;
    _ownsAlarmService = widget.alarmService == null;
    _alarmService = widget.alarmService ??
        AlarmService(prefs: widget.storageService.prefs);
    _alarmSub = _alarmService.onAlarmTriggered.listen(_showAlarmRingingDialog);
  }

  @override
  void dispose() {
    _alarmSub?.cancel();
    if (_ownsAlarmService) {
      _alarmService.dispose();
    }
    super.dispose();
  }

  void _openEditProfileDialog() {
    showDialog(
      context: context,
      builder: (context) => ProfileEditDialog(
        currentName: _userName,
        onNameSaved: _updateUserName,
      ),
    );
  }

  Future<void> _showAlarmRingingDialog(ActiveAlarm alarm) async {
    if (!mounted || _isAlarmDialogOpen) return;
    _isAlarmDialogOpen = true;
    final tone =
        _alarmService.findToneById(alarm.toneId) ?? _alarmService.selectedTone;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primarySoft,
              ),
              child: const Icon(
                Icons.notifications_active_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              "Time's Up!",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          'Your ${AlarmService.formatMinutesLabel(alarm.durationMinutes)} alarm is ringing (${tone.name}).',
          style: const TextStyle(
            fontSize: 15,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _alarmService.snoozeAlarm(minutes: 5);
            },
            icon: const Icon(Icons.snooze_rounded, size: 18),
            label: const Text('Snooze 5m'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _alarmService.dismissRinging();
            },
            child: const Text('Dismiss'),
          ),
        ],
      ),
    );
    _isAlarmDialogOpen = false;
  }

  Future<void> _updateUserName(String newName) async {
    if (newName.isEmpty || newName == _userName) return;

    final success = await widget.storageService.saveUserName(newName);
    if (success && mounted) {
      setState(() {
        _userName = newName;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Name updated to "$newName"'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final greeting = GreetingUtils.getGreetingInfo(now, _userName);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Greeting'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Tooltip(
              message: 'Edit Profile Name',
              child: Material(
                color: AppColors.surface,
                shape: const StadiumBorder(
                  side: BorderSide(color: AppColors.border),
                ),
                child: InkWell(
                  onTap: _openEditProfileDialog,
                  customBorder: const StadiumBorder(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(5, 5, 10, 5),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: greeting.softTint,
                          child: Text(
                            _userName.isNotEmpty
                                ? _userName[0].toUpperCase()
                                : 'U',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: greeting.primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.edit,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          greeting.gradientStart,
                          greeting.gradientEnd,
                        ],
                      ),
                      border: Border.all(color: AppColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.shadow.withValues(alpha: 0.06),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: greeting.softTint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            greeting.periodLabel.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: greeting.primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: greeting.softTint,
                            border: Border.all(
                              color:
                                  greeting.primaryColor.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Icon(
                            greeting.icon,
                            size: 38,
                            color: greeting.primaryColor,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          greeting.title,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                            letterSpacing: -0.4,
                            color: AppColors.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          greeting.subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 15,
                            height: 1.45,
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  AlarmTimerCard(alarmService: _alarmService),
                  const SizedBox(height: 18),
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: _openEditProfileDialog,
                      icon: const Icon(Icons.edit_note_rounded, size: 20),
                      label: const Text('Edit Name'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
