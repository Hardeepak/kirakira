import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_colors.dart';
import '../core/app_state.dart';
import '../services/api_service.dart';
import '../widgets/coach_guide_overlay.dart';

class AiEngineScreen extends StatefulWidget {
  final VoidCallback? onOpenTracker;

  const AiEngineScreen({super.key, this.onOpenTracker});

  @override
  State<AiEngineScreen> createState() => _AiEngineScreenState();
}

class _AiEngineScreenState extends State<AiEngineScreen> {
  bool _isLoading = true;
  bool _hasIncomeAndExpenses = false;
  bool _showWealthTip = false;
  bool _isHighRisk = false;
  int _syncSeq = 0;

  List<Map<String, dynamic>> _loans = [];
  double _availableBalance = 0;
  double _postMinSurplus = 0;
  double _defaultSaving = 0;
  double _currentSaving = 0;
  Map<String, dynamic> _aiResult = {};

  @override
  void initState() {
    super.initState();
    _loadAndOptimize();
  }

  String _monthYearLabel() {
    const names = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final now = DateTime.now();
    return '${names[now.month - 1]} ${now.year}';
  }

  Future<void> _loadAndOptimize({double? customSaving}) async {
    if (customSaving == null) {
      setState(() => _isLoading = true);
    }

    final incomes = await ApiService.getIncomes();
    final expenses = await ApiService.getExpenses();
    final loans = await ApiService.getLoans();

    if (!mounted) return;

    // Guard: AI Engine does NOT compute/update without both income AND expenses!
    if (incomes.isEmpty || expenses.isEmpty) {
      setState(() {
        _hasIncomeAndExpenses = false;
        _loans = loans;
        _availableBalance = 0;
        _postMinSurplus = 0;
        _defaultSaving = 0;
        _currentSaving = 0;
        _aiResult = {};
        _isLoading = false;
      });
      return;
    }

    final inc = incomes.fold(
      0.0,
      (s, i) =>
          s +
          ApiService.toMonthlyAmount(
            (i['amount'] as num).toDouble(),
            i['is_recurring'] == true,
            (i['frequency'] ?? 'monthly').toString(),
          ),
    );
    final exp = expenses.fold(
      0.0,
      (s, e) =>
          s +
          ApiService.toMonthlyAmount(
            (e['amount'] as num).toDouble(),
            e['is_recurring'] == true,
            (e['frequency'] ?? 'monthly').toString(),
          ),
    );
    final balance = (inc - exp).clamp(0.0, double.infinity);

    final strategy = context.read<AppStateNotifier>().preferredModel;

    // Show immediate synchronous preview first while Render backend verifies!
    final instant = ApiService.computeAllocationLocal(
      availableBalance: balance,
      strategy: strategy,
      loans: loans,
      savingAllocation: customSaving,
      isHighRisk: _isHighRisk,
    );

    setState(() {
      _hasIncomeAndExpenses = true;
      _loans = loans;
      _availableBalance = balance;
      _postMinSurplus = (instant['post_min_surplus'] as num? ?? 0).toDouble();
      _defaultSaving =
          (instant['default_saving_allocation'] as num? ?? 0).toDouble();
      _currentSaving = (instant['saving_allocation'] as num? ?? 0).toDouble();
      _aiResult = instant;
      _isLoading = false;
    });

    // Live backend LP + Random Forest ML sync in background
    final seq = ++_syncSeq;
    final res = await ApiService.runAiOptimization(
      availableBalance: balance,
      strategy: strategy,
      loans: loans,
      savingAllocation: customSaving,
    );

    if (!mounted || seq != _syncSeq) return;
    setState(() {
      _isHighRisk = res['ml_high_risk_flag'] == true;
      _postMinSurplus = (res['post_min_surplus'] as num? ?? 0).toDouble();
      _defaultSaving =
          (res['default_saving_allocation'] as num? ?? 0).toDouble();
      _currentSaving = (res['saving_allocation'] as num? ?? 0).toDouble();
      _aiResult = res;
    });
  }

