import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/app_state.dart';
import 'core/app_theme.dart';
import 'services/notification_service.dart';
import 'views/auth_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  runApp(const KiraKiraApp());
}

class KiraKiraApp extends StatefulWidget {
  const KiraKiraApp({super.key});

  @override
  State<KiraKiraApp> createState() => _KiraKiraAppState();
}

class _KiraKiraAppState extends State<KiraKiraApp> with WidgetsBindingObserver {
  final AppStateNotifier _appState = AppStateNotifier();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _appState.dispose();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    // When the user changes their phone's Light/Dark mode, follow the phone automatically!
    _appState.syncWithPhoneTheme();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _appState,
      child: Consumer<AppStateNotifier>(
        builder: (context, appState, _) {
          return MaterialApp(
            title: 'KiraKira AI',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: appState.themeMode,
            home: const AuthScreen(),
          );
        },
      ),
    );
  }
}
