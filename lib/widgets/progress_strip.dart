import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/palette.dart';
import '../models/models.dart';
import 'token_art.dart';

/// شريط الهدف: خانة لكل مرة مطلوبة، وكلما أنجزت التذكير تمتلئ خانة بشارة.
class ProgressStrip extends StatelessWidget {
  const ProgressStrip({
    super.key,
    required this.kind,
    required this.colorIndex,
    required this.total,
    required this.remaining,
    this.maxSlots = 80,
  });

  final ReminderKind kind;
  final int colorIndex;
  final int total;
  final int remaining;
  final int maxSlots;

  @override
  Widget build(BuildContext context) {
    final int goal = total <= 0 ? 0 : total;
    if (goal == 0) {
      return const _NoGoalHint();
    }

    final int left = remaining.clamp(0, goal);
    final int done = goal - left;

    if (goal > maxSlots) {
      return _CompactGoal(total: goal, done: done, colorIndex: colorIndex);
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final double width = c.maxWidth;
        // نحاول جعل عدد الأعمدة ١٠ ثم نقلّل إن كان الشريط قصيراً.
        int cols = math.min(10, math.max(4, goal));
        double cell = (width - 24) / cols;
        while (cell > 62 && cols < 10) {
          cols++;
          cell = (width - 24) / cols;
        }
        cell = cell.clamp(26.0, 62.0);

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: <Color>[Color(0xFFF6F7FD), Color(0xFFEDEFFB)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFDCE0F2), width: 2),
          ),
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: List<Widget>.generate(goal, (int i) {
              // الخانات المنجزة أولاً (من بداية الشريط).
              return _Slot(
                size: cell,
                done: i < done,
                kind: kind,
                colorIndex: colorIndex,
              );
            }),
          ),
        );
      },
    );
  }
}

class _Slot extends StatefulWidget {
  const _Slot({
    required this.size,
    required this.done,
    required this.kind,
    required this.colorIndex,
  });

  final double size;
  final bool done;
  final ReminderKind kind;
  final int colorIndex;

  @override
  State<_Slot> createState() => _SlotState();
}

class _SlotState extends State<_Slot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    value: 1,
  );

  @override
  void didUpdateWidget(covariant _Slot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.done && widget.done) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (BuildContext context, Widget? child) {
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: CustomPaint(
            painter: _SlotPainter(
              done: widget.done,
              kind: widget.kind,
              colors: tokenColorAt(widget.colorIndex),
              t: _c.value,
            ),
          ),
        );
      },
    );
  }
}

class _SlotPainter extends CustomPainter {
  _SlotPainter({
    required this.done,
    required this.kind,
    required this.colors,
    required this.t,
  });

  final bool done;
  final ReminderKind kind;
  final TokenColors colors;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Offset c = rect.center;
    final double r = size.shortestSide * 0.44;

    if (done) {
      // شارة تظهر بحركة «قفزة» صغيرة
      final double pop = Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(0.6 + pop * 0.4);
      canvas.translate(-c.dx, -c.dy);
      TokenArt.draw(canvas, rect.deflate(size.width * 0.04), kind, colors);
      canvas.restore();
    } else {
      // خانة فارغة بحافة متقطّعة
      canvas.drawCircle(
        c,
        r,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
      final Paint dash = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, size.width * 0.05)
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFC3C9E4);
      const int segments = 12;
      const double sweep = 2 * math.pi / segments;
      for (int i = 0; i < segments; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          i * sweep,
          sweep * 0.55,
          false,
          dash,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SlotPainter old) =>
      old.done != done || old.t != t || old.colors != colors;
}

/// عرض مختصر عندما يكون الهدف كبيراً جداً.
class _CompactGoal extends StatelessWidget {
  const _CompactGoal({
    required this.total,
    required this.done,
    required this.colorIndex,
  });

  final int total;
  final int done;
  final int colorIndex;

  @override
  Widget build(BuildContext context) {
    final double ratio = total == 0 ? 0 : done / total;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F7FD),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCE0F2), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'أنجزت ${Fmt.n(done)} من ${Fmt.n(total)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 18,
              backgroundColor: const Color(0xFFDDE1F2),
              valueColor: AlwaysStoppedAnimation<Color>(
                tokenColorAt(colorIndex).top,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoGoalHint extends StatelessWidget {
  const _NoGoalHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.amberSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        children: <Widget>[
          Icon(Icons.flag_outlined, color: AppColors.amber, size: 28),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'لا يوجد هدف عددي لهذا التذكير. عدّله وحدّد عدد المرات إن أردت متابعة تقدّمك.',
              style: TextStyle(fontSize: 17, color: AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}
