import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_colors.dart';
import '../core/app_state.dart';
import '../services/api_service.dart';

class TrackerScreen extends StatefulWidget {
  final VoidCallback? onOpenAiPlan;

  const TrackerScreen({super.key, this.onOpenAiPlan});

  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen> {
  List<Map<String, dynamic>> _incomes = [];
  List<Map<String, dynamic>> _expenses = [];
  List<Map<String, dynamic>> _loans = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final incomes = await ApiService.getIncomes();
    final expenses = await ApiService.getExpenses();
    final loans = await ApiService.getLoans();
    if (!mounted) return;
    setState(() {
      _incomes = incomes;
      _expenses = expenses;
      _loans = loans;
      _isLoading = false;
    });
  }

  double get _totalIncome => _incomes.fold(
        0.0,
        (s, i) =>
            s +
            ApiService.toMonthlyAmount(
              (i['amount'] as num).toDouble(),
              i['is_recurring'] == true,
              (i['frequency'] ?? 'monthly').toString(),
            ),
      );

  double get _totalExpense => _expenses.fold(
        0.0,
        (s, e) =>
            s +
            ApiService.toMonthlyAmount(
              (e['amount'] as num).toDouble(),
              e['is_recurring'] == true,
              (e['frequency'] ?? 'monthly').toString(),
            ),
      );

  double get _totalMinDebt => _loans.fold(
        0.0,
        (s, l) => s + (l['minimum_payment'] as num? ?? 0).toDouble(),
      );

  double get _debtPayAmount {
    if (ApiService.lastExecutedDebtPay != null) {
      return ApiService.lastExecutedDebtPay!;
    }
    final available = (_totalIncome - _totalExpense).clamp(0.0, double.infinity);
    final postMin = (available - _totalMinDebt).clamp(0.0, double.infinity);
    return (available - (postMin * 0.25)).clamp(0.0, available);
  }

  double get _savingAmount {
    if (ApiService.lastExecutedSaving != null) {
      return ApiService.lastExecutedSaving!;
    }
    final available = (_totalIncome - _totalExpense).clamp(0.0, double.infinity);
    final postMin = (available - _totalMinDebt).clamp(0.0, double.infinity);
    return postMin * 0.25;
  }

