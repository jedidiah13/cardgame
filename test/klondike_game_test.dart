import 'dart:convert';
import 'dart:math';

import 'package:cardgame/cards/playing_card.dart';
import 'package:cardgame/klondike/game.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every card, in the order the piles hold them.
List<List<int>> layout(KlondikeGame g) => [
  for (var p = 0; p < pileCount; p++) [for (final c in g.pile(p)) c.id],
];

List<Move> legalMoves(KlondikeGame g) => [
  for (var from = 0; from < pileCount; from++)
    for (var to = 0; to < pileCount; to++)
      for (var n = 1; n <= (isColumn(from) ? 13 : 1); n++)
        if (g.isLegal(Move(from, to, n))) Move(from, to, n),
];

/// A deal with [front] on top of the order, so tests can place known cards.
List<PlayingCard> dealStarting(List<PlayingCard> front) => [
  ...front,
  ...fullDeck().where((c) => !front.contains(c)),
];

void main() {
  test('deals seven columns and a 24-card stock', () {
    final g = KlondikeGame.shuffled(const KlondikeRules(), Random(1));
    for (var c = 0; c < 7; c++) {
      expect(g.pile(firstColumn + c), hasLength(c + 1));
      expect(g.faceDown(firstColumn + c), c);
    }
    expect(g.pile(stock), hasLength(24));
  });

  test('draws three at a time and turns the waste over in order', () {
    final g = KlondikeGame.shuffled(
      const KlondikeRules(drawCount: 3),
      Random(2),
    );
    final before = layout(g)[stock];
    expect(g.play(Move.recycle), isFalse);
    for (var i = 0; i < 8; i++) {
      expect(g.play(Move.draw), isTrue);
      expect(g.pile(waste), hasLength(3 * (i + 1)));
    }
    expect(g.play(Move.draw), isFalse);
    expect(g.play(Move.recycle), isTrue);
    expect(layout(g)[stock], before);
  });

  test('limits passes through the stock', () {
    for (final passes in [1, 3]) {
      final g = KlondikeGame.shuffled(
        KlondikeRules(maxPasses: passes),
        Random(3),
      );
      for (var pass = 1; pass <= passes; pass++) {
        while (g.play(Move.draw)) {}
        expect(g.play(Move.recycle), pass < passes);
      }
    }
  });

  test('builds down in alternating colors and up by suit', () {
    // Columns get cards in order, so the face-up cards are at 0, 2, 5, 9...
    final red7 = PlayingCard.of(Suit.hearts, 7);
    final black6 = PlayingCard.of(Suit.clubs, 6);
    final ace = PlayingCard.of(Suit.spades, 1);
    final two = PlayingCard.of(Suit.spades, 2);
    final filler = [
      for (final c in fullDeck())
        if (![red7, black6, ace, two].contains(c)) c,
    ];
    final g = KlondikeGame(
      dealStarting([red7, filler[0], black6, filler[1], two, ace]),
      const KlondikeRules(),
    );
    expect(g.isLegal(const Move(6, 7)), isFalse);
    expect(g.play(const Move(7, 6)), isTrue);
    expect(g.faceDown(7), 0);
    expect(g.play(const Move(8, 2)), isTrue);
    expect(g.play(const Move(8, 3)), isFalse, reason: 'two needs its ace');
    expect(g.play(const Move(8, 2)), isTrue);
  });

  test('only kings start an empty column unless the rules relax it', () {
    final red7 = PlayingCard.of(Suit.hearts, 7);
    final black8 = PlayingCard.of(Suit.clubs, 8);
    final filler = PlayingCard.of(Suit.diamonds, 2);
    for (final any in [false, true]) {
      final g = KlondikeGame(
        dealStarting([red7, filler, black8]),
        KlondikeRules(anyCardOnEmpty: any),
      );
      expect(g.play(const Move(6, 7)), isTrue);
      expect(g.isLegal(const Move(7, 6)), any);
    }
  });

  test('random play keeps all cards, and undo and saves match', () {
    for (var seed = 0; seed < 60; seed++) {
      final random = Random(seed);
      final g = KlondikeGame.shuffled(
        KlondikeRules(
          drawCount: seed.isEven ? 1 : 3,
          maxPasses: [0, 1, 3][seed % 3],
          anyCardOnEmpty: seed % 5 == 0,
        ),
        random,
      );
      final history = [layout(g)];
      for (var i = 0; i < 150; i++) {
        final moves = legalMoves(g);
        if (moves.isEmpty) break;
        expect(g.play(moves[random.nextInt(moves.length)]), isTrue);
        final now = layout(g);
        expect(now.expand((p) => p).toSet(), hasLength(52));
        for (var c = firstColumn; c < pileCount; c++) {
          expect(g.faceDown(c), lessThanOrEqualTo(max(0, now[c].length - 1)));
        }
        history.add(now);
      }
      final loaded = KlondikeGame.fromJson(
        jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>,
      );
      expect(layout(loaded), history.last);
      for (final expected in history.reversed.skip(1)) {
        g.undo();
        expect(layout(g), expected);
      }
      expect(g.canUndo, isFalse);
    }
  });

  test('undo takes automatic moves back with the move before them', () {
    final g = KlondikeGame.shuffled(const KlondikeRules(), Random(4));
    final start = layout(g);
    g.play(Move.draw);
    g.play(Move.draw.asAuto);
    g.play(Move.draw.asAuto);
    g.undo();
    expect(layout(g), start);
  });

  test('hints are legal, and winnable deals can be won', () {
    for (final draw in [1, 3]) {
      for (var seed = 0; seed < 10; seed++) {
        final g = KlondikeGame.winnable(
          KlondikeRules(drawCount: draw),
          Random(seed),
        )!;
        while (!g.isWon) {
          final move = g.hint();
          expect(move, isNotNull);
          expect(g.play(move!), isTrue);
        }
      }
    }
  });

  test('finishing moves win the game', () {
    var offered = 0;
    for (var seed = 0; seed < 10; seed++) {
      final g = KlondikeGame.winnable(const KlondikeRules(), Random(seed))!;
      expect(g.finishingMoves(), isNull);
      while (!g.isWon) {
        final finish = g.finishingMoves();
        if (finish != null) {
          offered++;
          for (final move in finish) {
            expect(g.play(move), isTrue);
          }
          expect(g.isWon, isTrue);
        } else {
          g.play(g.hint()!);
        }
      }
    }
    expect(offered, greaterThan(0));
  });

  test('rejects damaged saves', () {
    final json = KlondikeGame.shuffled(const KlondikeRules()).toJson();
    json['moves'] = [
      [0, 9, 1, 0],
    ];
    expect(() => KlondikeGame.fromJson(json), throwsFormatException);
  });
}
