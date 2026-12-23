import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../agent_runtime/agent_runtime.dart';

const _width = 56.0;
const _nodeCenter = Offset(16, 15);
const _nodeRadius = 11.0;

/// The track next to one step, with its marker on top.
class TrackSegment extends StatelessWidget {
  const TrackSegment({required this.marker, required this.isLast, super.key});

  final TrackMarker marker;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _width,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (!isLast)
            Positioned(
              left: _nodeCenter.dx - 1.5,
              top: _nodeCenter.dy,
              bottom: -_nodeCenter.dy,
              child: SizedBox(
                width: 3,
                child: ColoredBox(color: context.signals.track),
              ),
            ),
          marker,
        ],
      ),
    );
  }
}

/// A signal for the state of a step. Steps that need approval also have a gate
/// arm, which lies across the track until the user approves.
///
/// It is hidden from screen readers, because the step's text says the same.
class TrackMarker extends StatelessWidget {
  const TrackMarker({
    required StepStatus this.status,
    required this.gated,
    super.key,
  });

  const TrackMarker.busy({super.key}) : status = null, gated = false;

  final StepStatus? status;
  final bool gated;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: _width,
        height: 30,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: Rect.fromCircle(center: _nodeCenter, radius: _nodeRadius),
              child: _Signal(status: status),
            ),
            if (gated)
              Positioned.fill(
                child: TweenAnimationBuilder(
                  tween: Tween(end: _isOpen ? 1.0 : 0.0),
                  duration: still
                      ? Duration.zero
                      : const Duration(milliseconds: 450),
                  curve: Curves.easeInOutCubic,
                  builder: (context, open, _) => CustomPaint(
                    painter: _GateArmPainter(open, context.signals),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  bool get _isOpen => switch (status) {
    StepStatus.running ||
    StepStatus.succeeded ||
    StepStatus.failed ||
    StepStatus.unknown ||
    StepStatus.undone => true,
    _ => false,
  };
}

class _Signal extends StatelessWidget {
  const _Signal({required this.status});

  final StepStatus? status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final signals = context.signals;
    final (color, icon) = switch (status) {
      null || StepStatus.checking || StepStatus.running => (null, null),
      StepStatus.awaitingApproval => (signals.caution, null),
      StepStatus.succeeded => (signals.clear, Icons.check),
      StepStatus.unknown => (signals.caution, Icons.question_mark),
      StepStatus.failed ||
      StepStatus.refused ||
      StepStatus.rejected => (signals.stop, Icons.close),
      StepStatus.stopped => (colors.outline, Icons.remove),
      StepStatus.undone => (colors.outline, Icons.undo),
    };
    if (color == null) {
      return ColoredBox(
        color: colors.surface,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: colors.primary,
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(
        icon,
        size: 15,
        color: status == StepStatus.unknown
            ? signals.armStripe
            : colors.surface,
      ),
    );
  }
}

class _GateArmPainter extends CustomPainter {
  const _GateArmPainter(this.open, this.signals);

  /// From 0, across the track, to 1, raised.
  final double open;
  final SignalColors signals;

  static const _pivot = Offset(48, 15);
  static const _arm = Rect.fromLTRB(-46, -4, 4, 4);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(_pivot.dx, _pivot.dy)
      ..rotate(open * math.pi * 0.42)
      ..clipRRect(RRect.fromRectAndRadius(_arm, const Radius.circular(2)))
      ..drawRect(_arm, Paint()..color = signals.caution);
    final stripe = Paint()..color = signals.armStripe;
    for (var x = _arm.left + 4; x < _arm.right; x += 14) {
      canvas.drawPath(
        Path()
          ..moveTo(x, _arm.bottom)
          ..lineTo(x + 6, _arm.bottom)
          ..lineTo(x + 11, _arm.top)
          ..lineTo(x + 5, _arm.top)
          ..close(),
        stripe,
      );
    }
    canvas
      ..restore()
      ..drawCircle(_pivot, 4.5, stripe)
      ..drawCircle(_pivot, 2, Paint()..color = signals.caution);
  }

  @override
  bool shouldRepaint(_GateArmPainter old) =>
      old.open != open || old.signals != signals;
}
