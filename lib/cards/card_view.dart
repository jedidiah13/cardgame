import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'playing_card.dart';

/// A card that turns over when [faceUp] changes.
class CardView extends StatelessWidget {
  const CardView({
    super.key,
    required this.card,
    required this.faceUp,
    this.highlighted = false,
    this.raised = false,
    this.shadow = true,
  });

  final PlayingCard card;
  final bool faceUp;
  final bool highlighted;
  final bool raised;

  /// Off for cards squarely on top of others, whose shadows would add up.
  final bool shadow;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: faceUp ? 1 : 0),
    duration: const Duration(milliseconds: 200),
    builder: (context, turn, _) => Transform.scale(
      scaleX: max(0.02, (2 * turn - 1).abs()),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: CardPainter(
            card: turn >= 0.5 ? card : null,
            look: AppearanceScope.of(context),
            highlighted: highlighted,
            raised: raised,
            shadow: shadow || raised,
          ),
        ),
      ),
    ),
  );
}

/// Draws one card. Also used directly by the win animation.
class CardPainter extends CustomPainter {
  CardPainter({
    required this.card,
    required this.look,
    this.highlighted = false,
    this.raised = false,
    this.shadow = true,
  });

  /// Null paints the back.
  final PlayingCard? card;
  final Appearance look;
  final bool highlighted;
  final bool raised;
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(w * 0.09),
    );
    if (shadow) {
      canvas.drawRRect(
        shape.shift(Offset(0, raised ? 5 : 1)),
        Paint()
          ..color = Colors.black.withValues(alpha: raised ? 0.4 : 0.3)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, raised ? 6 : 1.5),
      );
    }
    final card = this.card;
    if (card == null) {
      _paintBack(canvas, shape, w);
    } else {
      _paintFace(canvas, size, shape, card);
    }
    canvas.drawRRect(
      shape.deflate(highlighted ? 1.5 : 0.25),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlighted ? 3 : 0.5
        ..color = highlighted ? const Color(0xFFFFB300) : Colors.black38,
    );
  }

  void _paintBack(Canvas canvas, RRect shape, double w) {
    canvas.drawRRect(shape, Paint()..color = Colors.white);
    final inner = shape.deflate(w * 0.06);
    canvas.drawRRect(inner, Paint()..color = look.back.color);
    canvas.save();
    canvas.clipRRect(inner);
    final line = Paint()
      ..color = Color.lerp(look.back.color, Colors.white, 0.42)!
      ..strokeWidth = w * 0.02;
    final step = w * 0.18;
    final height = shape.height;
    for (var x = -height; x < w + height; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x + height, height), line);
      canvas.drawLine(Offset(x, height), Offset(x + height, 0), line);
    }
    canvas.restore();
  }

  void _paintFace(Canvas canvas, Size size, RRect shape, PlayingCard card) {
    final w = size.width;
    final h = size.height;
    final color = look.suitColor(card.suit);
    canvas.drawRRect(shape, Paint()..color = look.face.color);

    // The corner has to stay readable when only the top strip shows.
    _text(
      canvas,
      card.rankLabel,
      Offset(w * 0.07, h * 0.02),
      w * 0.40,
      color,
      squeeze: card.rank == 10,
    );
    _suit(
      canvas,
      card.suit,
      Rect.fromLTWH(w * 0.62, h * 0.055, w * 0.29, w * 0.29),
      color,
    );

    final middle = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.66),
      width: w * 0.56,
      height: w * 0.56,
    );
    if (card.rank < 11) {
      _suit(canvas, card.suit, middle, color);
      return;
    }
    final panel = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.12, h * 0.36, w * 0.88, h * 0.94),
      Radius.circular(w * 0.06),
    );
    canvas.drawRRect(
      panel,
      Paint()..color = Color.lerp(look.face.color, color, 0.12)!,
    );
    _headpiece(canvas, card.rank, panel.outerRect, color);
  }

  /// A crown for the king, a tiara for the queen and a feathered cap for the
  /// jack, so the court cards differ by shape as well as letter.
  void _headpiece(Canvas canvas, int rank, Rect box, Color color) {
    canvas.save();
    final side = box.shortestSide * 0.8;
    canvas.translate(box.center.dx - side / 2, box.center.dy - side / 2);
    canvas.scale(side);
    final fill = Paint()..color = color;
    final gold = Paint()..color = const Color(0xFFE0A526);
    switch (rank) {
      case 13:
        canvas.drawPath(
          Path()
            ..moveTo(0.08, 0.25)
            ..lineTo(0.30, 0.50)
            ..lineTo(0.5, 0.12)
            ..lineTo(0.70, 0.50)
            ..lineTo(0.92, 0.25)
            ..lineTo(0.84, 0.72)
            ..lineTo(0.16, 0.72)
            ..close(),
          gold,
        );
        canvas.drawRect(const Rect.fromLTRB(0.16, 0.76, 0.84, 0.90), fill);
        for (final x in [0.08, 0.5, 0.92]) {
          canvas.drawCircle(Offset(x, x == 0.5 ? 0.12 : 0.25), 0.07, fill);
        }
      case 12:
        canvas.drawPath(
          Path()
            ..moveTo(0.06, 0.45)
            ..quadraticBezierTo(0.28, 0.62, 0.30, 0.32)
            ..quadraticBezierTo(0.44, 0.56, 0.5, 0.14)
            ..quadraticBezierTo(0.56, 0.56, 0.70, 0.32)
            ..quadraticBezierTo(0.72, 0.62, 0.94, 0.45)
            ..lineTo(0.82, 0.82)
            ..quadraticBezierTo(0.5, 0.70, 0.18, 0.82)
            ..close(),
          gold,
        );
        for (final (x, y) in [(0.3, 0.30), (0.5, 0.13), (0.7, 0.30)]) {
          canvas.drawCircle(Offset(x, y), 0.06, fill);
        }
        canvas.drawCircle(const Offset(0.5, 0.60), 0.08, fill);
      default:
        canvas.drawPath(
          Path()
            ..moveTo(0.10, 0.70)
            ..quadraticBezierTo(0.14, 0.34, 0.52, 0.36)
            ..quadraticBezierTo(0.88, 0.38, 0.90, 0.70)
            ..close(),
          fill,
        );
        canvas.drawRRect(
          RRect.fromLTRBR(0.04, 0.70, 0.96, 0.84, const Radius.circular(0.07)),
          gold,
        );
        canvas.drawPath(
          Path()
            ..moveTo(0.64, 0.66)
            ..quadraticBezierTo(0.62, 0.20, 0.96, 0.08)
            ..quadraticBezierTo(0.98, 0.44, 0.64, 0.66)
            ..close(),
          gold,
        );
    }
    canvas.restore();
  }

  void _text(
    Canvas canvas,
    String text,
    Offset at,
    double fontSize,
    Color color, {
    bool squeeze = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: fontSize,
          height: 1.1,
          fontWeight: FontWeight.w700,
          letterSpacing: squeeze ? -fontSize * 0.08 : 0,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at);
    painter.dispose();
  }

  void _suit(Canvas canvas, Suit suit, Rect box, Color color) {
    canvas.save();
    canvas.translate(box.left, box.top);
    canvas.scale(box.width);
    paintSuit(canvas, suit, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CardPainter old) =>
      old.card != card ||
      old.look != look ||
      old.highlighted != highlighted ||
      old.raised != raised ||
      old.shadow != shadow;
}

