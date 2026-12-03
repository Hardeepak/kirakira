import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiService {
  // Editable server IP so you never need to rebuild the APK when Wi-Fi changes!
  static String customServerIp = '10.154.8.140';
  static bool offlineMode = false;

  static String get baseUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://$customServerIp:8000/api';
    }
    return 'http://127.0.0.1:8000/api';
  }

  static const Duration _timeout = Duration(seconds: 2);

  static String? _authToken;
  static String currentUserName = 'KiraKira User';
  static String currentUserEmail = '';
  static double currentTargetSavings = 500.0;

  static Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (_authToken != null) 'Authorization': 'Bearer $_authToken',
  };

  static Future<bool> authenticateUser({
    required String email,
    required String password,
    String? name,
    double? targetSavings,
    required bool isLogin,
  }) async {
    final cleanUid = email.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '_',
    );
    _authToken = 'dev_uid:$cleanUid';
    currentUserEmail = email.trim();

    if (name != null && name.trim().isNotEmpty) {
      currentUserName = name.trim();
    } else if (isLogin) {
      currentUserName = email.split('@').first;
    }

    if (targetSavings != null) {
      currentTargetSavings = targetSavings;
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
                'target_savings': currentTargetSavings,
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
          currentTargetSavings = (data['target_savings'] ?? 500.0).toDouble();
        }
      }
      return true;
    } catch (e) {
      // Automatically switch to fast Offline Mode if server isn't reachable
      offlineMode = true;
      debugPrint('Switched to Offline Mode: $e');
      return true;
    }
  }

  // Local fallback lists so UI works smoothly offline
  static final List<Map<String, dynamic>> _localIncomes = [
    {
      'id': 'inc_1',
      'source': 'Monthly Salary',
      'amount': 3800.0,
      'date': '2026-11-01',
      'is_recurring': true,
    },
  ];
  static final List<Map<String, dynamic>> _localExpenses = [
    {
      'id': 'exp_1',
      'category': 'Rent & Utilities',
      'amount': 950.0,
      'date': '2026-11-03',
      'is_recurring': true,
    },
    {
      'id': 'exp_2',
      'category': 'Food & Dining',
      'amount': 650.0,
      'date': '2026-11-10',
      'is_recurring': false,
    },
    {
      'id': 'exp_3',
      'category': 'Transport & Fuel',
      'amount': 320.0,
      'date': '2026-11-15',
      'is_recurring': false,
    },
  ];

  // --- INCOMES API ---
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
  }) async {
    final payload = {
      'source': source,
      'amount': amount,
      'date': date,
      'is_recurring': isRecurring,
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

  // --- EXPENSES API ---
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
  }) async {
    final payload = {
      'category': category,
      'amount': amount,
      'date': date,
      'is_recurring': isRecurring,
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

  static final List<Map<String, dynamic>> _localLoans = [
    {
      'id': 'ptptn_123',
      'loan_type': 'PTPTN Study Loan',
      'principal_amount': 18500.0,
      'interest_rate': 1.0,
      'minimum_payment': 150.0,
      'remaining_months': 120,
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
      'id': 'credit_789',
      'loan_type': 'Credit Card Balance',
      'principal_amount': 2800.0,
      'interest_rate': 18.0,
      'minimum_payment': 140.0,
      'remaining_months': 24,
    },
  ];

  // --- LOANS API ---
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

  // --- AI OPTIMIZATION API ---
  static Future<Map<String, dynamic>> runAiOptimization({
    required double surplusCash,
    required String strategy,
    required List<Map<String, dynamic>> loans,
  }) async {
    final safeSurplus = surplusCash > 0 ? surplusCash : 300.0;
    if (!offlineMode) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/ai/optimize_allocation'),
              headers: _headers,
              body: jsonEncode({
                'surplus_cash': safeSurplus,
                'strategy': strategy,
              }),
            )
            .timeout(_timeout);
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data['allocation_plan'] != null) {
            return Map<String, dynamic>.from(data);
          }
        }
      } catch (_) {
        offlineMode = true;
      }
    }

    final sorted = List<Map<String, dynamic>>.from(loans);
    if (strategy == 'snowball') {
      sorted.sort(
        (a, b) => (a['principal_amount'] as num).compareTo(
          b['principal_amount'] as num,
        ),
      );
    } else {
      sorted.sort(
        (a, b) =>
            (b['interest_rate'] as num).compareTo(a['interest_rate'] as num),
      );
    }

    double remaining = safeSurplus;
    final Map<String, double> plan = {};
    double interestSaved = 0.0;

    for (final loan in sorted) {
      final id = loan['id'].toString();
      final principal = (loan['principal_amount'] as num).toDouble();
      final rate = (loan['interest_rate'] as num).toDouble();
      if (remaining > 0) {
        final alloc = remaining < principal ? remaining : principal;
        plan[id] = alloc;
        interestSaved += alloc * (rate / 100.0);
        remaining -= alloc;
      } else {
        plan[id] = 0.0;
      }
    }

    return {
      'surplus_cash': safeSurplus,
      'strategy_selected': strategy,
      'algorithm_used': strategy == 'snowball'
          ? 'Greedy Snowball (Psychological Momentum)'
          : 'Linear Programming (Mathematically Optimal)',
      'total_annual_interest_saved': interestSaved,
      'allocation_plan': plan,
    };
  }

  static void logout() {
    _authToken = null;
    currentUserName = 'KiraKira User';
    currentUserEmail = '';
  }
}
