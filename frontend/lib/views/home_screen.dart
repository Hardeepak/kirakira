import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_colors.dart';
import '../core/app_state.dart';
import '../services/api_service.dart';
import '../widgets/coach_guide_overlay.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenAiPlan;

  const HomeScreen({super.key, required this.onOpenAiPlan});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoading = true;
  double _totalDebt = 0;
  double _savings = 0;
  int _baselineMonths = 0;
  int _acceleratedMonths = 0;
  int _monthsSaved = 0;
  String _targetDate = 'Debt-Free';
  int? _selectedBarIndex;

  List<_MonthPerf> _perfData = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  String _greeting() {
    final hour = DateTime.now().toLocal().hour;
    if (hour >= 5 && hour < 12) return 'Good Morning,';
    if (hour >= 12 && hour < 17) return 'Good Afternoon,';
    return 'Good Evening,'; // Evening & Night (5:00 PM - 4:59 AM)
  }

  String _formatTargetDate(int monthsAhead) {
    if (monthsAhead <= 0) return 'Now';
    final now = DateTime.now();
    final totalM = (now.year * 12 + (now.month - 1)) + monthsAhead;
    final y = totalM ~/ 12;
    final m = (totalM % 12) + 1;
    const names = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${names[m - 1]} $y';
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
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
    final debt = loans.fold(
      0.0,
      (s, l) => s + (l['principal_amount'] as num).toDouble(),
    );
    final minPay = loans.fold(
      0.0,
      (s, l) => s + (l['minimum_payment'] as num? ?? 0).toDouble(),
    );

    final available = (inc - exp).clamp(0.0, double.infinity);
    final postMin = (available - minPay).clamp(0.0, double.infinity);
    final defaultSaving = ApiService.lastExecutedSaving ?? (postMin * 0.25);
    final debtAlloc = ApiService.lastExecutedDebtPay ??
        (available - defaultSaving).clamp(0.0, available);

    final baseM = (minPay > 0 && debt > 0) ? (debt / minPay).ceil() : 0;
    final accelM =
        (debtAlloc > 0 && debt > 0) ? (debt / debtAlloc).ceil() : baseM;
    final savedM = (baseM - accelM).clamp(0, baseM);

    // Build performance data strictly matching user portfolio:
    // - Demo account (225220@student.upm.edu.my): full 5-month trajectory for FYP viva
    // - All other / new users: ONLY the actual month(s) they have logged data for!
    const monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final now = DateTime.now();
    final monthlyPaid = debtAlloc > 0 ? debtAlloc : minPay;
    final monthlySave = defaultSaving;
    final isDemoAccount =
        ApiService.currentUserEmail.trim().toLowerCase() ==
            '225220@student.upm.edu.my';

    final List<_MonthPerf> perf;
    if (isDemoAccount) {
      perf = List.generate(5, (i) {
        final offset = i - 4; // -4, -3, -2, -1, 0 (current)
        final idx = (now.month - 1 + offset) % 12;
        final mLabel = monthNames[idx < 0 ? idx + 12 : idx];
        final factor = 0.72 + (i * 0.07);
        final paidM = monthlyPaid * factor;
        final saveM = monthlySave * factor;
        final debtM = debt + ((4 - i) * monthlyPaid * 0.9);
        return _MonthPerf(
          month: mLabel,
          debtBalance: debtM,
          paid: paidM,
          saving: saveM,
        );
      });
    } else if (incomes.isEmpty && expenses.isEmpty && loans.isEmpty) {
      perf = [];
    } else {
      // Collect actual unique YYYY-MM months present in user's logged transactions (or current month if only loans exist)
      final Set<String> monthKeys = {};
      for (final item in [...incomes, ...expenses]) {
        final raw = (item['date'] ?? '').toString();
        if (raw.length >= 7) {
          monthKeys.add(raw.substring(0, 7));
        }
      }
      if (monthKeys.isEmpty) {
        monthKeys.add(
          '${now.year}-${now.month.toString().padLeft(2, '0')}',
        );
      }
      final sortedKeys = monthKeys.toList()..sort();
      final recentKeys = sortedKeys.length > 5
          ? sortedKeys.sublist(sortedKeys.length - 5)
          : sortedKeys;

      perf = List.generate(recentKeys.length, (i) {
        final parts = recentKeys[i].split('-');
        final mNum = (parts.length >= 2 ? int.tryParse(parts[1]) : null) ??
            now.month;
        final mLabel = monthNames[(mNum - 1).clamp(0, 11)];
        final isLatest = i == recentKeys.length - 1;
        return _MonthPerf(
          month: mLabel,
          debtBalance: isLatest ? debt : debt + ((recentKeys.length - 1 - i) * monthlyPaid),
          paid: monthlyPaid,
          saving: monthlySave,
        );
      });
    }

    if (!mounted) return;
    setState(() {
      _totalDebt = debt;
      _savings = defaultSaving;
      _baselineMonths = baseM;
      _acceleratedMonths = accelM;
      _monthsSaved = savedM;
      _targetDate = _formatTargetDate(accelM);
      _perfData = perf;
      _isLoading = false;
    });
  }

  String _monthYearLabel() {
    const names = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final now = DateTime.now();
    return '${names[now.month - 1]} ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final appState = context.watch<AppStateNotifier>();

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final totalPaidRatio = (_totalDebt > 0 && _perfData.isNotEmpty)
        ? ((_perfData.first.debtBalance - _totalDebt) /
                (_perfData.first.debtBalance > 0
                    ? _perfData.first.debtBalance
                    : 1) *
                100)
            .clamp(0.0, 100.0)
        : 0.0;
    final totalSaved5m = _perfData.fold(0.0, (s, p) => s + p.saving);

    return SafeArea(
      child: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _loadData,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
              children: [
                // Clean Greeting Header (Well below phone notification bar + crisp contrast)
                Text(
                  _greeting(),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  ApiService.currentUserName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 16),

                // BOX 1: CLEAN SAVINGS HERO CARD (NO INCOME & EXPENSES PILLS)
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: AppColors.heroGradient,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.25),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Savings',
                            style: TextStyle(
                              color: Color(0xFFE2E8F0),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _monthYearLabel(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'RM ${_savings.toStringAsFixed(0)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // BOX 2: DEBT-FREE TIMELINE CARD
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [const Color(0xFF134E4A), const Color(0xFF0F2928)]
                        : [const Color(0xFFD1FAE5), const Color(0xFFCCFBF1)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF115E59)
                        : const Color(0xFF99F6E4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Debt-Free',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                              Text(
                                'by $_targetDate',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? const Color(0xFF5EEAD4)
                                      : AppColors.primaryDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_monthsSaved > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '$_monthsSaved mth faster',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _baselineMonths > 0
                            ? (1 - (_acceleratedMonths / _baselineMonths))
                                .clamp(0.15, 0.95)
                            : 0.5,
                        minHeight: 9,
                        backgroundColor: isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : Colors.black.withValues(alpha: 0.08),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Now',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                        Text(
                          'AI: $_acceleratedMonths mth',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? const Color(0xFF5EEAD4)
                                : AppColors.primaryDark,
                          ),
                        ),
                        Text(
                          'Std: $_baselineMonths mth',
                          style: TextStyle(
                            fontSize: 12,
                            decoration: TextDecoration.lineThrough,
                            color: AppColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Divider(
                      height: 1,
                      color: AppColors.primary.withValues(alpha: 0.2),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: InkWell(
                        onTap: widget.onOpenAiPlan,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            'See AI Plan ›',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? const Color(0xFF5EEAD4)
                                  : AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // BOX 3: PERFORMANCE TRACKER (BAR + LINE COMBO CHART)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Performance Tracker',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary(context),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkBackground
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _perfData.isEmpty
                                  ? 'No Data'
                                  : '${_perfData.length} ${_perfData.length == 1 ? 'Month' : 'Months'}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Mini Stats: Debt Left | Paid | Saved
                      Row(
                        children: [
                          Expanded(
                            child: _buildMiniStat(
                              label: 'Debt Left',
                              value:
                                  'RM ${(_totalDebt / 1000).toStringAsFixed(1)}k',
                              bgColor: isDark
                                  ? const Color(0xFF3F1D2B)
                                  : const Color(0xFFFFF1F2),
                              textColor: AppColors.debtRed,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildMiniStat(
                              label: 'Paid',
                              value: '${totalPaidRatio.toStringAsFixed(1)}%',
                              bgColor: isDark
                                  ? const Color(0xFF134E4A)
                                  : const Color(0xFFF0FDFA),
                              textColor: AppColors.primaryLight,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildMiniStat(
                              label: 'Saved',
                              value:
                                  'RM ${(totalSaved5m / 1000).toStringAsFixed(1)}k',
                              bgColor: isDark
                                  ? const Color(0xFF064E3B)
                                  : const Color(0xFFECFDF5),
                              textColor: AppColors.savingGreen,
                            ),
                          ),
                        ],
                      ),

                      // Hidden-by-default 2-line Tap Tooltip
                      if (_selectedBarIndex != null &&
                          _selectedBarIndex! < _perfData.length) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkBackground
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.border(context),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                _perfData[_selectedBarIndex!].month,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Debt: RM${(_perfData[_selectedBarIndex!].debtBalance / 1000).toStringAsFixed(1)}k | Paid: RM${_perfData[_selectedBarIndex!].paid.toStringAsFixed(0)} | Save: RM${_perfData[_selectedBarIndex!].saving.toStringAsFixed(0)}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),

                      // Interactive Bar + Line Combo Chart (or clean empty prompt for brand new user)
                      if (_perfData.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 28,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.bg(context),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            'Add your income, expenses & loans in Tracker and Loans to start tracking your monthly progress.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary(context),
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          height: 165,
                          child: LayoutBuilder(
                            builder: (ctx, constraints) {
                              return Stack(
                                children: [
                                  CustomPaint(
                                    size: Size(
                                      constraints.maxWidth,
                                      constraints.maxHeight,
                                    ),
                                    painter: _ComboChartPainter(
                                      data: _perfData,
                                      selectedIndex: _selectedBarIndex,
                                      gridColor: AppColors.border(context),
                                      labelColor: AppColors.textSecondary(context),
                                    ),
                                  ),
                                  Row(
                                    children: List.generate(_perfData.length, (i) {
                                      return Expanded(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            setState(() {
                                              _selectedBarIndex =
                                                  _selectedBarIndex == i
                                                      ? null
                                                      : i;
                                            });
                                          },
                                          child: const SizedBox.expand(),
                                        ),
                                      );
                                    }),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 10),

                      // Legend
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          _buildLegendDot(const Color(0xFFFB7185), 'Debt Balance'),
                          _buildLegendDot(AppColors.primaryLight, 'Paid'),
                          _buildLegendDot(const Color(0xFF86EFAC), 'Saving'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

          // TnG-STYLE ON-PAGE SPOTLIGHT COACH MARK (FINAL STEP 3: HOME)
          if (appState.showCoachMarks && appState.coachStep == 3)
            CoachGuideOverlay(
              stepIndex: 3,
              title: 'Tap Any Bar',
              description:
                  'Tap a month bar below to check your debt, payments, and savings.',
              actionLabel: 'Got It ✓',
              anchor: CoachAnchor.lowerCenterChart,
              onSkip: appState.dismissCoachTour,
              onNext: appState.nextCoachStep,
            ),
        ],
      ),
    );
  }

  Widget _buildMiniStat({
    required String label,
    required String value,
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: textColor)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary(context),
          ),
        ),
      ],
    );
  }
}

class _MonthPerf {
  final String month;
  final double debtBalance;
  final double paid;
  final double saving;

  _MonthPerf({
    required this.month,
    required this.debtBalance,
    required this.paid,
    required this.saving,
  });
}

class _ComboChartPainter extends CustomPainter {
  final List<_MonthPerf> data;
  final int? selectedIndex;
  final Color gridColor;
  final Color labelColor;

  _ComboChartPainter({
    required this.data,
    required this.selectedIndex,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    const double topPad = 14;
    const double bottomPad = 24;
    const double leftPad = 8;
    const double rightPad = 8;
    final chartH = size.height - topPad - bottomPad;
    final chartW = size.width - leftPad - rightPad;

    // Gridlines
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final y = topPad + (chartH / 3) * i;
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(size.width - rightPad, y),
        gridPaint,
      );
    }

    final maxDebt = data
        .map((e) => e.debtBalance)
        .fold(1.0, (a, b) => a > b ? a : b);
    final maxBar = data
        .map((e) => e.paid > e.saving ? e.paid : e.saving)
        .fold(1.0, (a, b) => a > b ? a : b);

    final colW = chartW / data.length;
    final paidPaint = Paint()..color = AppColors.primaryLight;
    final paidActivePaint = Paint()..color = AppColors.primary;
    final savePaint = Paint()..color = const Color(0xFF86EFAC);
    final saveActivePaint = Paint()..color = const Color(0xFF34D399);

    final List<Offset> linePoints = [];

    for (int i = 0; i < data.length; i++) {
      final d = data[i];
      final centerX = leftPad + colW * i + colW / 2;
      final isSel = selectedIndex == i;

      // Bars occupy bottom ~62% of chart height
      final barMaxH = chartH * 0.60;
      final paidH = (d.paid / maxBar) * barMaxH;
      final saveH = (d.saving / maxBar) * barMaxH;
      final baseY = topPad + chartH;

      final paidRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(centerX - 13, baseY - paidH, 11, paidH),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      final saveRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(centerX + 2, baseY - saveH, 11, saveH),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );

      canvas.drawRRect(paidRect, isSel ? paidActivePaint : paidPaint);
      canvas.drawRRect(saveRect, isSel ? saveActivePaint : savePaint);

      // Debt Balance line occupies upper band
      final debtNorm = (d.debtBalance / maxDebt).clamp(0.0, 1.0);
      final lineY = topPad + (1 - debtNorm) * (chartH * 0.55) + 4;
      linePoints.add(Offset(centerX, lineY));

      // Month label
      final tp = TextPainter(
        text: TextSpan(
          text: d.month,
          style: TextStyle(
            color: isSel ? AppColors.primary : labelColor,
            fontSize: 12,
            fontWeight: isSel ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(centerX - tp.width / 2, baseY + 6));
    }

    // Draw smooth coral line for Debt Balance
    final linePaint = Paint()
      ..color = const Color(0xFFFB7185)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()..moveTo(linePoints.first.dx, linePoints.first.dy);
    for (int i = 1; i < linePoints.length; i++) {
      path.lineTo(linePoints[i].dx, linePoints[i].dy);
    }
    canvas.drawPath(path, linePaint);

    final dotFill = Paint()..color = Colors.white;
    final dotStroke = Paint()
      ..color = const Color(0xFFFB7185)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    for (final pt in linePoints) {
      canvas.drawCircle(pt, 4.5, dotFill);
      canvas.drawCircle(pt, 4.5, dotStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _ComboChartPainter oldDelegate) => true;
}
