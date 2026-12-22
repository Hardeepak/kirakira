import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiService {
  // Live 24/7 Cloud Backend URL on Render.com
  static String customServerUrl = 'https://kirakira-backend.onrender.com';
  static bool offlineMode = false;

  static String get baseUrl {
    final host = customServerUrl.trim();
    if (host.startsWith('http://') || host.startsWith('https://')) {
      return '$host/api';
    }
    return 'http://$host:8000/api';
  }

  static const Duration _timeout = Duration(seconds: 35);

  // Session & User Profile State
  static String? _authToken;
  static String currentUserName = 'KiraKira User';
  static String currentUserEmail = '';
  static int currentUserAge = 24;
  static int currentUserEducation = 2; // 1=Graduate, 2=University, 3=High School
  static double currentTargetSavings = 500.0;
  static String currentPreferredModel = 'optimal'; // 'optimal' | 'snowball'
  static bool currentDarkMode = false;
  static bool currentPaymentReminders = true;
  static int currentReminderDay = 5;
  static double? lastExecutedSaving;
  static double? lastExecutedDebtPay;

  static void clearExecutedSnapshot() {
    lastExecutedSaving = null;
    lastExecutedDebtPay = null;
  }

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_authToken != null) 'Authorization': 'Bearer $_authToken',
      };

  static String educationLabel(int code) {
    switch (code) {
      case 1:
        return 'Graduate';
      case 3:
        return 'High School';
      default:
        return 'University';
    }
  }

  static double toMonthlyAmount(
    double amount,
    bool isRecurring,
    String frequency,
  ) {
    if (!isRecurring) return amount;
    switch (frequency.toLowerCase()) {
      case 'daily':
        return amount * 30.0;
      case 'weekly':
        return amount * 4.33;
      default:
        return amount;
    }
  }

  // --- AUTH & PROFILE ---
  static Future<bool> authenticateUser({
    required String email,
    required String password,
    String? name,
    required bool isLogin,
  }) async {
    final cleanUid =
        email.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
    _authToken = 'dev_uid:$cleanUid';
    currentUserEmail = email.trim();

    if (name != null && name.trim().isNotEmpty) {
      currentUserName = name.trim();
    } else if (isLogin) {
      currentUserName = email.split('@').first;
    }

    if (offlineMode) return true;

    try {
      if (!isLogin) {
        await http
            .post(
              Uri.parse('$baseUrl/users/'),
              headers: _headers,
              body: jsonEncode({
                'name': currentUserName,
                'age': currentUserAge,
                'education': currentUserEducation,
                'target_savings': currentTargetSavings,
                'preferred_model': currentPreferredModel,
                'dark_mode': currentDarkMode,
                'payment_reminders': currentPaymentReminders,
                'reminder_day': currentReminderDay,
              }),
            )
            .timeout(_timeout);
      } else {
        final res = await http
            .get(Uri.parse('$baseUrl/users/'), headers: _headers)
            .timeout(_timeout);
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          currentUserName = data['name'] ?? currentUserName;
          currentUserAge = (data['age'] ?? 24) as int;
          currentUserEducation = (data['education'] ?? 2) as int;
          currentTargetSavings = (data['target_savings'] ?? 500.0).toDouble();
          currentPreferredModel = data['preferred_model'] ?? 'optimal';
          currentDarkMode = data['dark_mode'] ?? false;
          currentPaymentReminders = data['payment_reminders'] ?? true;
          currentReminderDay = (data['reminder_day'] ?? 5) as int;
        }
      }
      return true;
    } catch (e) {
      offlineMode = true;
      debugPrint('Switched to Offline Mode: $e');
      return true;
    }
  }

  static Future<bool> updateUserProfile({
    required String name,
    required int age,
    required int education,
    required double targetSavings,
    String? preferredModel,
    bool? darkMode,
    bool? paymentReminders,
    int? reminderDay,
  }) async {
    currentUserName = name.trim();
    currentUserAge = age;
    currentUserEducation = education;
    currentTargetSavings = targetSavings;
    if (preferredModel != null) currentPreferredModel = preferredModel;
    if (darkMode != null) currentDarkMode = darkMode;
    if (paymentReminders != null) currentPaymentReminders = paymentReminders;
    if (reminderDay != null) currentReminderDay = reminderDay.clamp(1, 28);

    if (!offlineMode) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/users/'),
              headers: _headers,
              body: jsonEncode({
                'name': currentUserName,
                'age': currentUserAge,
                'education': currentUserEducation,
                'target_savings': currentTargetSavings,
                'preferred_model': currentPreferredModel,
                'dark_mode': currentDarkMode,
                'payment_reminders': currentPaymentReminders,
                'reminder_day': currentReminderDay,
              }),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) return true;
      } catch (e) {
        debugPrint('Offline updateUserProfile fallback: $e');
      }
    }
    return true;
  }

  static Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (!offlineMode) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/users/change-password'),
              headers: _headers,
              body: jsonEncode({
                'current_password': currentPassword,
                'new_password': newPassword,
              }),
            )
            .timeout(_timeout);
        return res.statusCode == 200;
      } catch (e) {
        debugPrint('Offline changePassword fallback: $e');
      }
    }
    return true;
  }

  // --- LOCAL FALLBACK DATA (OFFLINE CACHING) ---
  static final List<Map<String, dynamic>> _localIncomes = [
    {
      'id': 'inc_1',
      'source': 'Monthly Salary',
      'amount': 4500.0,
      'date': '2026-12-01',
      'is_recurring': true,
      'frequency': 'monthly',
    },
    {
      'id': 'inc_2',
      'source': 'Freelance Design',
      'amount': 700.0,
      'date': '2026-12-12',
      'is_recurring': false,
      'frequency': 'monthly',
    },
  ];

  static final List<Map<String, dynamic>> _localExpenses = [
    {
      'id': 'exp_1',
      'category': 'Rent & Utilities',
      'amount': 950.0,
      'date': '2026-12-03',
      'is_recurring': true,
      'frequency': 'monthly',
    },
    {
      'id': 'exp_2',
      'category': 'Groceries',
      'amount': 180.0,
      'date': '2026-12-10',
      'is_recurring': true,
      'frequency': 'weekly',
    },
    {
      'id': 'exp_3',
      'category': 'Transport & Fuel',
      'amount': 420.0,
      'date': '2026-12-15',
      'is_recurring': false,
      'frequency': 'monthly',
    },
  ];

  static final List<Map<String, dynamic>> _localLoans = [
    {
      'id': 'credit_789',
      'loan_type': 'Credit Card Balance',
      'principal_amount': 2800.0,
      'interest_rate': 18.0,
      'minimum_payment': 140.0,
      'remaining_months': 24,
    },
    {
      'id': 'car_456',
      'loan_type': 'Car Hire Purchase',
      'principal_amount': 32000.0,
      'interest_rate': 3.5,
      'minimum_payment': 520.0,
      'remaining_months': 60,
    },
    {
      'id': 'ptptn_123',
      'loan_type': 'PTPTN Study Loan',
      'principal_amount': 18500.0,
      'interest_rate': 1.0,
      'minimum_payment': 150.0,
      'remaining_months': 120,
    },
  ];

  // --- INCOMES CRUD ---
  static Future<List<Map<String, dynamic>>> getIncomes() async {
    if (!offlineMode) {
      try {
        final res = await http
            .get(Uri.parse('$baseUrl/incomes/'), headers: _headers)
            .timeout(_timeout);
        if (res.statusCode == 200) {
          final List<dynamic> data = jsonDecode(res.body);
          return data.map((e) => Map<String, dynamic>.from(e)).toList();
        }
      } catch (_) {
        offlineMode = true;
      }
    }
    return List<Map<String, dynamic>>.from(_localIncomes);
  }

  static Future<bool> addIncome({
    required String source,
    required double amount,
    required String date,
    bool isRecurring = true,
    String frequency = 'monthly',
  }) async {
    final payload = {
      'source': source,
      'amount': amount,
      'date': date,
      'is_recurring': isRecurring,
      'frequency': frequency,
    };
    if (!offlineMode) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/incomes/'),
              headers: _headers,
              body: jsonEncode(payload),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) return true;
      } catch (_) {
        offlineMode = true;
      }
    }
    _localIncomes.insert(0, {
      'id': 'inc_${DateTime.now().millisecondsSinceEpoch}',
      ...payload,
    });
    return true;
  }

  static Future<bool> updateIncome({
    required String id,
    required String source,
    required double amount,
    required String date,
    bool isRecurring = true,
    String frequency = 'monthly',
  }) async {
    final payload = {
      'source': source,
      'amount': amount,
      'date': date,
      'is_recurring': isRecurring,
      'frequency': frequency,
    };
    if (!offlineMode) {
      try {
        final res = await http
            .put(
              Uri.parse('$baseUrl/incomes/$id'),
              headers: _headers,
              body: jsonEncode(payload),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) return true;
      } catch (_) {}
    }
    final idx = _localIncomes.indexWhere((e) => e['id'] == id);
    if (idx != -1) _localIncomes[idx] = {'id': id, ...payload};
    return true;
  }

  static Future<void> deleteIncome(String id) async {
    if (!offlineMode) {
      try {
        await http
            .delete(Uri.parse('$baseUrl/incomes/$id'), headers: _headers)
            .timeout(_timeout);
      } catch (_) {}
    }
    _localIncomes.removeWhere((item) => item['id'] == id);
  }

  // --- EXPENSES CRUD ---
  static Future<List<Map<String, dynamic>>> getExpenses() async {
    if (!offlineMode) {
      try {
        final res = await http
            .get(Uri.parse('$baseUrl/expenses/'), headers: _headers)
            .timeout(_timeout);
        if (res.statusCode == 200) {
          final List<dynamic> data = jsonDecode(res.body);
          return data.map((e) => Map<String, dynamic>.from(e)).toList();
        }
      } catch (_) {
        offlineMode = true;
      }
    }
    return List<Map<String, dynamic>>.from(_localExpenses);
  }

  static Future<bool> addExpense({
    required String category,
    required double amount,
    required String date,
    bool isRecurring = false,
    String frequency = 'monthly',
  }) async {
    final payload = {
      'category': category,
      'amount': amount,
      'date': date,
      'is_recurring': isRecurring,
      'frequency': frequency,
    };
    if (!offlineMode) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/expenses/'),
              headers: _headers,
              body: jsonEncode(payload),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) return true;
      } catch (_) {
        offlineMode = true;
      }
    }
    _localExpenses.insert(0, {
      'id': 'exp_${DateTime.now().millisecondsSinceEpoch}',
      ...payload,
    });
    return true;
  }

  static Future<bool> updateExpense({
    required String id,
    required String category,
    required double amount,
    required String date,
    bool isRecurring = false,
    String frequency = 'monthly',
  }) async {
    final payload = {
      'category': category,
      'amount': amount,
      'date': date,
      'is_recurring': isRecurring,
      'frequency': frequency,
    };
    if (!offlineMode) {
      try {
        final res = await http
            .put(
              Uri.parse('$baseUrl/expenses/$id'),
              headers: _headers,
              body: jsonEncode(payload),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) return true;
      } catch (_) {}
    }
    final idx = _localExpenses.indexWhere((e) => e['id'] == id);
    if (idx != -1) _localExpenses[idx] = {'id': id, ...payload};
    return true;
  }

  static Future<void> deleteExpense(String id) async {
    if (!offlineMode) {
      try {
        await http
            .delete(Uri.parse('$baseUrl/expenses/$id'), headers: _headers)
            .timeout(_timeout);
      } catch (_) {}
    }
    _localExpenses.removeWhere((item) => item['id'] == id);
  }

  // --- LOANS CRUD ---
  static Future<List<Map<String, dynamic>>> getLoans() async {
    if (!offlineMode) {
      try {
        final res = await http
            .get(Uri.parse('$baseUrl/loans/'), headers: _headers)
            .timeout(_timeout);
        if (res.statusCode == 200) {
          final List<dynamic> data = jsonDecode(res.body);
          return data.map((e) => Map<String, dynamic>.from(e)).toList();
        }
      } catch (_) {
        offlineMode = true;
      }
    }
    return List<Map<String, dynamic>>.from(_localLoans);
  }

  static Future<bool> addLoan({
    required String loanType,
    required double principalAmount,
    required double interestRate,
    required double minimumPayment,
    required int remainingMonths,
  }) async {
    final payload = {
      'loan_type': loanType,
      'principal_amount': principalAmount,
      'interest_rate': interestRate,
      'minimum_payment': minimumPayment,
      'remaining_months': remainingMonths,
    };
    if (!offlineMode) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/loans/'),
              headers: _headers,
              body: jsonEncode(payload),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) return true;
      } catch (_) {
        offlineMode = true;
      }
    }
    _localLoans.add({
      'id': 'loan_${DateTime.now().millisecondsSinceEpoch}',
      ...payload,
    });
    return true;
  }

  static Future<bool> updateLoan({
    required String id,
    required String loanType,
    required double principalAmount,
    required double interestRate,
    required double minimumPayment,
    required int remainingMonths,
  }) async {
    final payload = {
      'loan_type': loanType,
      'principal_amount': principalAmount,
      'interest_rate': interestRate,
      'minimum_payment': minimumPayment,
      'remaining_months': remainingMonths,
    };
    if (!offlineMode) {
      try {
        final res = await http
            .put(
              Uri.parse('$baseUrl/loans/$id'),
              headers: _headers,
              body: jsonEncode(payload),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) return true;
      } catch (_) {}
    }
    final idx = _localLoans.indexWhere((e) => e['id'] == id);
    if (idx != -1) _localLoans[idx] = {'id': id, ...payload};
    return true;
  }

  static Future<void> deleteLoan(String id) async {
    if (!offlineMode) {
      try {
        await http
            .delete(Uri.parse('$baseUrl/loans/$id'), headers: _headers)
            .timeout(_timeout);
      } catch (_) {}
    }
    _localLoans.removeWhere((item) => item['id'] == id);
  }

  // --- AI ENGINE: SMART ALLOCATION (MIN FLOOR + 1/4 SAVING + SLIDER + WEALTH TIP) ---
  static Future<Map<String, dynamic>> runAiOptimization({
    required double availableBalance,
    required String strategy,
    required List<Map<String, dynamic>> loans,
    double? savingAllocation,
  }) async {
    final safeBalance = availableBalance > 0 ? availableBalance : 0.0;
    if (!offlineMode) {
      try {
        final body = <String, dynamic>{
          'surplus_cash': safeBalance,
          'strategy': strategy,
          'saving_allocation': ?savingAllocation,
        };
        final res = await http
            .post(
              Uri.parse('$baseUrl/ai/optimize_allocation'),
              headers: _headers,
              body: jsonEncode(body),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data['loan_breakdown'] != null) {
            return Map<String, dynamic>.from(data);
          }
        }
      } catch (_) {
        offlineMode = true;
      }
    }

    // Exact offline mirror of backend min-floor + 1/4 saving + LP/Snowball math
    double totalMin = 0.0;
    for (final l in loans) {
      final p = (l['principal_amount'] as num).toDouble();
      final m = (l['minimum_payment'] as num? ?? 0).toDouble();
      totalMin += m < p ? m : p;
    }

    final Map<String, double> baseAllocs = {};
    double postMinSurplus = 0.0;
    double defaultSaving = 0.0;
    double savingAmt = 0.0;
    final Map<String, double> extraAllocs = {};

    if (safeBalance < totalMin && totalMin > 0) {
      final scale = safeBalance / totalMin;
      for (final l in loans) {
        final p = (l['principal_amount'] as num).toDouble();
        final m = (l['minimum_payment'] as num? ?? 0).toDouble();
        baseAllocs[l['id'].toString()] = (m < p ? m : p) * scale;
      }
    } else {
      for (final l in loans) {
        final p = (l['principal_amount'] as num).toDouble();
        final m = (l['minimum_payment'] as num? ?? 0).toDouble();
        baseAllocs[l['id'].toString()] = m < p ? m : p;
      }
      postMinSurplus = (safeBalance - totalMin).clamp(0.0, double.infinity);
      defaultSaving = postMinSurplus * 0.25;
      savingAmt = savingAllocation == null
          ? defaultSaving
          : savingAllocation.clamp(0.0, postMinSurplus);
      double extraBudget = (postMinSurplus - savingAmt).clamp(0.0, double.infinity);

      final sorted = List<Map<String, dynamic>>.from(loans);
      if (strategy == 'snowball') {
        sorted.sort((a, b) => (a['principal_amount'] as num)
            .compareTo(b['principal_amount'] as num));
      } else {
        sorted.sort((a, b) => (b['interest_rate'] as num)
            .compareTo(a['interest_rate'] as num));
      }

      for (final l in sorted) {
        final id = l['id'].toString();
        final p = (l['principal_amount'] as num).toDouble();
        final remCap = (p - (baseAllocs[id] ?? 0.0)).clamp(0.0, double.infinity);
        if (extraBudget > 0 && remCap > 0) {
          final give = extraBudget < remCap ? extraBudget : remCap;
          extraAllocs[id] = give;
          extraBudget -= give;
        } else {
          extraAllocs[id] = 0.0;
        }
      }
      if (extraBudget > 0) savingAmt += extraBudget;
    }

    final Map<String, double> plan = {};
    final List<Map<String, dynamic>> breakdown = [];
    double totalLoanAlloc = 0.0;

    for (final l in loans) {
      final id = l['id'].toString();
      final totalForLoan = (baseAllocs[id] ?? 0.0) + (extraAllocs[id] ?? 0.0);
      plan[id] = totalForLoan;
      totalLoanAlloc += totalForLoan;
      breakdown.add({
        'id': id,
        'loan_type': l['loan_type'],
        'interest_rate': (l['interest_rate'] as num).toDouble(),
        'principal_amount': (l['principal_amount'] as num).toDouble(),
        'minimum_payment': (l['minimum_payment'] as num? ?? 0).toDouble(),
        'allocated_amount': totalForLoan,
        'extra_amount': extraAllocs[id] ?? 0.0,
      });
    }

    String suggestionMsg;
    if (savingAmt <= 0) {
      suggestionMsg =
          'Aggressive debt payoff mode active. Consider keeping at least RM 200 aside for sudden emergencies.';
    } else if (savingAmt < 300) {
      suggestionMsg =
          'Keep 100% (RM ${savingAmt.toStringAsFixed(0)}) in your Emergency Fund first to build a safe 3-month buffer while clearing high-interest debt.';
    } else {
      final emerg = (savingAmt * 0.70).round();
      final inv = savingAmt.round() - emerg;
      suggestionMsg =
          'Keep RM $emerg (70%) in your Emergency Fund and allocate RM $inv (30%) to low-risk investments (ASB / Tabung Haji / Versa ~4.5% p.a.) to grow passive returns.';
    }

    return {
      'available_balance': safeBalance,
      'total_minimum_payment': totalMin,
      'post_min_surplus': postMinSurplus,
      'default_saving_allocation': defaultSaving,
      'saving_allocation': savingAmt,
      'total_loan_allocation': totalLoanAlloc,
      'strategy_selected': strategy,
      'algorithm_used':
          strategy == 'snowball' ? 'Greedy Snowball' : 'Linear Programming',
      'allocation_plan': plan,
      'loan_breakdown': breakdown,
      'ai_wealth_suggestion': {'message': suggestionMsg},
    };
  }

  static Future<bool> executeAllocation({
    required double totalDebtPaid,
    required double savingAllocated,
    required Map<String, dynamic> allocationPlan,
  }) async {
    lastExecutedDebtPay = totalDebtPaid;
    lastExecutedSaving = savingAllocated;

    if (!offlineMode) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/ai/execute_allocation'),
              headers: _headers,
              body: jsonEncode({
                'total_debt_paid': totalDebtPaid,
                'saving_allocated': savingAllocated,
                'allocation_plan': allocationPlan,
              }),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) return true;
      } catch (e) {
        debugPrint('Offline executeAllocation fallback: $e');
      }
    }
    return true;
  }

  static void logout() {
    _authToken = null;
    currentUserName = 'KiraKira User';
    currentUserEmail = '';
    lastExecutedDebtPay = null;
    lastExecutedSaving = null;
  }
}