  /// Instant 60fps synchronous calculation during Slider.onChanged (ZERO lag!)
  void _onSliderDrag(double newSaving) {
    final appState = context.read<AppStateNotifier>();
    appState.markAiModifiedBySlider();

    final res = ApiService.computeAllocationLocal(
      availableBalance: _availableBalance,
      strategy: appState.preferredModel,
      loans: _loans,
      savingAllocation: newSaving,
      isHighRisk: _isHighRisk,
    );
    setState(() {
      _currentSaving = (res['saving_allocation'] as num? ?? newSaving).toDouble();
      _aiResult = res;
    });
  }

  /// Single debounced backend sync fired ONCE when finger lifts (Slider.onChangeEnd)
  Future<void> _onSliderCommit(double finalSaving) async {
    final strategy = context.read<AppStateNotifier>().preferredModel;
    final seq = ++_syncSeq;
    final res = await ApiService.runAiOptimization(
      availableBalance: _availableBalance,
      strategy: strategy,
      loans: _loans,
      savingAllocation: finalSaving,
    );
    if (!mounted || seq != _syncSeq) return;
    setState(() {
      _isHighRisk = res['ml_high_risk_flag'] == true;
      _currentSaving = (res['saving_allocation'] as num? ?? finalSaving).toDouble();
      _aiResult = res;
    });
  }

  void _resetToDefaultSaving() {
    _onSliderDrag(_defaultSaving);
    _onSliderCommit(_defaultSaving);
  }

