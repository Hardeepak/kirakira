import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/app_state.dart';
import 'core/app_theme.dart';
import 'views/auth_screen.dart';

void main() {
  runApp(const KiraKiraApp());
}

class KiraKiraApp extends StatelessWidget {
  const KiraKiraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppStateNotifier(),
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
