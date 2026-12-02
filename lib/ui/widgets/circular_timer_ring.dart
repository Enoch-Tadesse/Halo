import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/duration_calculator.dart';
import '../theme/app_theme.dart';

/// Custom-painted circular timer centerpiece driven by progressive milestones
/// (`1m -> 10m -> 25m -> 1h -> 2h -> back to 1m`) with silky 60/120fps updates.
class CircularTimerRing extends StatefulWidget {
  const CircularTimerRing({
    super.key,
    required this.isActive,
    required this.checkedInAt,
    required this.nowProvider,
    required this.onTap,
    this.isBusy = false,
  });

  final bool isActive;
  final DateTime? checkedInAt;
  final DateTime Function() nowProvider;
  final VoidCallback onTap;
  final bool isBusy;

  @override
  State<CircularTimerRing> createState() => _CircularTimerRingState();
}

class _CircularTimerRingState extends State<CircularTimerRing>
    with TickerProviderStateMixin {
  late final AnimationController _frameController;
  late final AnimationController _breathController;

  /// Drives the hand-off between milestones: the completed full lap unwinds
  /// clockwise into the 12 o'clock origin while the next lap starts growing
  /// from the same point, so the ring never snaps from 100% to 0%.
  late final AnimationController _transitionController;

  /// Monotonic key (cycle * stages + stageIndex) of the last milestone seen.
  int? _lastMilestoneKey;
  bool _pressed = false;

  static const int _stageCount = 5;

  @override
  void initState() {
    super.initState();
    _frameController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _frameController.addListener(_detectMilestoneTransition);
    _syncAnimations();
  }

  @override
  void didUpdateWidget(covariant CircularTimerRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive ||
        oldWidget.checkedInAt != widget.checkedInAt) {
      // Fresh session or edited check-in time: re-baseline without animating.
      _lastMilestoneKey = null;
      _transitionController.value = 1.0;
    }
    if (oldWidget.isActive != widget.isActive) {
      _syncAnimations();
    }
  }

  Duration _currentElapsed() {
    if (!widget.isActive || widget.checkedInAt == null) return Duration.zero;
    final elapsed = widget.nowProvider().difference(widget.checkedInAt!);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  /// Runs on every frame tick (outside of build) and kicks off the unwind
  /// animation exactly when the ring advances to the next milestone.
  void _detectMilestoneTransition() {
    if (!widget.isActive || widget.checkedInAt == null) return;
    final milestone = DurationCalculator.milestoneForElapsed(_currentElapsed());
    final key = milestone.cycle * _stageCount + milestone.stageIndex;
    final previous = _lastMilestoneKey;
    _lastMilestoneKey = key;
    if (previous != null && key == previous + 1) {
      _transitionController.forward(from: 0.0);
    }
  }

  void _syncAnimations() {
    if (widget.isActive) {
      if (!_frameController.isAnimating) {
        _frameController.repeat();
      }
      if (!_breathController.isAnimating) {
        _breathController.repeat(reverse: true);
      }
    } else {
      _frameController.stop();
      _transitionController.value = 1.0;
      if (!_breathController.isAnimating) {
        _breathController.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _frameController.removeListener(_detectMilestoneTransition);
    _frameController.dispose();
    _breathController.dispose();
    _transitionController.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.isBusy) return;
    HapticFeedback.mediumImpact();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final listenable = widget.isActive
        ? Listenable.merge([
            _frameController,
            _breathController,
            _transitionController,
          ])
        : _breathController;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: _handleTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: RepaintBoundary(
          child: SizedBox(
            width: 274,
            height: 274,
            child: AnimatedBuilder(
              animation: listenable,
              builder: (context, _) {
                final safeElapsed = _currentElapsed();
                final milestone = widget.isActive
                    ? DurationCalculator.milestoneForElapsed(safeElapsed)
                    : null;
                final breath = Curves.easeInOutSine.transform(
                  _breathController.value,
                );

                return CustomPaint(
                  painter: _MilestoneRingPainter(
                    isActive: widget.isActive,
                    progress: milestone?.progress ?? 0.0,
                    breathValue: breath,
                    transitionValue: _transitionController.isAnimating
                        ? _transitionController.value
                        : null,
                  ),
                  child: Center(
                    child: _buildCenterContent(safeElapsed, milestone),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenterContent(Duration elapsed, MilestoneProgress? milestone) {
    if (!widget.isActive || milestone == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppTheme.border),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 7, color: AppTheme.textMuted),
                SizedBox(width: 6),
                Text(
                  'READY',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '00:00:00',
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
              color: AppTheme.textSecondary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.accentTeal.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: AppTheme.accentTeal.withValues(alpha: 0.35),
              ),
            ),
            child: const Text(
              'Tap to Check In',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.accentTeal,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      );
    }

    final badgeLabel = milestone.cycle > 1
        ? 'CYCLE ${milestone.cycle} • ${milestone.label.toUpperCase()} GOAL'
        : '${milestone.label.toUpperCase()} MILESTONE';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.accentTeal.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: AppTheme.accentTeal.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.circle, size: 7, color: AppTheme.accentTeal),
              const SizedBox(width: 6),
              Text(
                badgeLabel,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: AppTheme.accentTeal,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          DurationCalculator.formatHms(elapsed),
          style: const TextStyle(
            fontSize: 38,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: AppTheme.textPrimary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 8),
        _MilestoneStepDots(activeStageIndex: milestone.stageIndex),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppTheme.border),
          ),
          child: const Text(
            'Tap to Check Out',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _MilestoneStepDots extends StatelessWidget {
  const _MilestoneStepDots({required this.activeStageIndex});

  final int activeStageIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final isCompleted = index < activeStageIndex;
        final isCurrent = index == activeStageIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isCurrent ? 14 : 5,
          height: 5,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: isCurrent
                ? AppTheme.accentTeal
                : isCompleted
                ? AppTheme.accentCyan.withValues(alpha: 0.7)
                : AppTheme.border,
          ),
        );
      }),
    );
  }
}

