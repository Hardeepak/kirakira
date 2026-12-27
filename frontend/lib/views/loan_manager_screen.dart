import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_colors.dart';
import '../core/app_state.dart';
import '../services/api_service.dart';
import '../widgets/coach_guide_overlay.dart';

class LoanManagerScreen extends StatefulWidget {
  final VoidCallback? onOpenAiPlan;

  const LoanManagerScreen({super.key, this.onOpenAiPlan});

  @override
  State<LoanManagerScreen> createState() => _LoanManagerScreenState();
}

class _LoanManagerScreenState extends State<LoanManagerScreen> {
  List<Map<String, dynamic>> _loans = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLoans();
  }

  Future<void> _loadLoans() async {
    setState(() => _isLoading = true);
    final loans = await ApiService.getLoans();
    if (!mounted) return;
    setState(() {
      _loans = loans;
      _isLoading = false;
    });
  }

  double get _totalDebt => _loans.fold(
        0.0,
        (sum, item) => sum + (item['principal_amount'] as num).toDouble(),
      );

  double get _totalBalanceToPay => _loans.fold(
        0.0,
        (sum, item) =>
            sum +
            ApiService.computeTotalPayable(
              principal: (item['principal_amount'] as num).toDouble(),
              apr: (item['interest_rate'] as num).toDouble(),
              months: (item['remaining_months'] ?? 0) as int,
            ),
      );

  double get _totalMonthlyMinimum => _loans.fold(
        0.0,
        (sum, item) => sum + (item['minimum_payment'] as num? ?? 0).toDouble(),
      );

  Color _rateColor(double rate) {
    if (rate >= 10.0) return AppColors.expenseRed;
    if (rate >= 3.0) return AppColors.warningOrange;
    return AppColors.savingGreen;
  }

  void _notifyLoansChanged() {
    if (!mounted) return;
    context.read<AppStateNotifier>().markAiPlanNeedsReview('Loans updated');
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Loans updated — New AI plan ready'),
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
        action: widget.onOpenAiPlan == null
            ? null
            : SnackBarAction(
                label: 'View Plan',
                textColor: AppColors.secondary,
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  widget.onOpenAiPlan?.call();
                },
              ),
      ),
    );
    // Explicit 5-second auto-dismiss failsafe for Android SnackBars with actions
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) messenger.hideCurrentSnackBar();
    });
  }

  Future<void> _confirmDeleteLoan(Map<String, dynamic> loan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Loan?',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary(context),
          ),
        ),
        content: Text(
          'Remove "${loan['loan_type'] ?? 'Loan'}" (RM ${(loan['principal_amount'] as num).toDouble().toStringAsFixed(0)}) from your active debt portfolio?',
          style: TextStyle(color: AppColors.textSecondary(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.expenseRed,
              foregroundColor: Colors.white,
              minimumSize: const Size(96, 40),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ApiService.deleteLoan(loan['id'].toString());
      _notifyLoansChanged();
      _loadLoans();
    }
  }

  void _showLoanModal({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final typeController = TextEditingController(
      text: isEdit ? (existing['loan_type'] ?? '').toString() : 'PTPTN Study Loan',
    );
    final principalController = TextEditingController(
      text: isEdit ? (existing['principal_amount'] as num).toString() : '',
    );
    final rateController = TextEditingController(
      text: isEdit ? (existing['interest_rate'] as num).toString() : '1.0',
    );
    final minPayController = TextEditingController(
      text: isEdit ? (existing['minimum_payment'] as num? ?? 0).toString() : '',
    );
    final monthsController = TextEditingController(
      text: isEdit ? (existing['remaining_months'] ?? 60).toString() : '120',
    );
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border(ctx),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isEdit ? 'Edit Loan Profile' : 'Add Loan Profile',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(ctx),
                    ),
                  ),
                  if (!isEdit) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          label: const Text('PTPTN (1%)'),
                          onPressed: () {
                            typeController.text = 'PTPTN Study Loan';
                            rateController.text = '1.0';
                            monthsController.text = '120';
                          },
                        ),
                        ActionChip(
                          label: const Text('Car Loan (3.5%)'),
                          onPressed: () {
                            typeController.text = 'Car Hire Purchase';
                            rateController.text = '3.5';
                            monthsController.text = '60';
                          },
                        ),
                        ActionChip(
                          label: const Text('Credit Card (18%)'),
                          onPressed: () {
                            typeController.text = 'Credit Card Balance';
                            rateController.text = '18.0';
                            monthsController.text = '24';
                          },
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: typeController,
                    decoration: const InputDecoration(
                      labelText: 'Loan Name / Type',
                      prefixIcon: Icon(Icons.account_balance_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Enter loan name'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: principalController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Balance (RM)',
                            hintText: '15000',
                          ),
                          validator: (v) =>
                              (double.tryParse(v ?? '') ?? 0) <= 0
                                  ? 'RM > 0'
                                  : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: rateController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'APR (%)',
                            hintText: '3.5',
                          ),
                          validator: (v) =>
                              (double.tryParse(v ?? '') ?? -1) < 0
                                  ? '% >= 0'
                                  : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: minPayController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Min / mth (RM)',
                            hintText: '200',
                          ),
                          validator: (v) =>
                              (double.tryParse(v ?? '') ?? 0) <= 0
                                  ? 'RM > 0'
                                  : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: monthsController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Remaining (mth)',
                            hintText: '60',
                          ),
                          validator: (v) =>
                              (int.tryParse(v ?? '') ?? 0) <= 0
                                  ? 'mth > 0'
                                  : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      final loanType = typeController.text.trim();
                      final principal = double.parse(principalController.text);
                      final rate = double.parse(rateController.text);
                      final minPay = double.parse(minPayController.text);
                      final months = int.parse(monthsController.text);

                      if (isEdit) {
                        await ApiService.updateLoan(
                          id: existing['id'].toString(),
                          loanType: loanType,
                          principalAmount: principal,
                          interestRate: rate,
                          minimumPayment: minPay,
                          remainingMonths: months,
                        );
                      } else {
                        await ApiService.addLoan(
                          loanType: loanType,
                          principalAmount: principal,
                          interestRate: rate,
                          minimumPayment: minPay,
                          remainingMonths: months,
                        );
                      }
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      _notifyLoansChanged();
                      _loadLoans();
                    },
                    child: Text(isEdit ? 'Update Loan' : 'Save Loan Profile'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final appState = context.watch<AppStateNotifier>();

    return SafeArea(
      child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                RefreshIndicator(
                  onRefresh: _loadLoans,
                  color: AppColors.primary,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                    children: [
                      // Clean Header ('+' moved to comfortable floating bottom-right)
                      Text(
                        'Loan Manager',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Box 1: Dark Slate-Teal Total Balance to Pay (incl. Interest) Hero Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: AppColors.heroGradient,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.25),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Balance to Pay (incl. Interest)',
                              style: TextStyle(
                                color: Color(0xFFE2E8F0),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'RM ${_totalBalanceToPay.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Principal Balance: RM ${_totalDebt.toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: Color(0xFF99F6E4),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Active Accounts',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${_loans.length} Loans',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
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
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Monthly Minimum',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        'RM ${_totalMonthlyMinimum.toStringAsFixed(0)} / mth',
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
                  const SizedBox(height: 22),

                  Text(
                    'Active Loan Accounts',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 10),

                  if (_loans.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border(context)),
                      ),
                      child: Text(
                        'No active loans yet. Tap + above to add a loan profile.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary(context)),
                      ),
                    ),

                  ..._loans.map((loan) {
                    final rate = (loan['interest_rate'] as num).toDouble();
                    final principal =
                        (loan['principal_amount'] as num).toDouble();
                    final minPay =
                        (loan['minimum_payment'] as num? ?? 0).toDouble();
                    final months = (loan['remaining_months'] ?? 0) as int;
                    final balanceToPay = ApiService.computeTotalPayable(
                      principal: principal,
                      apr: rate,
                      months: months,
                    );
                    final badgeColor = _rateColor(rate);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border(context)),
                        boxShadow: isDark
                            ? []
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  (loan['loan_type'] ?? 'Loan').toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary(context),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${rate.toStringAsFixed(1)}% APR',
                                  style: TextStyle(
                                    color: badgeColor,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              // '+' Edit icon beside Trash icon
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _showLoanModal(existing: loan),
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.add_circle_outline,
                                    size: 19,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _confirmDeleteLoan(loan),
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    Icons.delete_outline,
                                    size: 19,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Balance to Pay',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary(context),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        'RM ${balanceToPay.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary(context),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Principal: RM ${principal.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Min: RM ${minPay.toStringAsFixed(0)} / mth',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary(context),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$months mth left',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary(context),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),

            // Floating Bottom-Right '+' Button (Comfortable thumb reach above bottom bar)
            Positioned(
              right: 18,
              bottom: 36,
              child: GestureDetector(
                onTap: () => _showLoanModal(),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppColors.heroGradient,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.38),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.add, color: Colors.white, size: 26),
                ),
              ),
            ),

            // TnG-STYLE ON-PAGE SPOTLIGHT GUIDE (STEP 1: LOANS — POINTS AT FLOATING '+')
            if (appState.showCoachMarks && appState.coachStep == 1)
              CoachGuideOverlay(
                stepIndex: 1,
                title: 'Add Your Loans',
                description:
                    'Tap + below to add PTPTN, car loans, or credit cards so AI can plan your payoff.',
                actionLabel: 'Next ›',
                anchor: CoachAnchor.bottomRightFab,
                onSkip: appState.dismissCoachTour,
                onNext: appState.nextCoachStep,
              ),
          ],
        ),
    );
  }
}
