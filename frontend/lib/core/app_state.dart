import 'package:flutter/material.dart';
import '../services/api_service.dart';

class AppStateNotifier extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system; // Follows phone Light/Dark mode by default
  String _preferredModel = 'optimal'; // 'optimal' (LP) | 'snowball'
  bool _paymentReminders = true;
  int _reminderDay = 5; // Single monthly payment reminder day (1-28)
  bool _checkinReminders = true;
  int _checkinDay = 1; // Monthly check-in day to update income & expenses (1-28)

  // New-User Onboarding & Guide Tour Order:
  // 0 = Tracker -> 1 = Loans -> 2 = AI Engine -> 3 = Home
  bool _showCoachMarks = false;
  int _coachStep = 0;

  // Reactive AI Plan & Single-Execute Protection
  bool _aiNeedsReview = false;
  String _aiUpdateReason = '';
  bool _aiExecutedThisMonth = false;

  ThemeMode get themeMode => _themeMode;
  bool get isFollowingSystemTheme => _themeMode == ThemeMode.system;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  String get preferredModel => _preferredModel;
  bool get paymentReminders => _paymentReminders;
  int get reminderDay => _reminderDay;
  bool get checkinReminders => _checkinReminders;
  int get checkinDay => _checkinDay;
  bool get showCoachMarks => _showCoachMarks;
  int get coachStep => _coachStep;
  bool get aiNeedsReview => _aiNeedsReview;
  String get aiUpdateReason => _aiUpdateReason;
  bool get aiExecutedThisMonth => _aiExecutedThisMonth;

  void setDarkMode(bool dark) {
    _themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  /// Called automatically whenever the phone's system Light/Dark mode changes
  void syncWithPhoneTheme() {
    if (_themeMode != ThemeMode.system) {
      _themeMode = ThemeMode.system;
      notifyListeners();
    }
  }

  void setPreferredModel(String model) {
    _preferredModel = model;
    _aiExecutedThisMonth = false;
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

  void setCheckinReminders(bool enabled) {
    _checkinReminders = enabled;
    notifyListeners();
  }

  void setCheckinDay(int day) {
    _checkinDay = day.clamp(1, 28);
    notifyListeners();
  }

  void markAiPlanNeedsReview(String reason) {
    ApiService.clearExecutedSnapshot();
    _aiNeedsReview = true;
    _aiUpdateReason = reason;
    _aiExecutedThisMonth = false;
    notifyListeners();
  }

  void markAiExecuted() {
    _aiNeedsReview = false;
    _aiUpdateReason = '';
    _aiExecutedThisMonth = true;
    notifyListeners();
  }

  void markAiModifiedBySlider() {
    if (!_aiExecutedThisMonth) return;
    _aiExecutedThisMonth = false;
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
    _coachStep = 0; // Starts on Tracker -> Loans -> AI Engine -> Home
    notifyListeners();
  }

  void nextCoachStep() {
    if (_coachStep < 3) {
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
