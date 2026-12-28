import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../models/models.dart';

/// أيقونة كل نوع من أنواع التذكير.
extension ReminderKindIcon on ReminderKind {
  IconData get icon {
    switch (this) {
      case ReminderKind.task:
        return Icons.task_alt_rounded;
      case ReminderKind.call:
        return Icons.call_rounded;
      case ReminderKind.study:
        return Icons.menu_book_rounded;
      case ReminderKind.shopping:
        return Icons.shopping_cart_rounded;
      case ReminderKind.event:
        return Icons.celebration_rounded;
      case ReminderKind.home:
        return Icons.home_rounded;
      case ReminderKind.work:
        return Icons.work_rounded;
      case ReminderKind.payment:
        return Icons.receipt_long_rounded;
      case ReminderKind.plant:
        return Icons.local_florist_rounded;
      case ReminderKind.car:
        return Icons.directions_car_rounded;
    }
  }
}

/// رسم شارة التذكير بالكود: دائرة ملوّنة بتدرّج ولمعة وفي وسطها أيقونة النوع.
class TokenArt {
  const TokenArt._();

  /// يرسم الشارة داخل [rect] مع إمكانية الدوران [angle] (بالراديان).
  static void draw(
    Canvas canvas,
    Rect rect,
    ReminderKind kind,
    TokenColors colors, {
    double angle = 0,
    double opacity = 1,
    bool shadow = false,
  }) {
    final double d = math.min(rect.width, rect.height) * 0.94;
    final Rect body = Rect.fromCenter(center: rect.center, width: d, height: d);

    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.rotate(angle);
    canvas.translate(-rect.center.dx, -rect.center.dy);

    if (shadow) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(rect.center.dx, body.bottom - d * 0.04),
          width: d * 0.78,
          height: d * 0.20,
        ),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.07 * opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }

    // جسم الشارة
    canvas.drawOval(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            colors.bottom.withValues(alpha: opacity),
            colors.top.withValues(alpha: opacity),
          ],
        ).createShader(body),
    );

    // حلقة داخلية فاتحة
    canvas.drawOval(
      body.deflate(d * 0.07),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, d * 0.035)
        ..color = Colors.white.withValues(alpha: 0.35 * opacity),
    );

    // لمعة علوية
    canvas.drawOval(
      Rect.fromLTWH(
        body.left + d * 0.18,
        body.top + d * 0.08,
        d * 0.40,
        d * 0.18,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.38 * opacity),
    );

    // الأيقونة
    final IconData icon = kind.icon;
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: d * 0.52,
          height: 1,
          color: Colors.white.withValues(alpha: opacity),
          shadows: <Shadow>[
            Shadow(
              color: Colors.black.withValues(alpha: 0.18 * opacity),
              offset: Offset(0, d * 0.02),
              blurRadius: d * 0.04,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(
        body.center.dx - tp.width / 2,
        body.center.dy - tp.height / 2,
      ),
    );

    // حافة خفيفة
    canvas.drawOval(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, d * 0.03)
        ..color = Colors.black.withValues(alpha: 0.08 * opacity),
    );

    canvas.restore();
  }
}

/// أيقونة تذكير جاهزة للاستعمال في الواجهة.
class KindIcon extends StatelessWidget {
  const KindIcon({
    super.key,
    required this.kind,
    required this.colorIndex,
    this.size = 56,
    this.angle = 0,
    this.opacity = 1,
  });

  final ReminderKind kind;
  final int colorIndex;
  final double size;
  final double angle;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _KindIconPainter(
          kind: kind,
          colors: tokenColorAt(colorIndex),
          angle: angle,
          opacity: opacity,
        ),
      ),
    );
  }
}

class _KindIconPainter extends CustomPainter {
  _KindIconPainter({
    required this.kind,
    required this.colors,
    required this.angle,
    required this.opacity,
  });

  final ReminderKind kind;
  final TokenColors colors;
  final double angle;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    TokenArt.draw(
      canvas,
      Offset.zero & size,
      kind,
      colors,
      angle: angle,
      opacity: opacity,
    );
  }

  @override
  bool shouldRepaint(covariant _KindIconPainter old) =>
      old.kind != kind ||
      old.colors != colors ||
      old.angle != angle ||
      old.opacity != opacity;
}
