import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../services/api_service.dart';

class CashFlowScreen extends StatefulWidget {
  const CashFlowScreen({super.key});

  @override
  State<CashFlowScreen> createState() => _CashFlowScreenState();
}

class _CashFlowScreenState extends State<CashFlowScreen> {
  List<Map<String, dynamic>> _incomes = [];
  List<Map<String, dynamic>> _expenses = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCashFlowData();
  }

  Future<void> _loadCashFlowData() async {
    setState(() => _isLoading = true);
    final incomes = await ApiService.getIncomes();
    final expenses = await ApiService.getExpenses();
    if (!mounted) return;
    setState(() {
      _incomes = incomes;
      _expenses = expenses;
      _isLoading = false;
    });
  }

  double get _totalIncome => _incomes.fold(
    0.0,
    (sum, item) => sum + (item['amount'] as num).toDouble(),
  );

  double get _totalExpense => _expenses.fold(
    0.0,
    (sum, item) => sum + (item['amount'] as num).toDouble(),
  );

  double get _netSurplus => _totalIncome - _totalExpense;

  void _showAddTransactionModal() {
    bool isExpense = true;
    bool isRecurring = false;
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Add Transaction',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: true,
                          label: Text('Expense'),
                          icon: Icon(Icons.trending_down),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text('Income'),
                          icon: Icon(Icons.trending_up),
                        ),
                      ],
                      selected: {isExpense},
                      onSelectionChanged: (val) {
                        setModalState(() => isExpense = val.first);
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: isExpense
                            ? 'Expense Category'
                            : 'Income Source',
                        hintText: isExpense
                            ? 'e.g. Food & Dining, Grab, Rent'
                            : 'e.g. Salary, Freelance',
                        prefixIcon: const Icon(Icons.category_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().length < 2)
                          ? 'Enter at least 2 characters'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Amount (RM)',
                        hintText: '120.00',
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                      validator: (v) {
                        final amt = double.tryParse(v ?? '');
                        return (amt == null || amt <= 0)
                            ? 'Enter a valid RM amount > 0'
                            : null;
                      },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Monthly Recurring'),
                      value: isRecurring,
                      onChanged: (val) =>
                          setModalState(() => isRecurring = val),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () async {
                        if (formKey.currentState!.validate()) {
                          final today = DateTime.now()
                              .toIso8601String()
                              .split('T')
                              .first;
                          final amt = double.parse(amountController.text);
                          if (isExpense) {
                            await ApiService.addExpense(
                              category: titleController.text.trim(),
                              amount: amt,
                              date: today,
                              isRecurring: isRecurring,
                            );
                          } else {
                            await ApiService.addIncome(
                              source: titleController.text.trim(),
                              amount: amt,
                              date: today,
                              isRecurring: isRecurring,
                            );
                          }
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop();
                          _loadCashFlowData();
                        }
                      },
                      child: Text(isExpense ? 'Save Expense' : 'Save Income'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _showAddTransactionModal,
        icon: const Icon(Icons.add),
        label: const Text('Add Transaction'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadCashFlowData,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // 1. Net Monthly Cash Flow Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Text(
                            'Estimated Monthly Surplus',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'RM ${_netSurplus.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                              color: _netSurplus >= 0
                                  ? AppColors.surplusGreen
                                  : AppColors.debtRed,
                            ),
                          ),
                          const Divider(
                            height: 28,
                            color: AppColors.surfaceLight,
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildSummaryColumn(
                                label: 'Total Income',
                                amount: _totalIncome,
                                color: AppColors.surplusGreen,
                                icon: Icons.arrow_upward,
                              ),
                              _buildSummaryColumn(
                                label: 'Total Expenses',
                                amount: _totalExpense,
                                color: AppColors.debtRed,
                                icon: Icons.arrow_downward,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 2. Income Streams Section
                  const Text(
                    'Income Streams',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  if (_incomes.isEmpty)
                    const Text(
                      'No income recorded yet.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ..._incomes.map(
                    (inc) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0x2210B981),
                          child: Icon(
                            Icons.trending_up,
                            color: AppColors.surplusGreen,
                          ),
                        ),
                        title: Text(
                          inc['source'] ?? 'Income',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${inc['date'] ?? ''}${inc['is_recurring'] == true ? ' • Recurring' : ''}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '+ RM ${(inc['amount'] as num).toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: AppColors.surplusGreen,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: AppColors.textMuted,
                                size: 20,
                              ),
                              onPressed: () async {
                                await ApiService.deleteIncome(
                                  inc['id'].toString(),
                                );
                                _loadCashFlowData();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 3. Expense History Section (Day 68)
                  const Text(
                    'Expense Transactions',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  if (_expenses.isEmpty)
                    const Text(
                      'No expenses recorded yet.',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ..._expenses.map(
                    (exp) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0x22EF4444),
                          child: Icon(
                            Icons.trending_down,
                            color: AppColors.debtRed,
                          ),
                        ),
                        title: Text(
                          exp['category'] ?? 'Expense',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${exp['date'] ?? ''}${exp['is_recurring'] == true ? ' • Recurring' : ''}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '- RM ${(exp['amount'] as num).toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: AppColors.debtRed,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: AppColors.textMuted,
                                size: 20,
                              ),
                              onPressed: () async {
                                await ApiService.deleteExpense(
                                  exp['id'].toString(),
                                );
                                _loadCashFlowData();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Widget _buildSummaryColumn({
    required String label,
    required double amount,
    required Color color,
    required IconData icon,
  }) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'RM ${amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