  void _openExecuteConfirmation() {
    final breakdown =
        (_aiResult['loan_breakdown'] as List<dynamic>? ?? [])
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
    final totalLoan =
        (_aiResult['total_loan_allocation'] as num? ?? 0).toDouble();
    final wealth = Map<String, dynamic>.from(
      _aiResult['ai_wealth_suggestion'] ?? {},
    );
    final emergAmt = (wealth['emergency_fund'] as num? ?? 0).toDouble();
    final invAmt = (wealth['investment'] as num? ?? 0).toDouble();
    final emergPct = (wealth['emergency_pct'] as num? ?? 0).toInt();
    final invPct = (wealth['investment_pct'] as num? ?? 0).toInt();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Confirm Smart Allocation',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: AppColors.textPrimary(context),
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Section 1: Debt Allocation
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bg(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Debt Allocation',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        Text(
                          'RM ${totalLoan.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                    Divider(height: 14, color: AppColors.border(context)),
                    if (breakdown.isEmpty)
                      Text(
                        '• No active loans',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary(context),
                        ),
                      ),
                    ...breakdown.map(
                      (b) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '• ${b['loan_type']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'RM ${(b['allocated_amount'] as num).toStringAsFixed(0)}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Section 2: Saving Allocation
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bg(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Saving Allocation',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          'RM ${_currentSaving.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    Divider(height: 14, color: AppColors.border(context)),
                    if (_currentSaving <= 0)
                      Text(
                        '• RM 0 (Full surplus directed to debt)',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary(context),
                        ),
                      )
                    else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '• Emergency Fund ($emergPct%)',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ),
                          Text(
                            'RM ${emergAmt.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.savingGreen,
                            ),
                          ),
                        ],
                      ),
                      if (invAmt > 0) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '• Investment ($invPct%)',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ),
                            Text(
                              'RM ${invAmt.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ApiService.executeAllocation(
                totalDebtPaid: totalLoan,
                savingAllocated: _currentSaving,
                allocationPlan: Map<String, dynamic>.from(
                  _aiResult['allocation_plan'] ?? {},
                ),
              );
              if (!mounted) return;
              context.read<AppStateNotifier>().markAiExecuted();
              _showExecutedSuccessPopup();
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  void _showExecutedSuccessPopup() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.savingGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, color: Colors.white, size: 32),
            ),
            const SizedBox(height: 14),
            Text(
              'Smart Allocation Executed',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your monthly loan & saving plan is set.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _loanAccent(double rate) {
    if (rate >= 10.0) return AppColors.debtRed;
    if (rate >= 3.0) return AppColors.debtBlue;
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final appState = context.watch<AppStateNotifier>();

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final breakdown =
        (_aiResult['loan_breakdown'] as List<dynamic>? ?? [])
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
    final totalLoanAlloc =
        (_aiResult['total_loan_allocation'] as num? ?? 0).toDouble();
    final wealth = Map<String, dynamic>.from(
      _aiResult['ai_wealth_suggestion'] ?? {},
    );
    final wealthSummary = (wealth['summary'] ??
            'Based on your AI risk profile, split your savings:')
        .toString();
    final wealthBullets = (wealth['bullets'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final maxSlider = _postMinSurplus > 0 ? _postMinSurplus : 100.0;
    final sliderVal = _currentSaving.clamp(0.0, maxSlider);
    final savePct = _postMinSurplus > 0
        ? ((_currentSaving / _postMinSurplus) * 100).round()
        : 0;

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: () => _loadAndOptimize(),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              // TOP CURVED DARK SLATE-TEAL HERO HEADER + BOX 1 (AVAILABLE BALANCE + ALLOCATED DEBT & SAVING)
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  MediaQuery.of(context).padding.top + 16,
                  20,
                  24,
                ),
                decoration: const BoxDecoration(
                  gradient: AppColors.heroGradient,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(28),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          color: Color(0xFF99F6E4),
                          size: 14,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'AI ENGINE',
                          style: TextStyle(
                            color: Color(0xFF99F6E4),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Smart Allocation',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'Minimize interest · maximize freedom',
                      style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 12.5),
                    ),
                    const SizedBox(height: 16),

                    // BOX 1: AVAILABLE BALANCE + ALLOCATED DEBT & SAVING
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Available Balance',
                            style: TextStyle(
                              color: Color(0xFFE2E8F0),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'RM ${_availableBalance.toStringAsFixed(0)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Allocated Debt',
                                        style: TextStyle(
                                          color: Color(0xFFCBD5E1),
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'RM ${totalLoanAlloc.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Allocated Saving',
                                        style: TextStyle(
                                          color: Color(0xFFCBD5E1),
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'RM ${_currentSaving.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // GUARD STATE WHEN INCOME OR EXPENSES ARE MISSING
              if (!_hasIncomeAndExpenses)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 28, 18, 40),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.card(context),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border(context)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            gradient: AppColors.heroGradient,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.receipt_long_outlined,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Add Income & Expenses First',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'AI Engine needs both your income and expenses in Tracker before calculating or updating your allocation plan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () => widget.onOpenTracker?.call(),
                            child: const Text('Go to Tracker →'),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // BOX 2: LOAN ALLOCATION WRAPPED IN ITS OWN DISTINCT CARD BOX
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.card(context),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border(context)),
                          boxShadow: isDark
                              ? []
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.03),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 9,
                                      height: 9,
                                      decoration: const BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Loan Allocation',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary(context),
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF134E4A)
                                        : AppColors.mintSoft,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Text(
                                    'Loan Total: RM ${totalLoanAlloc.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: isDark
                                          ? AppColors.secondary
                                          : AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Divider(height: 22, color: AppColors.border(context)),

                            if (breakdown.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  'No active loans yet. Add loans in the Loans tab.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ),
                              ),

                            ...breakdown.map((b) {
                              final rate =
                                  (b['interest_rate'] as num).toDouble();
                              final minPay =
                                  (b['minimum_payment'] as num).toDouble();
                              final alloc =
                                  (b['allocated_amount'] as num).toDouble();
                              final pct = _availableBalance > 0
                                  ? (alloc / _availableBalance).clamp(0.0, 1.0)
                                  : 0.0;
                              final accent = _loanAccent(rate);

                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(13),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.darkBackground
                                      : accent.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: accent.withValues(
                                              alpha: 0.14,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            Icons.account_balance_outlined,
                                            color: accent,
                                            size: 17,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${b['loan_type']} (${rate.toStringAsFixed(1)}% APR)',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.textPrimary(
                                                    context,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Min: RM ${minPay.toStringAsFixed(0)}',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w500,
                                                  color:
                                                      AppColors.textSecondary(
                                                    context,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'RM ${alloc.toStringAsFixed(0)}',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 9),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: pct,
                                        minHeight: 6,
                                        backgroundColor: accent.withValues(
                                          alpha: 0.15,
                                        ),
                                        valueColor: AlwaysStoppedAnimation(
                                          accent,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // BOX 3: SAVING ALLOCATION (RM 0 & MAX ON SIDES OF SLIDER + STRUCTURED ML SUGGESTION)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0D2E2C)
                              : const Color(0xFFF0FDF9),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF115E59)
                                : const Color(0xFF5EEAD4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.savings_outlined,
                                    color: AppColors.primary,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Saving Allocation',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary(context),
                                        ),
                                      ),
                                      Text(
                                        '$savePct% of surplus',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  'RM ${_currentSaving.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Reset to AI default',
                                  icon: const Icon(
                                    Icons.refresh,
                                    size: 19,
                                    color: AppColors.primary,
                                  ),
                                  onPressed: _resetToDefaultSaving,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // RM 0 (left) & RM max (right) directly on the sides of the 60fps slider!
                            Row(
                              children: [
                                Text(
                                  'RM 0',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ),
                                Expanded(
                                  child: Slider(
                                    value: sliderVal,
                                    min: 0,
                                    max: maxSlider,
                                    activeColor: AppColors.primary,
                                    onChanged: _postMinSurplus > 0
                                        ? _onSliderDrag
                                        : null,
                                    onChangeEnd: _postMinSurplus > 0
                                        ? _onSliderCommit
                                        : null,
                                  ),
                                ),
                                Text(
                                  'RM ${maxSlider.toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            // Collapsible Structured AI Saving & Investment Suggestion (ML-Driven)
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.card(context),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.30,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => setState(
                                      () => _showWealthTip = !_showWealthTip,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 11,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.auto_awesome,
                                            size: 16,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          const Expanded(
                                            child: Text(
                                              'AI Saving & Investment Suggestion',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                          ),
                                          Icon(
                                            _showWealthTip
                                                ? Icons.keyboard_arrow_up
                                                : Icons.keyboard_arrow_down,
                                            size: 18,
                                            color: AppColors.primary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (_showWealthTip)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        14,
                                        0,
                                        14,
                                        14,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Divider(
                                            height: 12,
                                            color: AppColors.border(context),
                                          ),
                                          Text(
                                            wealthSummary,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary(
                                                context,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          ...wealthBullets.map((b) {
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 6,
                                                left: 4,
                                              ),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  const Text(
                                                    '• ',
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                  Expanded(
                                                    child: RichText(
                                                      text: TextSpan(
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          height: 1.35,
                                                          color: AppColors
                                                              .textSecondary(
                                                            context,
                                                          ),
                                                        ),
                                                        children: [
                                                          TextSpan(
                                                            text:
                                                                '${b['label']} ',
                                                            style: TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              color: AppColors
                                                                  .textPrimary(
                                                                context,
                                                              ),
                                                            ),
                                                          ),
                                                          TextSpan(
                                                            text:
                                                                '— ${b['detail']}',
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      if (appState.aiNeedsReview) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFFF59E0B).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFF59E0B)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.auto_awesome,
                                size: 16,
                                color: Color(0xFFD97706),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${appState.aiUpdateReason.isEmpty ? "Budget updated" : appState.aiUpdateReason} — tap Execute to lock in your new plan.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // SINGLE-EXECUTE PROTECTION: HIDE EXECUTE BUTTON AFTER EXECUTION
                      if (appState.aiExecutedThisMonth)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF064E3B)
                                : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppColors.savingGreen.withValues(
                                alpha: 0.5,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.check_circle_outline,
                                color: AppColors.savingGreen,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Allocation Executed for ${_monthYearLabel()}',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? const Color(0xFF6EE7B7)
                                      : AppColors.primaryDark,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ElevatedButton(
                          onPressed: _openExecuteConfirmation,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: const Text(
                            'Execute Allocation',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        // TnG-STYLE ON-PAGE SPOTLIGHT GUIDE (STEP 2: AI ENGINE — ANIMATED SLIDER DEMO)
        if (appState.showCoachMarks && appState.coachStep == 2)
          CoachGuideOverlay(
            stepIndex: 2,
            title: 'Slide to Balance',
            description: 'Drag left to clear debt faster, or right to save more.',
            actionLabel: 'Next ›',
            anchor: CoachAnchor.lowerCenterSlider,
            showAnimatedSlider: true,
            onSkip: appState.dismissCoachTour,
            onNext: appState.nextCoachStep,
          ),
      ],
    );
  }
}
