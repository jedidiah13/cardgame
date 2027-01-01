import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../cards/appearance.dart';
import '../cards/card_view.dart';
import '../cards/playing_card.dart';

/// Cards bursting up from the bottom of the screen after a win. Tapping skips
/// it.
class Celebration extends StatefulWidget {
  const Celebration({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration>
    with SingleTickerProviderStateMixin {
  late final _clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _finish();
        })
        ..forward();
  bool _finished = false;
  final _flights = _makeFlights(Random());

  void _finish() {
    if (_finished) return;
    _finished = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'You won! Tap to skip the animation.',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: CustomPaint(
        size: Size.infinite,
        painter: _FlightPainter(_clock, _flights, AppearanceScope.of(context)),
      ),
    ),
  );
}

/// One card's path. Distances are shares of the screen.
class _Flight {
  _Flight(this.card, this.delay, this.x, this.drift, this.height, this.spin);
  final PlayingCard card;
  final double delay;
  final double x;
  final double drift;
  final double height;
  final double spin;
}

List<_Flight> _makeFlights(Random random) {
  final cards = fullDeck()..shuffle(random);
  return [
    for (final (i, card) in cards.take(40).indexed)
      _Flight(
        card,
        i / 40 * 0.5,
        0.5 + (random.nextDouble() - 0.5) * 0.3,
        (random.nextDouble() - 0.5) * 1.3,
        0.6 + random.nextDouble() * 0.45,
        (random.nextDouble() - 0.5) * 14,
      ),
  ];
}

class _FlightPainter extends CustomPainter {
  _FlightPainter(this.clock, this.flights, this.look) : super(repaint: clock);

  final Animation<double> clock;
  final List<_Flight> flights;
  final Appearance look;

  @override
  void paint(Canvas canvas, Size size) {
    final width = (size.shortestSide * 0.16).clamp(40.0, 90.0);
    final cardSize = Size(width, width * 1.42);
    for (final flight in flights) {
      final t = (clock.value - flight.delay) / 0.5;
      if (t <= 0 || t >= 1) continue;
      // Up and back down again, as if thrown.
      final rise = 4 * t * (1 - t) * flight.height;
      canvas.save();
      canvas.translate(
        size.width * (flight.x + flight.drift * t),
        size.height * (1 - rise) + cardSize.height,
      );
      canvas.rotate(flight.spin * t);
      canvas.translate(-cardSize.width / 2, -cardSize.height / 2);
      CardPainter(
        card: flight.card,
        look: look,
        shadow: false,
      ).paint(canvas, cardSize);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FlightPainter old) => old.look != look;
}
