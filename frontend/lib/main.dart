import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'views/auth_screen.dart';

void main() {
  runApp(const KiraKiraApp());
}

class KiraKiraApp extends StatelessWidget {
  const KiraKiraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KiraKira AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const AuthScreen(),
    );
  }
}