  void _notifyBudgetChanged(String reason) {
    if (!mounted) return;
    context.read<AppStateNotifier>().markAiPlanNeedsReview(reason);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Budget updated — New AI plan ready'),
          behavior: SnackBarBehavior.floating,
          action: widget.onOpenAiPlan == null
              ? null
              : SnackBarAction(
                  label: 'View Plan',
                  textColor: AppColors.secondary,
                  onPressed: () => widget.onOpenAiPlan?.call(),
                ),
        ),
      );
  }

  void _showTransactionModal({Map<String, dynamic>? existing, bool? defaultExpense}) {
    final bool isEdit = existing != null;
    bool isExpense = defaultExpense ?? true;
    bool isRecurring = existing?['is_recurring'] == true;
    String frequency = (existing?['frequency'] ?? 'monthly').toString();

    final titleController = TextEditingController(
      text: isEdit
          ? (isExpense
              ? (existing['category'] ?? '').toString()
              : (existing['source'] ?? '').toString())
          : '',
    );
    final amountController = TextEditingController(
      text: isEdit ? (existing['amount'] as num).toStringAsFixed(2) : '',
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
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 22,
                right: 22,
                top: 22,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEdit ? 'Edit Transaction' : 'Add Transaction',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Segmented Switch: Expense | Income
                    if (!isEdit) ...[
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('Expense')),
                          ButtonSegment(value: false, label: Text('Income')),
                        ],
                        selected: {isExpense},
                        onSelectionChanged: (v) =>
                            setModalState(() => isExpense = v.first),
                      ),
                      const SizedBox(height: 14),
                    ],

                    TextFormField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText:
                            isExpense ? 'Expense Category' : 'Income Source',
                        hintText: isExpense
                            ? 'e.g. Food & Dining, Grab, Rent'
                            : 'e.g. Salary, Freelance',
                      ),
                      validator: (v) => (v == null || v.trim().length < 2)
                          ? 'Enter at least 2 characters'
                          : null,
                    ),
                    const SizedBox(height: 12),

                    TextFormField(
                      controller: amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Amount (RM)',
                        hintText: '120.00',
                      ),
                      validator: (v) {
                        final amt = double.tryParse(v ?? '');
                        return (amt == null || amt <= 0)
                            ? 'Enter valid RM > 0'
                            : null;
                      },
                    ),
                    const SizedBox(height: 8),

                    // Recurring On/Off Toggle
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Recurring',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      activeThumbColor: AppColors.primary,
                      value: isRecurring,
                      onChanged: (v) => setModalState(() => isRecurring = v),
                    ),

                    // Monthly | Weekly | Daily selector when Recurring is ON
                    if (isRecurring) ...[
                      const SizedBox(height: 4),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'monthly', label: Text('Monthly')),
                          ButtonSegment(value: 'weekly', label: Text('Weekly')),
                          ButtonSegment(value: 'daily', label: Text('Daily')),
                        ],
                        selected: {frequency},
                        onSelectionChanged: (v) =>
                            setModalState(() => frequency = v.first),
                      ),
                      const SizedBox(height: 12),
                    ],

                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: () async {
                        if (formKey.currentState!.validate()) {
                          final today =
                              DateTime.now().toIso8601String().split('T').first;
                          final amt = double.parse(amountController.text);
                          final label = titleController.text.trim();
                          final freq = isRecurring ? frequency : 'monthly';

                          if (isEdit) {
                            final id = existing['id'].toString();
                            final date = (existing['date'] ?? today).toString();
                            if (isExpense) {
                              await ApiService.updateExpense(
                                id: id,
                                category: label,
                                amount: amt,
                                date: date,
                                isRecurring: isRecurring,
                                frequency: freq,
                              );
                            } else {
                              await ApiService.updateIncome(
                                id: id,
                                source: label,
                                amount: amt,
                                date: date,
                                isRecurring: isRecurring,
                                frequency: freq,
                              );
                            }
                          } else {
                            if (isExpense) {
                              await ApiService.addExpense(
                                category: label,
                                amount: amt,
                                date: today,
                                isRecurring: isRecurring,
                                frequency: freq,
                              );
                            } else {
                              await ApiService.addIncome(
                                source: label,
                                amount: amt,
                                date: today,
                                isRecurring: isRecurring,
                                frequency: freq,
                              );
                            }
                          }

                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          _notifyBudgetChanged('Cash flow updated');
                          _loadData();
                        }
                      },
                      child: Text(
                        isEdit
                            ? (isExpense ? 'Update Expense' : 'Update Income')
                            : (isExpense ? 'Save Expense' : 'Save Income'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _confirmDelete({
    required String title,
    required double amount,
    required VoidCallback onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Delete Transaction?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Are you sure you want to remove "$title" (RM ${amount.toStringAsFixed(2)})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.expenseRed,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              onConfirm();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  String _freqSubtitle(Map<String, dynamic> item) {
    final date = (item['date'] ?? '').toString();
    if (item['is_recurring'] != true) return date;
    final f = (item['frequency'] ?? 'monthly').toString();
    final cap = f.isEmpty ? 'Monthly' : '${f[0].toUpperCase()}${f.substring(1)}';
    return '$date • $cap';
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateNotifier>();

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _loadData,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            children: [
              // Header with circular '+' icon button (no text)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Tracker',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  InkWell(
                    onTap: () => _showTransactionModal(),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primaryLight, AppColors.primary],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add, color: Colors.white, size: 22),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // BOX 1: 3-COLOR CIRCULAR ALLOCATION RING (Red=Expenses, Blue=Debt Pay, Green=Saving)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      SizedBox(
                        width: 170,
                        height: 170,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size(170, 170),
                              painter: _TriColorRingPainter(
                                expenses: _totalExpense,
                                debtPay: _debtPayAmount,
                                saving: _savingAmount,
                                trackColor: AppColors.border(context),
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Saving',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'RM ${_savingAmount.toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary(context),
                                  ),
                                ),
                                Text(
                                  'of RM ${_totalIncome.toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Divider(height: 1, color: AppColors.border(context)),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _buildRingStat(
                              color: AppColors.expenseRed,
                              label: 'Expenses',
                              value: 'RM ${_totalExpense.toStringAsFixed(0)}',
                            ),
                          ),
                          Expanded(
                            child: _buildRingStat(
                              color: AppColors.debtBlue,
                              label: 'Debt Pay',
                              value: 'RM ${_debtPayAmount.toStringAsFixed(0)}',
                            ),
                          ),
                          Expanded(
                            child: _buildRingStat(
                              color: AppColors.savingGreen,
                              label: 'Saving',
                              value: 'RM ${_savingAmount.toStringAsFixed(0)}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // INCOME STREAMS
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Income Streams',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    '${_incomes.length} items',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_incomes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No income streams yet. Tap + to add.',
                    style: TextStyle(color: AppColors.textSecondary(context)),
                  ),
                ),
              ..._incomes.map((inc) => _buildTxTile(inc, isExpense: false)),

              const SizedBox(height: 20),

              // EXPENSE TRANSACTIONS
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Expense Transactions',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  Text(
                    '${_expenses.length} items',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_expenses.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No expenses yet. Tap + to add.',
                    style: TextStyle(color: AppColors.textSecondary(context)),
                  ),
                ),
              ..._expenses.map((exp) => _buildTxTile(exp, isExpense: true)),
            ],
          ),
        ),

        // TnG-STYLE ON-PAGE SPOTLIGHT GUIDE (STEP 1: TRACKER)
        if (appState.showCoachMarks && appState.coachStep == 1)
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
                            'Tracker Guide • 2/3',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: appState.dismissCoachTour,
                          child: const Text('Skip'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Add, Recurring & Quick Edit',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tap + at the top right to add Income or Expenses with Monthly/Weekly/Daily recurring options, or tap + beside any item to adjust it!',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        onPressed: appState.nextCoachStep,
                        child: const Text('Next: AI Engine ›'),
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

  Widget _buildRingStat({
    required Color color,
    required String label,
    required String value,
  }) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary(context),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTxTile(Map<String, dynamic> item, {required bool isExpense}) {
    final title = isExpense
        ? (item['category'] ?? 'Expense').toString()
        : (item['source'] ?? 'Income').toString();
    final amt = (item['amount'] as num).toDouble();
    final accent = isExpense ? AppColors.expenseRed : AppColors.primary;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isExpense ? Icons.trending_down : Icons.trending_up,
                color: accent,
                size: 19,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _freqSubtitle(item),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${isExpense ? '-' : '+'} RM ${amt.toStringAsFixed(0)}',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
            // '+' Edit button right beside Trash icon
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Edit',
              icon: Icon(
                Icons.add,
                size: 19,
                color: AppColors.textSecondary(context),
              ),
              onPressed: () => _showTransactionModal(
                existing: item,
                defaultExpense: isExpense,
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: 'Delete',
              icon: Icon(
                Icons.delete_outline,
                size: 19,
                color: AppColors.textSecondary(context),
              ),
              onPressed: () {
                _confirmDelete(
                  title: title,
                  amount: amt,
                  onConfirm: () async {
                    final id = item['id'].toString();
                    if (isExpense) {
                      await ApiService.deleteExpense(id);
                    } else {
                      await ApiService.deleteIncome(id);
                    }
                    _notifyBudgetChanged('Cash flow updated');
                    _loadData();
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TriColorRingPainter extends CustomPainter {
  final double expenses;
  final double debtPay;
  final double saving;
  final Color trackColor;

  _TriColorRingPainter({
    required this.expenses,
    required this.debtPay,
    required this.saving,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 12;
    const strokeW = 14.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawCircle(center, radius, trackPaint);

    final total = expenses + debtPay + saving;
    if (total <= 0) return;

    const gap = 0.08;
    double startAngle = -math.pi / 2;

    void drawSeg(double val, Color color) {
      if (val <= 0) return;
      final sweep = (val / total) * (2 * math.pi) - gap;
      if (sweep <= 0.02) return;
      final p = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, sweep, false, p);
      startAngle += sweep + gap;
    }

    drawSeg(expenses, AppColors.expenseRed);
    drawSeg(debtPay, AppColors.debtBlue);
    drawSeg(saving, AppColors.savingGreen);
  }

  @override
  bool shouldRepaint(covariant _TriColorRingPainter oldDelegate) => true;
}
