import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AppStateNotifier extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.light; // Day Mode default
  String _preferredModel = 'optimal'; // 'optimal' (LP) | 'snowball'
  bool _paymentReminders = true;
  int _reminderDay = 5; // Single monthly reminder day (1-28)
  bool _showCoachMarks = false;
  int _coachStep = 0; // 0=Home, 1=Tracker, 2=AI Engine

  // Reactive AI Plan flag (set whenever Tracker or Loans change)
  bool _aiNeedsReview = false;
  String _aiUpdateReason = '';

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  String get preferredModel => _preferredModel;
  bool get paymentReminders => _paymentReminders;
  int get reminderDay => _reminderDay;
  bool get showCoachMarks => _showCoachMarks;
  int get coachStep => _coachStep;
  bool get aiNeedsReview => _aiNeedsReview;
  String get aiUpdateReason => _aiUpdateReason;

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

  void setReminderDay(int day) {
    _reminderDay = day.clamp(1, 28);
    notifyListeners();
  }

  void markAiPlanNeedsReview(String reason) {
    ApiService.clearExecutedSnapshot();
    _aiNeedsReview = true;
    _aiUpdateReason = reason;
    notifyListeners();
  }

  void clearAiPlanNeedsReview() {
    if (!_aiNeedsReview && _aiUpdateReason.isEmpty) return;
    _aiNeedsReview = false;
    _aiUpdateReason = '';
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
