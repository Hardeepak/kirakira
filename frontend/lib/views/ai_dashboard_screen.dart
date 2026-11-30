import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../core/app_colors.dart';
import '../services/api_service.dart';

class AiDashboardScreen extends StatefulWidget {
  const AiDashboardScreen({super.key});

  @override
  State<AiDashboardScreen> createState() => _AiDashboardScreenState();
}

class _AiDashboardScreenState extends State<AiDashboardScreen> {
  bool _isLoading = true;
  String _selectedStrategy = 'optimal'; // 'optimal' (LP) or 'snowball'

  List<Map<String, dynamic>> _incomes = [];
  List<Map<String, dynamic>> _expenses = [];
  List<Map<String, dynamic>> _loans = [];
  Map<String, dynamic> _aiResult = {};

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    final incomes = await ApiService.getIncomes();
    final expenses = await ApiService.getExpenses();
    final loans = await ApiService.getLoans();

    final totalInc = incomes.fold(
      0.0,
      (s, i) => s + (i['amount'] as num).toDouble(),
    );
    final totalExp = expenses.fold(
      0.0,
      (s, e) => s + (e['amount'] as num).toDouble(),
    );
    final surplus = (totalInc - totalExp) > 0 ? (totalInc - totalExp) : 500.0;

    final aiRes = await ApiService.runAiOptimization(
      surplusCash: surplus,
      strategy: _selectedStrategy,
      loans: loans,
    );

