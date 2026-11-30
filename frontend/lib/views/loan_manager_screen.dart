import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../services/api_service.dart';

class LoanManagerScreen extends StatefulWidget {
  const LoanManagerScreen({super.key});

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

  double get _totalMonthlyMinimum => _loans.fold(
    0.0,
    (sum, item) => sum + (item['minimum_payment'] as num).toDouble(),
  );

  Color _rateColor(double rate) {
    if (rate >= 10.0) return AppColors.debtRed;
    if (rate >= 3.0) return AppColors.warningOrange;
    return AppColors.surplusGreen;
  }

  void _showAddLoanModal() {
    final typeController = TextEditingController(text: 'PTPTN Study Loan');
    final principalController = TextEditingController();
    final rateController = TextEditingController(text: '1.0');
    final minPayController = TextEditingController();
    final monthsController = TextEditingController(text: '120');
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Add New Loan Profile',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('PTPTN (1%)'),
                        onPressed: () {
                          typeController.text = 'PTPTN Study Loan';
                          rateController.text = '1.0';
                        },
                      ),
                      ActionChip(
                        label: const Text('Car Loan (3.5%)'),
                        onPressed: () {
                          typeController.text = 'Car Hire Purchase';
                          rateController.text = '3.5';
                        },
                      ),
                      ActionChip(
                        label: const Text('Credit Card (18%)'),
                        onPressed: () {
                          typeController.text = 'Credit Card';
                          rateController.text = '18.0';
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: typeController,
                    decoration: const InputDecoration(
                      labelText: 'Loan Name / Type',
                      prefixIcon: Icon(Icons.account_balance_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Enter loan type'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: principalController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Balance Owed (RM)',
                            hintText: '15000',
                          ),
                          validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                              ? 'Valid RM > 0'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: rateController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Interest APR (%)',
                            hintText: '3.5',
                          ),
                          validator: (v) => (double.tryParse(v ?? '') ?? -1) < 0
                              ? 'Valid % >= 0'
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
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min Monthly (RM)',
                            hintText: '200',
                          ),
                          validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                              ? 'Valid RM > 0'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: monthsController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Months Left',
                            hintText: '60',
                          ),
                          validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0
                              ? 'Valid > 0'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () async {
                      if (formKey.currentState!.validate()) {
                        await ApiService.addLoan(
                          loanType: typeController.text.trim(),
                          principalAmount: double.parse(
                            principalController.text,
                          ),
                          interestRate: double.parse(rateController.text),
                          minimumPayment: double.parse(minPayController.text),
                          remainingMonths: int.parse(monthsController.text),
                        );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        _loadLoans();
                      }
                    },
                    child: const Text('Save Loan Profile'),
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
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _showAddLoanModal,
        icon: const Icon(Icons.add),
        label: const Text('Add Loan'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadLoans,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // 1. Total Debt Overview Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Text(
                            'Total Active Debt Portfolio',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'RM ${_totalDebt.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const Divider(
                            height: 28,
                            color: AppColors.surfaceLight,
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Column(
                                children: [
                                  const Text(
                                    'Active Accounts',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${_loans.length} Loans',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                children: [
                                  const Text(
                                    'Required Monthly Minimum',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'RM ${_totalMonthlyMinimum.toStringAsFixed(2)} / mo',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.warningOrange,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  const Text(
                    'Your Active Loans',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  if (_loans.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Text(
                        'No active loans! Tap + Add Loan to add a debt profile.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ),

                  // 2. Loan Cards List
                  ..._loans.map((loan) {
                    final rate = (loan['interest_rate'] as num).toDouble();
                    final principal = (loan['principal_amount'] as num)
                        .toDouble();
                    final minPay = (loan['minimum_payment'] as num).toDouble();
                    final months = loan['remaining_months'] ?? 0;
                    final badgeColor = _rateColor(rate);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    loan['loan_type'] ?? 'Loan',
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: badgeColor),
                                  ),
                                  child: Text(
                                    '${rate.toStringAsFixed(1)}% APR',
                                    style: TextStyle(
                                      color: badgeColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: AppColors.textMuted,
                                    size: 20,
                                  ),
                                  onPressed: () async {
                                    await ApiService.deleteLoan(
                                      loan['id'].toString(),
                                    );
                                    _loadLoans();
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Principal Balance',
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      'RM ${principal.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'Min: RM ${minPay.toStringAsFixed(0)} / mo',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '$months months remaining',
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }
}
