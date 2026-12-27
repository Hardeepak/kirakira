import 'package:flutter/material.dart';
import '../core/app_colors.dart';

enum CoachAnchor {
  bottomRightFab, // Tracker & Loans floating '+' button
  lowerCenterSlider, // AI Engine saving slider (includes animated slider demo)
  lowerCenterChart, // Home Performance Tracker bars
}

class CoachGuideOverlay extends StatefulWidget {
  final int stepIndex; // 0=Tracker, 1=Loans, 2=AI Engine, 3=Home
  final String title;
  final String description;
  final String actionLabel;
  final CoachAnchor anchor;
  final bool showAnimatedSlider;
  final VoidCallback onSkip;
  final VoidCallback onNext;

  const CoachGuideOverlay({
    super.key,
    required this.stepIndex,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.anchor,
    this.showAnimatedSlider = false,
    required this.onSkip,
    required this.onNext,
  });

  @override
  State<CoachGuideOverlay> createState() => _CoachGuideOverlayState();
}

class _CoachGuideOverlayState extends State<CoachGuideOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _slideAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _slideAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isFab = widget.anchor == CoachAnchor.bottomRightFab;
    final bottomPad = isFab
        ? 112.0
        : (widget.anchor == CoachAnchor.lowerCenterSlider ? 150.0 : 140.0);

    return Positioned.fill(
      child: Container(
        color: const Color(0xBB0F172A),
        child: Stack(
          children: [
            // Glowing spotlight ring over the floating bottom-right '+' button
            if (isFab)
              Positioned(
                right: 14,
                bottom: 32,
                child: AnimatedBuilder(
                  animation: _slideAnim,
                  builder: (_, child) {
                    final scale = 1.0 + (_slideAnim.value * 0.12);
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primaryLight.withValues(alpha: 0.22),
                      border: Border.all(
                        color: AppColors.secondary,
                        width: 2.5,
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppColors.heroGradient,
                        ),
                        child: const Icon(
                          Icons.add,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Anchored Speech Bubble
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, bottomPad),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: isFab
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppColors.primaryLight,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Bigger bold title + clean Skip/Close (NO 1/3 badge!)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  widget.title,
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary(context),
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: widget.onSkip,
                                child: Text(
                                  widget.stepIndex == 3 ? 'Close' : 'Skip',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.description,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: AppColors.textSecondary(context),
                            ),
                          ),

                          // Simple Animated Slider Demo for AI Engine
                          if (widget.showAnimatedSlider) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.bg(context),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.border(context),
                                ),
                              ),
                              child: Column(
                                children: [
                                  const Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '← Pay Debt',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      Text(
                                        'Save More →',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  AnimatedBuilder(
                                    animation: _slideAnim,
                                    builder: (_, _) {
                                      final t = 0.16 + (_slideAnim.value * 0.68);
                                      return LayoutBuilder(
                                        builder: (_, box) {
                                          final w = box.maxWidth;
                                          final thumbX = (w - 22) * t;
                                          return SizedBox(
                                            height: 24,
                                            child: Stack(
                                              alignment: Alignment.centerLeft,
                                              children: [
                                                Container(
                                                  height: 8,
                                                  width: w,
                                                  decoration: BoxDecoration(
                                                    color: AppColors.border(
                                                      context,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                ),
                                                Container(
                                                  height: 8,
                                                  width: thumbX + 11,
                                                  decoration: BoxDecoration(
                                                    gradient:
                                                        AppColors.heroGradient,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                ),
                                                Positioned(
                                                  left: thumbX,
                                                  child: Container(
                                                    width: 22,
                                                    height: 22,
                                                    decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      shape: BoxShape.circle,
                                                      border: Border.all(
                                                        color:
                                                            AppColors.primary,
                                                        width: 3,
                                                      ),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: Colors.black
                                                              .withValues(
                                                                alpha: 0.2,
                                                              ),
                                                          blurRadius: 6,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),

                          // 4 Clean Progress Dots + Next / Got It Button
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: List.generate(4, (idx) {
                                  final active = idx == widget.stepIndex;
                                  return Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    width: active ? 18 : 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: active
                                          ? AppColors.primary
                                          : AppColors.border(context),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  );
                                }),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(100, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                  ),
                                ),
                                onPressed: widget.onNext,
                                child: Text(widget.actionLabel),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Downward speech-bubble pointer arrow aimed at target
                    Padding(
                      padding: EdgeInsets.only(right: isFab ? 22 : 0),
                      child: CustomPaint(
                        size: const Size(20, 11),
                        painter: _DownPointerPainter(
                          fillColor: AppColors.card(context),
                          borderColor: AppColors.primaryLight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DownPointerPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;

  _DownPointerPainter({required this.fillColor, required this.borderColor});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();

    canvas.drawPath(path, Paint()..color = fillColor);

    final stroke = Paint()
      ..color = borderColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, 0), Offset(size.width / 2, size.height), stroke);
    canvas.drawLine(
      Offset(size.width, 0),
      Offset(size.width / 2, size.height),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
