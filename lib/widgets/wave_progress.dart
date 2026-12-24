import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Download progress drawn as sound-wave bars, the shape of the Flaive mark.
///
/// A null [value] sweeps while the amount is unknown.
class WaveProgress extends StatefulWidget {
  const WaveProgress({super.key, required this.value, this.height = 40});

  final double? value;
  final double height;

  @override
  State<WaveProgress> createState() => _WaveProgressState();
}

class _WaveProgressState extends State<WaveProgress>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  void _sync() {
    final run =
        widget.value == null && !MediaQuery.disableAnimationsOf(context);
    if (run && !_sweep.isAnimating) _sweep.repeat();
    if (!run && _sweep.isAnimating) _sweep.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WaveProgress old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = widget.value?.clamp(0.0, 1.0);
    return Semantics(
      value: value == null ? null : '${(value * 100).round()}%',
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _WavePainter(
            value: value,
            sweep: _sweep,
            filled: scheme.primary,
            rest: scheme.onSurface.withValues(alpha: 0.28),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.value,
    required this.sweep,
    required this.filled,
    required this.rest,
  }) : super(repaint: sweep);

  final double? value;
  final Animation<double> sweep;
  final Color filled;
  final Color rest;

  @override
  void paint(Canvas canvas, Size size) {
    const pitch = 7.5;
    final count = math.max(1, (size.width / pitch).floor());
    final step = size.width / count;
    final barWidth = step - 3;
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final mix =
          0.55 * math.sin(i * 0.43).abs() + 0.45 * math.sin(i * 1.9).abs();
      final height = size.height * (0.3 + 0.7 * mix);
      final centre = (i + 0.5) / count;
      final double lit;
      if (value case final value?) {
        // The bar at the edge fills gradually instead of jumping.
        lit = ((value * count) - i).clamp(0.0, 1.0);
      } else {
        lit = (1 - ((centre - sweep.value * 1.4 + 0.2).abs() / 0.2)).clamp(
          0.0,
          1.0,
        );
      }
      paint.color = Color.lerp(rest, filled, lit)!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            i * step + 1.5,
            (size.height - height) / 2,
            barWidth,
            height,
          ),
          const Radius.circular(1.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.value != value || old.filled != filled || old.rest != rest;
}
