import 'dart:math';
import 'dart:ui';

/// How the cards of a pile spread out.
enum Fan { none, down, sideways }

/// What an empty pile looks like.
enum Slot { hidden, empty, ace, stock }

/// Where a pile sits, counted in cards from the top left.
class Spot {
  const Spot(
    this.x,
    this.y, {
    this.fan = Fan.none,
    this.slot = Slot.empty,
    this.mirrors = false,
  });

  final double x;
  final double y;
  final Fan fan;
  final Slot slot;

  /// Whether the left-handed layout moves this to the other side.
  final bool mirrors;
}

/// The arrangement of a game's piles.
class TableShape {
  const TableShape({
    required this.columns,
    required this.rows,
    required this.spots,
    this.gap = 0.08,
  });

  /// Width in cards.
  final int columns;

  /// Height in cards that always has to fit, which limits the card size on
  /// wide screens.
  final double rows;

  /// Space between columns, as a share of the card width.
  final double gap;
  final List<Spot> spots;
}

/// A [TableShape] fitted to the space available.
class BoardLayout {
  BoardLayout(this.shape, Size size, {required this.leftHanded}) {
    final n = shape.columns;
    cardWidth = [
      (size.width - 8) / (n + (n - 1) * shape.gap),
      (size.height - 12) / (aspect * shape.rows),
      110.0,
    ].reduce(min);
    cardHeight = cardWidth * aspect;
    _step = cardWidth * (1 + shape.gap);
    _left = (size.width - _step * (n - 1) - cardWidth) / 2;
    _bottom = size.height - 6;
  }

  static const aspect = 1.42;

  final TableShape shape;
  final bool leftHanded;
  late final double cardWidth;
  late final double cardHeight;
  late final double _step;
  late final double _left;
  late final double _bottom;

  Size get cardSize => Size(cardWidth, cardHeight);

  /// The top-left corner of a pile.
  Offset base(int pile) {
    final spot = shape.spots[pile];
    final x = leftHanded && spot.mirrors ? shape.columns - 1 - spot.x : spot.x;
    return Offset(_left + _step * x, 6 + cardHeight * spot.y);
  }

  Offset cardAt(
    int pile,
    int index, {
    required int length,
    required int faceDown,
  }) {
    final start = base(pile);
    switch (shape.spots[pile].fan) {
      case Fan.none:
        return start;
      case Fan.sideways:
        // Only the last three spread out, with the top one in place.
        final fromTop = min(length - 1 - index, min(length, 3) - 1);
        final shift = cardWidth * 0.4 * fromTop;
        return start.translate(leftHanded ? shift : -shift, 0);
      case Fan.down:
        var downStep = cardHeight * 0.15;
        var upStep = cardHeight * 0.30;
        final needed =
            min(faceDown, length - 1) * downStep +
            max(0, length - 1 - faceDown) * upStep;
        final room = max(0.0, _bottom - start.dy - cardHeight);
        if (needed > room) {
          downStep *= room / needed;
          upStep *= room / needed;
        }
        return start.translate(
          0,
          min(index, faceDown) * downStep + max(0, index - faceDown) * upStep,
        );
    }
  }
}
