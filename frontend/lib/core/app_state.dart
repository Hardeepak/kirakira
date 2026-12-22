import 'package:flutter/material.dart';

class AppStateNotifier extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.light; // Day Mode default
  String _preferredModel = 'optimal'; // 'optimal' (LP) | 'snowball'
  bool _paymentReminders = true;
  bool _showCoachMarks = false;
  int _coachStep = 0; // 0=Home, 1=Tracker, 2=AI Engine

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  String get preferredModel => _preferredModel;
  bool get paymentReminders => _paymentReminders;
  bool get showCoachMarks => _showCoachMarks;
  int get coachStep => _coachStep;

  void setDarkMode(bool dark) {
    _themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  void setPreferredModel(String model) {
    _preferredModel = model;
    notifyListeners();
  }

  void setPaymentReminders(bool enabled) {
    _paymentReminders = enabled;
    notifyListeners();
  }

  void startCoachTour() {
    _showCoachMarks = true;
    _coachStep = 0;
    notifyListeners();
  }

  void nextCoachStep() {
    if (_coachStep < 2) {
      _coachStep++;
    } else {
      _showCoachMarks = false;
    }
    notifyListeners();
  }

  void dismissCoachTour() {
    _showCoachMarks = false;
    notifyListeners();
  }
}
