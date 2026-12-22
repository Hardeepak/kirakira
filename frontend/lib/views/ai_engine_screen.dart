import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_colors.dart';
import '../core/app_state.dart';
import '../services/api_service.dart';

class AiEngineScreen extends StatefulWidget {
  const AiEngineScreen({super.key});

  @override
  State<AiEngineScreen> createState() => _AiEngineScreenState();
}

class _AiEngineScreenState extends State<AiEngineScreen> {
  bool _isLoading = true;
  bool _showWealthTip = false;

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

  Future<void> _loadAndOptimize({double? customSaving}) async {
    if (customSaving == null) {
      setState(() => _isLoading = true);
    }

    final incomes = await ApiService.getIncomes();
    final expenses = await ApiService.getExpenses();
    final loans = await ApiService.getLoans();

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

    if (!mounted) return;
    final strategy = context.read<AppStateNotifier>().preferredModel;

    final res = await ApiService.runAiOptimization(
      availableBalance: balance,
      strategy: strategy,
      loans: loans,
      savingAllocation: customSaving,
    );

    if (!mounted) return;
    setState(() {
      _loans = loans;
      _availableBalance = balance;
      _postMinSurplus = (res['post_min_surplus'] as num? ?? 0).toDouble();
      _defaultSaving = (res['default_saving_allocation'] as num? ?? 0).toDouble();
      _currentSaving = (res['saving_allocation'] as num? ?? 0).toDouble();
      _aiResult = res;
      _isLoading = false;
    });
  }

  Future<void> _recalculateLocallyForSlider(double newSaving) async {
    final strategy = context.read<AppStateNotifier>().preferredModel;
    final res = await ApiService.runAiOptimization(
      availableBalance: _availableBalance,
      strategy: strategy,
      loans: _loans,
      savingAllocation: newSaving,
    );
    if (!mounted) return;
    setState(() {
      _currentSaving = (res['saving_allocation'] as num? ?? newSaving).toDouble();
      _aiResult = res;
    });
  }

  void _openExecuteConfirmation() {
    final breakdown =
        (_aiResult['loan_breakdown'] as List<dynamic>? ?? [])
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
    final totalLoan = (_aiResult['total_loan_allocation'] as num? ?? 0).toDouble();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Confirm Smart Allocation',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...breakdown.map(
              (b) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        b['loan_type'].toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      'RM ${(b['allocated_amount'] as num).toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Saving Allocation',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                Text(
                  'RM ${_currentSaving.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ],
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
              context.read<AppStateNotifier>().clearAiPlanNeedsReview();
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
            const Text(
              'Smart Allocation Executed',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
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
    final wealthMsg =
        (_aiResult['ai_wealth_suggestion']?['message'] ?? '').toString();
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
              // TOP CURVED HERO HEADER + BOX 1 (AVAILABLE BALANCE — CLEAN)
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
                        Icon(Icons.auto_awesome, color: Colors.white, size: 14),
                        SizedBox(width: 6),
                        Text(
                          'AI ENGINE',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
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
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 14),

                    // Box 1: Clean Available Balance Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Available Balance',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'RM ${_availableBalance.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // BOX 2: LOAN ALLOCATION (MANDATORY MIN FLOOR + LP/SNOWBALL)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Loan Allocation',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(context),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Total: RM ${totalLoanAlloc.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (breakdown.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'No active loans yet. Add a loan in the Loans tab.',
                            style: TextStyle(
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        ),
                      ),

                    ...breakdown.map((loan) {
                      final rate = (loan['interest_rate'] as num).toDouble();
                      final minPay = (loan['minimum_payment'] as num).toDouble();
                      final alloc = (loan['allocated_amount'] as num).toDouble();
                      final accent = _loanAccent(rate);
                      final ratio = _availableBalance > 0
                          ? (alloc / _availableBalance).clamp(0.0, 1.0)
                          : 0.0;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      rate >= 10
                                          ? Icons.credit_card
                                          : Icons.account_balance,
                                      color: accent,
                                      size: 19,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${loan['loan_type']} (${rate.toStringAsFixed(1)}% APR)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary(context),
                                          ),
                                        ),
                                        Text(
                                          'Min: RM ${minPay.toStringAsFixed(0)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color:
                                                AppColors.textSecondary(context),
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
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 7,
                                  backgroundColor: accent.withValues(alpha: 0.14),
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(accent),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: 8),

                    // BOX 3: SAVING ALLOCATION (SLIDER + RESET ICON + COLLAPSIBLE AI SUGGESTION)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF132A2A)
                            : const Color(0xFFF0FDF9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF115E59)
                              : const Color(0xFF99F6E4),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.account_balance_wallet_outlined,
                                  color: AppColors.primary,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Saving Allocation',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary(context),
                                      ),
                                    ),
                                    Text(
                                      '$savePct% of surplus',
                                      style: const TextStyle(
                                        fontSize: 12,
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
                            ],
                          ),
                          const SizedBox(height: 8),

                          Slider(
                            value: sliderVal,
                            min: 0,
                            max: maxSlider,
                            activeColor: AppColors.primary,
                            onChanged: _postMinSurplus > 0
                                ? (val) => _recalculateLocallyForSlider(val)
                                : null,
                          ),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'RM 0',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Reset Default',
                                icon: const Icon(
                                  Icons.refresh,
                                  size: 19,
                                  color: AppColors.primary,
                                ),
                                onPressed: () =>
                                    _recalculateLocallyForSlider(_defaultSaving),
                              ),
                              Text(
                                'RM ${maxSlider.toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Collapsible AI Saving & Investment Suggestion Button
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.card(context),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Column(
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
                                      12,
                                      0,
                                      12,
                                      12,
                                    ),
                                    child: Text(
                                      wealthMsg,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        height: 1.4,
                                        color: AppColors.textSecondary(context),
                                      ),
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
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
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

                    // EXECUTE ALLOCATION BUTTON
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

        // TnG-STYLE ON-PAGE SPOTLIGHT GUIDE (STEP 2: AI ENGINE)
        if (appState.showCoachMarks && appState.coachStep == 2)
          Positioned.fill(
            child: Container(
              color: const Color(0xAA0F172A),
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.card(context),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.primaryLight, width: 2),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'AI Engine Guide • 3/3',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: appState.dismissCoachTour,
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Balance Saving vs. Debt',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Every loan meets its monthly minimum first. Drag the Saving slider to attack debt faster, tap AI Suggestion for wealth tips, then tap Execute Allocation!',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: appState.dismissCoachTour,
                        child: const Text('Got It! ✓'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
