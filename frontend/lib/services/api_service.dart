import 'dart:convert';
import 'dart:math' as math;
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
  static bool? currentDarkMode; // null = follow phone system theme
  static bool currentPaymentReminders = true;
  static int currentReminderDay = 5;
  static bool currentCheckinReminders = true;
  static int currentCheckinDay = 1;
  static double? lastExecutedSaving;
  static double? lastExecutedDebtPay;
  static final Map<String, Map<String, double>> _localExecutedPlansByMonth = {};

  static void clearExecutedSnapshot() {
    lastExecutedSaving = null;
    lastExecutedDebtPay = null;
  }

  /// Exact reducing-balance total remaining payable (Principal + Interest)
  static double computeTotalPayable({
    required double principal,
    required double apr,
    required int months,
  }) {
    if (principal <= 0) return 0.0;
    if (apr <= 0 || months <= 0) return principal;
    final r = (apr / 100.0) / 12.0;
    final factor = math.pow(1.0 + r, months).toDouble();
    if (factor <= 1.0) return principal;
    final monthlyPmt = principal * (r * factor) / (factor - 1.0);
    final total = monthlyPmt * months;
    return total < principal ? principal : total;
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

  static double sumMonthlyAmount(List<Map<String, dynamic>> items) => items.fold(
        0.0,
        (s, item) =>
            s +
            toMonthlyAmount(
              (item['amount'] as num).toDouble(),
              item['is_recurring'] == true,
              (item['frequency'] ?? 'monthly').toString(),
            ),
      );

  static Map<String, dynamic> _profilePayload() => {
        'name': currentUserName,
        'username': currentUserName,
        'email': currentUserEmail,
        'age': currentUserAge,
        'education': currentUserEducation,
        'target_savings': currentTargetSavings,
        'preferred_model': currentPreferredModel,
        'dark_mode': ?currentDarkMode,
        'payment_reminders': currentPaymentReminders,
        'reminder_day': currentReminderDay,
        'checkin_reminders': currentCheckinReminders,
        'checkin_day': currentCheckinDay,
      };

  // --- AUTH & PROFILE (SUPPORTS LOGIN VIA EMAIL OR USERNAME) ---
  static Future<bool> authenticateUser({
    required String email,
    required String password,
    String? name,
    required bool isLogin,
  }) async {
    final ident = email.trim();
    String resolvedUid =
        ident.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
    String resolvedEmail = ident.contains('@') ? ident : '';

    // Resolve username -> exact Firestore uid on Login (email loaded after auth)
    if (isLogin && !ident.contains('@') && !offlineMode) {
      try {
        final r = await http
            .post(
              Uri.parse('$baseUrl/users/resolve-login'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'identifier': ident}),
            )
            .timeout(_timeout);
        if (r.statusCode == 200) {
          final rd = jsonDecode(r.body);
          if (rd['uid'] != null && rd['uid'].toString().isNotEmpty) {
            resolvedUid = rd['uid'].toString();
          }
          if (rd['name'] != null && rd['name'].toString().isNotEmpty) {
            currentUserName = rd['name'].toString();
          }
        }
      } catch (e) {
        debugPrint('resolve-login fallback: $e');
      }
    }

    _authToken = 'dev_uid:$resolvedUid';
    currentUserEmail = resolvedEmail;

    if (name != null && name.trim().isNotEmpty) {
      currentUserName = name.trim();
    } else if (isLogin) {
      currentUserName = ident.contains('@') ? ident.split('@').first : ident;
    }

    if (offlineMode) return true;

    try {
      if (!isLogin) {
        await http
            .post(
              Uri.parse('$baseUrl/users/'),
              headers: _headers,
              body: jsonEncode(_profilePayload()),
            )
            .timeout(_timeout);
      } else {
        final res = await http
            .get(Uri.parse('$baseUrl/users/'), headers: _headers)
            .timeout(_timeout);
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          currentUserName = data['name'] ?? currentUserName;
          if (data['email'] != null && data['email'].toString().isNotEmpty) {
            currentUserEmail = data['email'].toString();
          }
          currentUserAge = (data['age'] ?? 24) as int;
          currentUserEducation = (data['education'] ?? 2) as int;
          currentTargetSavings = (data['target_savings'] ?? 0.0).toDouble();
          currentPreferredModel = data['preferred_model'] ?? 'optimal';
          currentDarkMode = data['dark_mode'] as bool?;
          currentPaymentReminders = data['payment_reminders'] ?? true;
          currentReminderDay = (data['reminder_day'] ?? 5) as int;
          currentCheckinReminders = data['checkin_reminders'] ?? true;
          currentCheckinDay = (data['checkin_day'] ?? 1) as int;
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
    bool? checkinReminders,
    int? checkinDay,
  }) async {
    currentUserName = name.trim();
    currentUserAge = age;
    currentUserEducation = education;
    currentTargetSavings = targetSavings;
    if (preferredModel != null) currentPreferredModel = preferredModel;
    if (darkMode != null) currentDarkMode = darkMode;
    if (paymentReminders != null) currentPaymentReminders = paymentReminders;
    if (reminderDay != null) currentReminderDay = reminderDay.clamp(1, 28);
    if (checkinReminders != null) currentCheckinReminders = checkinReminders;
    if (checkinDay != null) currentCheckinDay = checkinDay.clamp(1, 28);

    if (!offlineMode) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/users/'),
              headers: _headers,
              body: jsonEncode(_profilePayload()),
            )
            .timeout(_timeout);
        return res.statusCode == 200;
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
        return res.statusCode == 200;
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
        return res.statusCode == 200;
      } catch (_) {
        offlineMode = true;
      }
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
        return res.statusCode == 200;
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
        return res.statusCode == 200;
      } catch (_) {
        offlineMode = true;
      }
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
        return res.statusCode == 200;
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
        return res.statusCode == 200;
      } catch (_) {
        offlineMode = true;
      }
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

    return computeAllocationLocal(
      availableBalance: safeBalance,
      strategy: strategy,
      loans: loans,
      savingAllocation: savingAllocation,
    );
  }

  /// Pure synchronous (<0.1ms) exact mirror of backend min-floor + 1/4 saving + LP/Snowball math
  /// Used during Slider.onChanged for lag-free 60fps dragging!
  static Map<String, dynamic> computeAllocationLocal({
    required double availableBalance,
    required String strategy,
    required List<Map<String, dynamic>> loans,
    double? savingAllocation,
    bool isHighRisk = false,
  }) {
    final safeBalance = availableBalance > 0 ? availableBalance : 0.0;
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

    Map<String, dynamic> wealthSuggestion;
    if (savingAmt <= 0) {
      wealthSuggestion = {
        'emergency_fund': 0.0,
        'investment': 0.0,
        'emergency_pct': 0,
        'investment_pct': 0,
        'summary': 'Aggressive debt payoff mode is active:',
        'bullets': [
          {
            'label': '0% : RM 0',
            'detail': 'All surplus is directed toward clearing high-APR debt.',
          },
          {
            'label': 'AI Tip',
            'detail': 'Consider keeping at least RM 200 aside for sudden emergencies.',
          },
        ],
        'message':
            'Aggressive debt payoff mode active. Consider keeping at least RM 200 aside for sudden emergencies.',
      };
    } else if (savingAmt < 300 || isHighRisk) {
      final amt = savingAmt.round();
      wealthSuggestion = {
        'emergency_fund': savingAmt,
        'investment': 0.0,
        'emergency_pct': 100,
        'investment_pct': 0,
        'summary': isHighRisk
            ? 'Your AI risk profile recommends strengthening your safety buffer first:'
            : 'Build your emergency cushion first before investing:',
        'bullets': [
          {
            'label': '100% : RM $amt',
            'detail': 'Emergency Fund (3-month safety buffer)',
          },
          {
            'label': '0% : RM 0',
            'detail': 'Hold investing until buffer & risk improve',
          },
        ],
        'message':
            'Keep 100% (RM $amt) in your Emergency Fund first to build a safe 3-month buffer while clearing high-interest debt.',
      };
    } else {
      final emerg = (savingAmt * 0.70).round();
      final inv = savingAmt.round() - emerg;
      wealthSuggestion = {
        'emergency_fund': emerg.toDouble(),
        'investment': inv.toDouble(),
        'emergency_pct': 70,
        'investment_pct': 30,
        'summary':
            'Based on your AI risk profile, split your RM ${savingAmt.toStringAsFixed(0)} savings:',
        'bullets': [
          {
            'label': '70% : RM $emerg',
            'detail': 'Emergency Fund (3-month safety buffer)',
          },
          {
            'label': '30% : RM $inv',
            'detail': 'Low-Risk Investment (ASB / Tabung Haji / Versa ~4.5% p.a.)',
          },
        ],
        'message':
            'Keep RM $emerg (70%) in your Emergency Fund and allocate RM $inv (30%) to low-risk investments (ASB / Tabung Haji / Versa ~4.5% p.a.) to grow passive returns.',
      };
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
      'ml_high_risk_flag': isHighRisk,
      'ai_wealth_suggestion': wealthSuggestion,
    };
  }

  static Future<bool> executeAllocation({
    required double totalDebtPaid,
    required double savingAllocated,
    required Map<String, dynamic> allocationPlan,
  }) async {
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    if (!offlineMode) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/ai/execute_allocation'),
              headers: _headers,
              body: jsonEncode({
                'month': monthKey,
                'total_debt_paid': totalDebtPaid,
                'saving_allocated': savingAllocated,
                'allocation_plan': allocationPlan,
              }),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) {
          lastExecutedDebtPay = totalDebtPaid;
          lastExecutedSaving = savingAllocated;
          return true;
        }
        return false;
      } catch (e) {
        offlineMode = true;
        debugPrint('Offline executeAllocation fallback: $e');
      }
    }

    lastExecutedDebtPay = totalDebtPaid;
    lastExecutedSaving = savingAllocated;

    // Apply idempotent delta deduction to local offline loans
    final prevPlan = _localExecutedPlansByMonth[monthKey] ?? <String, double>{};
    final newPlan = <String, double>{};
    for (final loan in _localLoans) {
      final lid = loan['id'].toString();
      final oldPaid = prevPlan[lid] ?? 0.0;
      final newPaid = (allocationPlan[lid] as num? ?? 0.0).toDouble();
      final delta = newPaid - oldPaid;
      if (delta.abs() > 0.001) {
        final curP = (loan['principal_amount'] as num).toDouble();
        loan['principal_amount'] = (curP - delta).clamp(0.0, double.infinity);
      }
      newPlan[lid] = newPaid;
    }
    _localExecutedPlansByMonth[monthKey] = newPlan;
    return true;
  }

  static const String demoEmail = '225220@student.upm.edu.my';

  /// Signs into the dedicated demo account and seeds sample Malaysian data if empty.
  static Future<bool> loginDemoUser() async {
    currentUserAge = 24;
    currentUserEducation = 2;
    await authenticateUser(
      email: demoEmail,
      password: '',
      name: 'Demo User',
      isLogin: true,
    );
    if (offlineMode) return true;

    final existingIncomes = await getIncomes();
    if (existingIncomes.isEmpty) {
      await addIncome(source: 'Monthly Salary', amount: 4500.0, date: '2026-12-01', isRecurring: true, frequency: 'monthly');
      await addIncome(source: 'Freelance Design', amount: 700.0, date: '2026-12-12', isRecurring: false, frequency: 'monthly');
    }
    final existingExpenses = await getExpenses();
    if (existingExpenses.isEmpty) {
      await addExpense(category: 'Rent & Utilities', amount: 950.0, date: '2026-12-03', isRecurring: true, frequency: 'monthly');
      await addExpense(category: 'Groceries', amount: 180.0, date: '2026-12-10', isRecurring: true, frequency: 'weekly');
      await addExpense(category: 'Transport & Fuel', amount: 420.0, date: '2026-12-15', isRecurring: false, frequency: 'monthly');
    }
    final existingLoans = await getLoans();
    if (existingLoans.isEmpty) {
      await addLoan(loanType: 'Credit Card Balance', principalAmount: 2800.0, interestRate: 18.0, minimumPayment: 140.0, remainingMonths: 24);
      await addLoan(loanType: 'Car Hire Purchase', principalAmount: 32000.0, interestRate: 3.5, minimumPayment: 520.0, remainingMonths: 60);
      await addLoan(loanType: 'PTPTN Study Loan', principalAmount: 18500.0, interestRate: 1.0, minimumPayment: 150.0, remainingMonths: 120);
    }
    await updateUserProfile(
      name: currentUserName,
      age: currentUserAge,
      education: currentUserEducation,
      targetSavings: currentTargetSavings,
    );
    return true;
  }

  static void logout() {
    _authToken = null;
    currentUserName = 'KiraKira User';
    currentUserEmail = '';
    currentDarkMode = null;
    lastExecutedDebtPay = null;
    lastExecutedSaving = null;
  }
}