/// Draws a suit symbol in the unit square.
void paintSuit(Canvas canvas, Suit suit, Paint paint) {
  final stem = Path()
    ..moveTo(0.5, 0.55)
    ..quadraticBezierTo(0.50, 0.88, 0.30, 0.97)
    ..lineTo(0.70, 0.97)
    ..quadraticBezierTo(0.50, 0.88, 0.5, 0.55)
    ..close();
  switch (suit) {
    case Suit.hearts:
      canvas.drawPath(
        Path()
          ..moveTo(0.5, 0.95)
          ..cubicTo(0.30, 0.72, 0.03, 0.55, 0.03, 0.30)
          ..cubicTo(0.03, 0.02, 0.40, -0.02, 0.5, 0.26)
          ..cubicTo(0.60, -0.02, 0.97, 0.02, 0.97, 0.30)
          ..cubicTo(0.97, 0.55, 0.70, 0.72, 0.5, 0.95)
          ..close(),
        paint,
      );
    case Suit.diamonds:
      canvas.drawPath(
        Path()
          ..moveTo(0.5, 0.02)
          ..quadraticBezierTo(0.66, 0.30, 0.88, 0.5)
          ..quadraticBezierTo(0.66, 0.70, 0.5, 0.98)
          ..quadraticBezierTo(0.34, 0.70, 0.12, 0.5)
          ..quadraticBezierTo(0.34, 0.30, 0.5, 0.02)
          ..close(),
        paint,
      );
    case Suit.spades:
      canvas.drawPath(
        Path()
          ..moveTo(0.5, 0.02)
          ..cubicTo(0.66, 0.24, 0.96, 0.40, 0.96, 0.62)
          ..cubicTo(0.96, 0.86, 0.62, 0.88, 0.5, 0.66)
          ..cubicTo(0.38, 0.88, 0.04, 0.86, 0.04, 0.62)
          ..cubicTo(0.04, 0.40, 0.34, 0.24, 0.5, 0.02)
          ..close(),
        paint,
      );
      canvas.drawPath(stem, paint);
    case Suit.clubs:
      canvas.drawCircle(const Offset(0.5, 0.24), 0.215, paint);
      canvas.drawCircle(const Offset(0.25, 0.58), 0.215, paint);
      canvas.drawCircle(const Offset(0.75, 0.58), 0.215, paint);
      canvas.drawCircle(const Offset(0.5, 0.48), 0.14, paint);
      canvas.drawPath(stem, paint);
  }
}