    if (!mounted) return;
    setState(() {
      _incomes = incomes;
      _expenses = expenses;
      _loans = loans;
      _aiResult = aiRes;
      _isLoading = false;
    });
  }

  double get _totalIncome =>
      _incomes.fold(0.0, (s, i) => s + (i['amount'] as num).toDouble());

  double get _totalExpense =>
      _expenses.fold(0.0, (s, e) => s + (e['amount'] as num).toDouble());

  double get _totalDebt =>
      _loans.fold(0.0, (s, l) => s + (l['principal_amount'] as num).toDouble());

  double get _totalMinPayment =>
      _loans.fold(0.0, (s, l) => s + (l['minimum_payment'] as num).toDouble());

  double get _surplus => (_totalIncome - _totalExpense) > 0
      ? (_totalIncome - _totalExpense)
      : 500.0;

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final dtiRatio = _totalIncome > 0
        ? (_totalDebt / (_totalIncome * 12))
        : 0.0;
    final isHighRisk = dtiRatio > 0.45 || (_totalIncome - _totalExpense) < 0;

    final baselineMonths = _totalMinPayment > 0
        ? (_totalDebt / _totalMinPayment).ceil()
        : 60;
    final acceleratedMonths = (_totalMinPayment + _surplus) > 0
        ? (_totalDebt / (_totalMinPayment + _surplus)).ceil()
        : 24;
    final monthsSaved = (baselineMonths - acceleratedMonths).clamp(
      0,
      baselineMonths,
    );

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // 1. Greeting & ML Risk Classification Banner (Day 71 & 75)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hello, ${ApiService.currentUserName}',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text(
                    'AI Financial Optimization Summary',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color:
                      (isHighRisk ? AppColors.debtRed : AppColors.surplusGreen)
                          .withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isHighRisk
                        ? AppColors.debtRed
                        : AppColors.surplusGreen,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isHighRisk
                          ? Icons.warning_amber_rounded
                          : Icons.verified_user,
                      size: 16,
                      color: isHighRisk
                          ? AppColors.debtRed
                          : AppColors.surplusGreen,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isHighRisk ? 'High Risk' : 'Healthy Risk',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isHighRisk
                            ? AppColors.debtRed
                            : AppColors.surplusGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 2. Top KPI Metric Cards
          Row(
            children: [
              Expanded(
                child: _buildKpiCard(
                  title: 'Monthly Surplus',
                  value: 'RM ${_surplus.toStringAsFixed(0)}',
                  subtitle: 'Ready to allocate',
                  color: AppColors.surplusGreen,
                  icon: Icons.bolt,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildKpiCard(
                  title: 'Time Saved',
                  value: '$monthsSaved Months',
                  subtitle: 'Faster debt freedom',
                  color: AppColors.primary,
                  icon: Icons.rocket_launch,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 3. Optimal Surplus Fund Allocation Card (Day 73)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: AppColors.primary),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'AI Surplus Fund Allocation',
                          style: TextStyle(
                            fontSize: 18,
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
                          color: AppColors.surplusGreen.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Saves RM ${(_aiResult['total_annual_interest_saved'] ?? 0.0).toStringAsFixed(2)}/yr',
                          style: const TextStyle(
                            color: AppColors.surplusGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Algorithm: ${_aiResult['algorithm_used'] ?? 'Linear Programming'}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Strategy Switcher (Linear Programming vs Greedy Snowball)
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'optimal',
                        label: Text('Linear Programming'),
                        icon: Icon(Icons.functions, size: 18),
                      ),
                      ButtonSegment(
                        value: 'snowball',
                        label: Text('Greedy Snowball'),
                        icon: Icon(Icons.psychology, size: 18),
                      ),
                    ],
                    selected: {_selectedStrategy},
                    onSelectionChanged: (val) {
                      setState(() => _selectedStrategy = val.first);
                      _loadDashboardData();
                    },
                  ),
                  const SizedBox(height: 18),

                  // Per-Loan Allocation Breakdown
                  ..._loans.map((loan) {
                    final plan =
                        _aiResult['allocation_plan'] as Map<String, dynamic>? ??
                        {};
                    final loanId = loan['id'].toString();
                    final allocated = (plan[loanId] ?? 0.0 as num).toDouble();
                    final ratio = _surplus > 0
                        ? (allocated / _surplus).clamp(0.0, 1.0)
                        : 0.0;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${loan['loan_type']} (${loan['interest_rate']}% APR)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '+ RM ${allocated.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: allocated > 0
                                      ? AppColors.surplusGreen
                                      : AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 8,
                              backgroundColor: AppColors.surfaceLight,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                allocated > 0
                                    ? AppColors.surplusGreen
                                    : AppColors.textMuted,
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
          ),
          const SizedBox(height: 20),

          // 4. Debt Payoff Timeline Line Chart (Day 74)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Debt Payoff Trajectory (Months)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Baseline ($baselineMonths mo) vs AI Optimized ($acceleratedMonths mo)',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 190,
                    child: LineChart(
                      LineChartData(
                        gridData: const FlGridData(show: true),
                        titlesData: const FlTitlesData(
                          topTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineBarsData: [
                          // Baseline Minimums Only (Red)
                          LineChartBarData(
                            spots: [
                              FlSpot(0, _totalDebt),
                              FlSpot(baselineMonths / 2, _totalDebt * 0.52),
                              FlSpot(baselineMonths.toDouble(), 0),
                            ],
                            isCurved: true,
                            color: AppColors.debtRed,
                            barWidth: 3,
                            dotData: const FlDotData(show: true),
                          ),
                          // AI Accelerated Trajectory (Emerald Green)
                          LineChartBarData(
                            spots: [
                              FlSpot(0, _totalDebt),
                              FlSpot(acceleratedMonths / 2, _totalDebt * 0.45),
                              FlSpot(acceleratedMonths.toDouble(), 0),
                            ],
                            isCurved: true,
                            color: AppColors.surplusGreen,
                            barWidth: 4,
                            dotData: const FlDotData(show: true),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: AppColors.surplusGreen,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'AI Optimized Payoff',
                        style: TextStyle(fontSize: 12),
                      ),
                      SizedBox(width: 20),
                      Icon(Icons.circle, size: 10, color: AppColors.debtRed),
                      SizedBox(width: 6),
                      Text(
                        'Minimum Payments Only',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 5. Monthly Spending Breakdown Pie Chart & ML Cold-Start Budget Tracker (Day 72 & 75)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Monthly Spending Breakdown',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Total Spent: RM ${_totalExpense.toStringAsFixed(2)} / Target Savings: RM ${ApiService.currentTargetSavings.toStringAsFixed(0)}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 180,
                    child: PieChart(
                      PieChartData(
                        centerSpaceRadius: 38,
                        sectionsSpace: 3,
                        sections: _buildPieSections(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  List<PieChartSectionData> _buildPieSections() {
    if (_expenses.isEmpty) {
      return [
        PieChartSectionData(
          value: 1,
          title: 'No Data',
          color: AppColors.surfaceLight,
          radius: 50,
        ),
      ];
    }
    final palette = [
      AppColors.primary,
      AppColors.secondary,
      AppColors.warningOrange,
      AppColors.debtRed,
      AppColors.surplusGreen,
    ];
    return List.generate(_expenses.length, (i) {
      final exp = _expenses[i];
      final amt = (exp['amount'] as num).toDouble();
      final cat = (exp['category'] ?? 'Expense').toString();
      return PieChartSectionData(
        value: amt,
        title: '${cat.split(' ').first}\nRM ${amt.toStringAsFixed(0)}',
        color: palette[i % palette.length],
        radius: 55,
        titleStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      );
    });
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required IconData icon,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
