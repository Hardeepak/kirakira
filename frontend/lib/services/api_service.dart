import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiService {
  // automatically uses 10.0.2.2 for android emulator / 127.0.0.1 for windows/web
  static String get baseUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.154.8.140:8000/api'; //to change wifi
    }
    return 'http://127.0.0.1:8000/api';
  }

  static String? _authToken;
  static String currentUserName = 'KiraKira User';
  static String currentUserEmail = '';
  static double currentTargetSavings = 500.0;

  static Map<String, String> get _headers => {
    'content-Type': 'application/json',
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

    try {
      if (!isLogin) {
        await http.post(
          Uri.parse('$baseUrl/users/'),
          headers: _headers,
          body: jsonEncode({
            'name': currentUserName,
            'target_savings': currentTargetSavings,
          }),
        );
      } else {
        final res = await http
            .get(Uri.parse('$baseUrl/users/'), headers: _headers)
            .timeout(const Duration(seconds: 2));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          currentUserName = data['name'] ?? currentUserName;
          currentTargetSavings = (data['target_savings'] ?? 500.0).toDouble();
        }
      }
      return true;
    } catch (e) {
      debugPrint('Backend connection note: $e');
      return true;
    }
  }

  // Local fallback lists so UI works even if backend is offline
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

  // --- INCOMES API (Day 65) ---
  static Future<List<Map<String, dynamic>>> getIncomes() async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/incomes/'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (e) {
      debugPrint('Using local incomes fallback: $e');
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
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/incomes/'),
            headers: _headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) return true;
    } catch (e) {
      debugPrint('Offline addIncome fallback: $e');
    }
    _localIncomes.insert(0, {
      'id': 'inc_${DateTime.now().millisecondsSinceEpoch}',
      ...payload,
    });
    return true;
  }

  static Future<void> deleteIncome(String id) async {
    try {
      await http.delete(Uri.parse('$baseUrl/incomes/$id'), headers: _headers);
    } catch (_) {}
    _localIncomes.removeWhere((item) => item['id'] == id);
  }

  // --- EXPENSES API (Day 65) ---
  static Future<List<Map<String, dynamic>>> getExpenses() async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/expenses/'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (e) {
      debugPrint('Using local expenses fallback: $e');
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
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/expenses/'),
        headers: _headers,
        body: jsonEncode(payload),
      );
      if (res.statusCode == 200) return true;
    } catch (e) {
      debugPrint('Offline addExpense fallback: $e');
    }
    _localExpenses.insert(0, {
      'id': 'exp_${DateTime.now().millisecondsSinceEpoch}',
      ...payload,
    });
    return true;
  }

  static Future<void> deleteExpense(String id) async {
    try {
      await http.delete(Uri.parse('$baseUrl/expenses/$id'), headers: _headers);
    } catch (_) {}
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

  // --- LOANS API (Day 66 & 67) ---
  static Future<List<Map<String, dynamic>>> getLoans() async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/loans/'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (e) {
      debugPrint('Using local loans fallback: $e');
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
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/loans/'),
        headers: _headers,
        body: jsonEncode(payload),
      );
      if (res.statusCode == 200) return true;
    } catch (e) {
      debugPrint('Offline addLoan fallback: $e');
    }
    _localLoans.add({
      'id': 'loan_${DateTime.now().millisecondsSinceEpoch}',
      ...payload,
    });
    return true;
  }

  static Future<void> deleteLoan(String id) async {
    try {
      await http.delete(Uri.parse('$baseUrl/loans/$id'), headers: _headers);
    } catch (_) {}
    _localLoans.removeWhere((item) => item['id'] == id);
  }

  // --- AI OPTIMIZATION & ML API (Week 11: Day 73 & 74) ---
  static Future<Map<String, dynamic>> runAiOptimization({
    required double surplusCash,
    required String strategy,
    required List<Map<String, dynamic>> loans,
  }) async {
    final safeSurplus = surplusCash > 0 ? surplusCash : 300.0;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/ai/optimize_allocation'),
        headers: _headers,
        body: jsonEncode({'surplus_cash': safeSurplus, 'strategy': strategy}),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['allocation_plan'] != null) {
          return Map<String, dynamic>.from(data);
        }
      }
    } catch (e) {
      debugPrint('Using local AI optimization engine fallback: $e');
    }

    // Local deterministic fallback matching backend LP / Snowball math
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
