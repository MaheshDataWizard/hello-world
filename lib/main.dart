import 'package:flutter/material.dart';
import 'services/alarm_service.dart';
import 'services/user_storage_service.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageService = await UserStorageService.getInstance();
  final alarmService = AlarmService(prefs: storageService.prefs);
  runApp(
    MyApp(
      storageService: storageService,
      alarmService: alarmService,
    ),
  );
}

class MyApp extends StatefulWidget {
  final UserStorageService storageService;
  final AlarmService? alarmService;

  const MyApp({
    super.key,
    required this.storageService,
    this.alarmService,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late String? _userName;
  late final AlarmService _alarmService;
  late final bool _ownsAlarmService;

  @override
  void initState() {
    super.initState();
    _userName = widget.storageService.getUserName();
    _ownsAlarmService = widget.alarmService == null;
    _alarmService = widget.alarmService ??
        AlarmService(prefs: widget.storageService.prefs);
  }

  @override
  void dispose() {
    if (_ownsAlarmService) {
      _alarmService.dispose();
    }
    super.dispose();
  }

  Future<void> _handleNameSubmitted(String name) async {
    final success = await widget.storageService.saveUserName(name);
    if (success) {
      setState(() {
        _userName = name;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasName = _userName != null && _userName!.isNotEmpty;

    return MaterialApp(
      title: 'Time Greeting App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: hasName
          ? HomeScreen(
              initialUserName: _userName!,
              storageService: widget.storageService,
              alarmService: _alarmService,
            )
          : OnboardingScreen(
              onNameSubmitted: _handleNameSubmitted,
            ),
    );
  }
}
