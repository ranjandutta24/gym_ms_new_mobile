import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The member's signature control: a big bumper plate to punch in / out.
/// Blue = ready, green = in the gym, grey = not available.
/// The yellow ring shows how much of the membership is left (0..1).
class PunchPlate extends StatelessWidget {
  final bool inside;
  final bool blocked;
  final bool busy;
  final double fraction;
  final String label;
  final String sub;
  final VoidCallback onTap;
  final double size;

  const PunchPlate({
    super.key, required this.inside, required this.blocked, required this.busy, required this.fraction,
    required this.label, required this.sub, required this.onTap, this.size = 250,
  });

  @override
  Widget build(BuildContext context) {
    final color = blocked ? Plate.grey : inside ? Plate.green : Plate.blue;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: busy ? null : onTap,
        child: AnimatedScale(
          scale: busy ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: SizedBox.square(
            dimension: size + 22,
            child: CustomPaint(
              painter: _PlatePainter(color: color, fraction: fraction, track: context.tk.surface3, hub: context.tk.bg),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(height: size * 0.06),
                  Text(busy ? '…' : label, style: const TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: 30, color: Colors.white, height: 1)),
                  SizedBox(height: size * 0.30),
                  Text(sub, style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontWeight: FontWeight.w500, fontSize: 13.5)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlatePainter extends CustomPainter {
  final Color color, track, hub;
  final double fraction;
  _PlatePainter({required this.color, required this.fraction, required this.track, required this.hub});

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final outer = s.width / 2;
    final r = outer - 11;

    // ring: membership left
    final ring = Rect.fromCircle(center: c, radius: outer - 3);
    canvas.drawArc(ring, 0, math.pi * 2, false, Paint()..color = track..style = PaintingStyle.stroke..strokeWidth = 5);
    canvas.drawArc(ring, -math.pi / 2, math.pi * 2 * fraction.clamp(0.0, 1.0).toDouble(), false,
        Paint()..color = Plate.yellow..style = PaintingStyle.stroke..strokeWidth = 5..strokeCap = StrokeCap.round);

    // plate body with shading
    final body = Paint()
      ..shader = RadialGradient(
        colors: [Color.lerp(color, Colors.white, 0.10)!, color, Color.lerp(color, Colors.black, 0.25)!],
        stops: const [0, 0.7, 1],
        center: const Alignment(0, -0.3),
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawShadow(Path()..addOval(Rect.fromCircle(center: c, radius: r)), Colors.black, 10, false);
    canvas.drawCircle(c, r, body);
    // raised rim + inner ring
    canvas.drawCircle(c, r * 0.61, Paint()..color = Colors.white.withValues(alpha: 0.14)..style = PaintingStyle.stroke..strokeWidth = 2.5);
    canvas.drawCircle(c, r - 4, Paint()..color = Colors.black.withValues(alpha: 0.12)..style = PaintingStyle.stroke..strokeWidth = 6);
    // hub
    canvas.drawCircle(c, r * 0.155, Paint()..color = Color.lerp(color, Colors.black, 0.3)!);
    canvas.drawCircle(c, r * 0.13, Paint()..color = hub);
  }

  @override
  bool shouldRepaint(_PlatePainter o) => o.color != color || o.fraction != fraction || o.track != track;
}

/// Simple bar chart that follows the theme (no chart package)
class Bars extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  final List<(String key, Color color)> series;
  final String Function(Map<String, dynamic>) label;
  final int labelEvery;
  final double height;
  const Bars({super.key, required this.data, required this.series, required this.label, this.labelEvery = 1, this.height = 130});

  @override
  Widget build(BuildContext context) {
    double v(Map<String, dynamic> d, String k) => (d[k] is num ? d[k] as num : num.tryParse('${d[k]}') ?? 0).toDouble();
    final max = data.fold<double>(1, (m, d) => series.fold(m, (mm, s) => math.max(mm, v(d, s.$1))));
    return Column(children: [
      SizedBox(
        height: height,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final d in data)
            Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final s in series)
                  Expanded(child: Tooltip(
                    message: '${label(d)}: ${v(d, s.$1).round()}',
                    child: Container(
                      height: math.max(2.0, height * v(d, s.$1) / max),
                      decoration: BoxDecoration(color: s.$2, borderRadius: const BorderRadius.vertical(top: Radius.circular(3))),
                    ),
                  )),
              ]),
            )),
        ]),
      ),
      const SizedBox(height: 4),
      Row(children: [
        for (var i = 0; i < data.length; i++)
          Expanded(child: Text(i % labelEvery == 0 ? label(data[i]) : '', textAlign: TextAlign.center, overflow: TextOverflow.clip, maxLines: 1,
            style: TextStyle(fontSize: 10.5, color: context.tk.ink3))),
      ]),
    ]);
  }
}