class _MilestoneRingPainter extends CustomPainter {
  _MilestoneRingPainter({
    required this.isActive,
    required this.progress,
    required this.breathValue,
    this.transitionValue,
  });

  final bool isActive;
  final double progress;
  final double breathValue;

  /// Linear 0..1 progress of the milestone hand-off, or null when idle.
  final double? transitionValue;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 18;
    const strokeWidth = 10.5;

    // Inner dark disc surface.
    canvas.drawCircle(
      center,
      radius - 11,
      Paint()
        ..color = AppTheme.surface
        ..style = PaintingStyle.fill,
    );

    canvas.drawCircle(
      center,
      radius - 11,
      Paint()
        ..color = AppTheme.borderSubtle
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Base ring track.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppTheme.surfaceElevated
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (!isActive) {
      final idleAlpha = 0.12 + (breathValue * 0.16);
      canvas.drawCircle(
        center,
        radius + 10,
        Paint()
          ..color = AppTheme.accentTeal.withValues(alpha: idleAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      return;
    }

    // Silky ambient breathing outer ring so long milestones (10m/25m/1h/2h)
    // still feel alive at native refresh rates without per-second snapping.
    final haloAlpha = 0.10 + (breathValue * 0.18);
    canvas.drawCircle(
      center,
      radius + 10,
      Paint()
        ..color = AppTheme.accentTeal.withValues(alpha: haloAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 + (breathValue * 0.8),
    );

    const startAngle = -math.pi / 2;
    // No minimum-sweep clamp: a clamp makes the arc visibly stall right after
    // each milestone starts (up to ~2 minutes on the 2h lap). The tip orb
    // already marks the position while the arc is still tiny.
    final sweep = progress.clamp(0.0, 1.0) * 2 * math.pi;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final arcShader = SweepGradient(
      startAngle: 0.0,
      endAngle: 2 * math.pi,
      colors: const [
        AppTheme.accentTeal,
        AppTheme.accentCyan,
        AppTheme.accentTeal,
      ],
      stops: const [0.0, 0.55, 1.0],
      transform: const GradientRotation(startAngle),
    ).createShader(rect);

    // Milestone hand-off: the just-completed full lap unwinds clockwise
    // (its tail chasing toward 12 o'clock) and fades, merging into the new
    // lap's head which starts at the same point.
    final t = transitionValue;
    if (t != null && t < 1.0) {
      final unwind = Curves.easeInOutCubic.transform(t);
      final ghostStart = startAngle + unwind * 2 * math.pi;
      final ghostSweep = (1.0 - unwind) * 2 * math.pi;
      final fade = 1.0 - Curves.easeIn.transform(t);
      // Brief completion flash that decays over the first part of the unwind.
      final flash = (1.0 - Curves.easeOut.transform((t * 2.2).clamp(0.0, 1.0)));

      if (ghostSweep > 0.001) {
        canvas.drawArc(
          rect,
          ghostStart,
          ghostSweep,
          false,
          Paint()
            ..color = AppTheme.accentCyan.withValues(
              alpha: (0.22 + flash * 0.35) * fade,
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth + 8 + flash * 6
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
        );
        canvas.saveLayer(
          rect.inflate(strokeWidth),
          Paint()..color = Color.fromRGBO(0, 0, 0, 0.35 + 0.65 * fade),
        );
        canvas.drawArc(
          rect,
          ghostStart,
          ghostSweep,
          false,
          Paint()
            ..shader = arcShader
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..strokeCap = StrokeCap.round,
        );
        canvas.restore();
      }
    }

    // Soft diffused glow behind the active milestone arc.
    final glowAlpha = 0.18 + (breathValue * 0.12);
    if (sweep > 0.001) {
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..color = AppTheme.accentTeal.withValues(alpha: glowAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 8
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );

      // Smooth SweepGradient arc representing current milestone progress.
      canvas.drawArc(
        rect,
        startAngle,
        sweep,
        false,
        Paint()
          ..shader = arcShader
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }

    // Smooth breathing luminous orb at the milestone arc tip.
    final tipAngle = startAngle + sweep;
    final tipCenter = Offset(
      center.dx + radius * math.cos(tipAngle),
      center.dy + radius * math.sin(tipAngle),
    );

    canvas.drawCircle(
      tipCenter,
      8.5 + (breathValue * 2.5),
      Paint()
        ..color = AppTheme.accentCyan.withValues(
          alpha: 0.35 + breathValue * 0.2,
        )
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    canvas.drawCircle(tipCenter, 5.2, Paint()..color = AppTheme.textPrimary);
  }

  @override
  bool shouldRepaint(covariant _MilestoneRingPainter oldDelegate) {
    return oldDelegate.isActive != isActive ||
        oldDelegate.progress != progress ||
        oldDelegate.breathValue != breathValue ||
        oldDelegate.transitionValue != transitionValue;
  }
}
