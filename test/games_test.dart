import 'dart:convert';
import 'dart:math';

import 'package:cardgame/cards/playing_card.dart';
import 'package:cardgame/engine/game_info.dart';
import 'package:cardgame/engine/move.dart';
import 'package:cardgame/engine/options.dart';
import 'package:cardgame/engine/solitaire.dart';
import 'package:cardgame/games/all.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const levels = [Difficulty.easy, Difficulty.normal, Difficulty.hard];

OptionValues level(GameInfo info, Difficulty d) =>
    info.withDifficulty(info.optionsFrom(), d);

List<Move> legalMoves(Solitaire g) => [
  for (var from = 0; from < g.pileCount; from++)
    for (var to = 0; to < g.pileCount; to++)
      if (from != to)
        for (var n = 1; n <= 13; n++)
          if (g.isLegal(Move(from, to, n))) Move(from, to, n),
];

void main() {
  for (final info in allGames) {
    group(info.name, () {
      test('random play keeps every card, and undo and saves match', () {
        for (final d in levels) {
          for (var seed = 0; seed < 12; seed++) {
            final random = Random(seed);
            final g = info.shuffled(level(info, d), random);
            final history = [layoutOf(g)];
            for (var i = 0; i < 120; i++) {
              final moves = legalMoves(g);
              if (moves.isEmpty) break;
              final move = moves[random.nextInt(moves.length)];
              expect(g.play(move), isTrue, reason: '$move');
              final now = layoutOf(g);
              expect(now.expand((p) => p).toSet(), hasLength(g.cardCount));
              for (var p = 0; p < g.pileCount; p++) {
                expect(g.faceDown(p), inInclusiveRange(0, now[p].length));
              }
              history.add(now);
            }
            final loaded = info.fromJson(
              jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>,
            );
            expect(layoutOf(loaded), history.last);
            expect(loaded.options, g.options);
            for (final expected in history.reversed.skip(1)) {
              g.undo();
              expect(layoutOf(g), expected);
            }
            expect(g.canUndo, isFalse);
          }
        }
      });

      test('suggested and tapped moves are always legal', () {
        for (final d in levels) {
          for (var seed = 0; seed < 8; seed++) {
            final random = Random(seed);
            final g = info.shuffled(level(info, d), random);
            for (var i = 0; i < 80; i++) {
              final moves = g.candidates();
              for (final move in moves) {
                expect(g.isLegal(move), isTrue, reason: '$move');
              }
              // If the app says the player is stuck, they really are.
              if (g.isStuck) {
                // Moving a whole column to an empty one doesn't count.
                expect(
                  legalMoves(g).where(
                    (m) =>
                        g.piles[m.to].isNotEmpty ||
                        m.count < g.piles[m.from].length,
                  ),
                  isEmpty,
                );
              }
              for (var p = 0; p < g.pileCount; p++) {
                for (var n = 0; n <= g.piles[p].length; n++) {
                  for (final move in g.tapMoves(p, n)) {
                    expect(g.isLegal(move), isTrue, reason: 'tap $move');
                  }
                }
              }
              if (moves.isEmpty) break;
              g.play(moves[random.nextInt(moves.length)]);
            }
          }
        }
      });

      test('winnable deals can be won', () {
        for (var seed = 0; seed < 3; seed++) {
          final g = info.winnable(level(info, Difficulty.easy), Random(seed))!;
          final effort = max(info.dealEffort, 1);
          for (final move in g.findWin(effort: effort).moves!) {
            expect(g.play(move), isTrue, reason: '$move');
          }
          expect(g.isWon, isTrue);
          expect(g.isStuck, isFalse);
        }
      });

      test('levels differ, and settings survive saving', () {
        for (final d in levels) {
          final values = level(info, d);
          expect(info.difficultyOf(values), d);
          expect(
            info.optionsFrom(
              jsonDecode(jsonEncode(values.toJson())) as Map<String, dynamic>,
            ),
            values,
          );
          expect(info.describe(values), endsWith('.'));
          expect(info.howToPlay(values), isNotEmpty);
        }
      });

      test('every guided step is legal, and a tap makes that exact move', () {
        final game = info.tutorialGame();
        for (final step in info.tutorialSteps) {
          final move = step.move;
          if (move == null) continue;
          expect(game.isLegal(move), isTrue, reason: step.text);
          final taps = [
            for (final m in game.tapMoves(move.from, move.count))
              game.canonical(m),
          ];
          expect(taps, [move], reason: step.text);
          game.play(move);
        }
      });
    });
  }

  test('a hint never claims a winnable game is hopeless', () {
    for (final id in ['pyramid', 'tripeaks', 'golf']) {
      final info = infoOf(id);
      final g = info.winnable(level(info, Difficulty.easy), Random(5))!;
      final plan = g.findWin(effort: info.dealEffort).moves!;
      for (final move in plan) {
        final hint = g.hint();
        expect(hint.isHopeless, isFalse);
        expect(hint.moves, isNotNull);
        g.play(move);
      }
    }
  });

  group('Klondike rules', () {
    final info = infoOf('klondike');
    Solitaire deal(Map<String, int> changes, [int seed = 1]) =>
        info.shuffled(info.optionsFrom().changed(changes), Random(seed));

    test('draws three and turns the waste over in the same order', () {
      final g = deal({'draw': 3});
      final before = layoutOf(g)[0];
      for (var i = 0; i < 8; i++) {
        expect(g.play(const Move(0, 1)), isTrue);
        expect(g.piles[1], hasLength(3 * (i + 1)));
      }
      expect(g.play(const Move(0, 1)), isFalse);
      expect(g.play(const Move(1, 0)), isTrue);
      expect(layoutOf(g)[0], before);
    });

    test('limits passes through the stock', () {
      for (final passes in [1, 3]) {
        final g = deal({'passes': passes});
        for (var pass = 1; pass <= passes; pass++) {
          while (g.play(const Move(0, 1))) {}
          expect(g.play(const Move(1, 0)), pass < passes);
        }
      }
    });

    test('finishing moves win', () {
      var offered = 0;
      for (var seed = 0; seed < 8; seed++) {
        final g = info.winnable(info.optionsFrom(), Random(seed))!;
        expect(g.finishingMoves(), isNull);
        while (!g.isWon) {
          final finish = g.finishingMoves();
          if (finish == null) {
            g.play(g.hint().moves!.first);
            continue;
          }
          offered++;
          for (final move in finish) {
            expect(g.play(move), isTrue);
          }
          expect(g.isWon, isTrue);
        }
      }
      expect(offered, greaterThan(0));
    });

    test('loads a game saved by version 1.1.0', () {
      final old = {
        'deal': [for (var i = 0; i < 52; i++) i],
        'rules': {'draw': 3, 'passes': 3, 'anyEmpty': true},
        'moves': [
          [0, 1, 1, 0],
        ],
      };
      final g = info.fromJson(old);
      expect(g.options, {'draw': 3, 'passes': 3, 'anyEmpty': 1});
      expect(g.piles[1], hasLength(3));
      final settings = info.optionsFrom({
        'draw': 3,
        'passes': 3,
        'anyEmpty': false,
        'winnable': false,
        'undoLimit': 0,
        'hints': false,
        'autoFoundation': true,
      });
      expect(info.difficultyOf(settings), Difficulty.hard);
    });

    test('rejects damaged saves', () {
      final json = deal({}).toJson();
      json['moves'] = [
        [0, 9, 1, 0],
      ];
      expect(() => info.fromJson(json), throwsFormatException);
    });
  });

  test('FreeCell limits how many cards move together', () {
    final info = infoOf('freecell');
    // A run of 6, 5, 4, 3, 2 at the end of the first column.
    final run = [
      PlayingCard.of(Suit.spades, 6),
      PlayingCard.of(Suit.hearts, 5),
      PlayingCard.of(Suit.spades, 4),
      PlayingCard.of(Suit.hearts, 3),
      PlayingCard.of(Suit.spades, 2),
    ];
    Solitaire deal(int cells) => info.create(
      arrangedDeal({
        for (var i = 0; i < 5; i++) 16 + 8 * i: run[i],
        49: PlayingCard.of(Suit.diamonds, 7),
        50: PlayingCard.of(Suit.diamonds, 5),
      }),
      {'cells': cells},
    );
    const wholeRun = Move(8, 9, 5);
    expect(deal(4).isLegal(wholeRun), isTrue);
    expect(deal(3).isLegal(wholeRun), isFalse);
    expect(deal(3).isLegal(const Move(8, 10, 3)), isTrue);
    expect(deal(3).isLegal(const Move(8, 3)), isFalse, reason: 'no 4th cell');
    final g = deal(4);
    expect(g.play(const Move(11, 0)), isTrue);
    expect(g.isLegal(wholeRun), isFalse, reason: 'a cell is in use');
  });

  test('Spider puts away a finished run and needs full columns to deal', () {
    final info = infoOf('spider');
    const rules = {'suits': 1, 'dealEmpty': 0};
    final deck = info.deck(rules);
    final g = info.create(deck, rules);
    final free = List.of(deck);
    PlayingCard takeRank(int rank) {
      final card = free.firstWhere((c) => c.rank == rank);
      free.remove(card);
      return card;
    }

    final runTop = [for (var r = 13; r >= 2; r--) takeRank(r)];
    final ace = takeRank(1);
    for (final pile in g.piles) {
      pile.clear();
    }
    g.faceDownCounts.fillRange(0, g.pileCount, 0);
    g.piles[9].addAll(runTop);
    g.piles[10].add(ace);
    g.piles[0].addAll(free.take(10));
    expect(g.isLegal(const Move(0, 9, 10)), isFalse);
    expect(g.play(const Move(10, 9)), isTrue);
    expect(g.piles[9], isEmpty);
    expect(g.piles[1], hasLength(13));
  });

  test('Pyramid only pairs open cards that add up to 13', () {
    final g = infoOf('pyramid').tutorialGame();
    expect(g.isLegal(const Move(22, 21)), isTrue, reason: 'either way round');
    expect(g.isLegal(const Move(15, 16)), isFalse, reason: 'covered');
    expect(g.isLegal(const Move(23, 30)), isTrue, reason: 'king');
    expect(g.isLegal(const Move(21, 30)), isFalse, reason: 'not a king');
  });

  test('Golf and TriPeaks settings decide what goes on a king', () {
    Solitaire golf(int kings) => infoOf('golf').create(
      arrangedDeal({
        4: PlayingCard.of(Suit.spades, 12),
        9: PlayingCard.of(Suit.spades, 1),
        35: PlayingCard.of(Suit.hearts, 13),
      }),
      {'kings': kings},
    );
    const queen = Move(0, 8);
    const ace = Move(1, 8);
    expect(
      [
        for (final k in [0, 1, 2]) golf(k).isLegal(queen),
      ],
      [false, true, true],
    );
    expect(
      [
        for (final k in [0, 1, 2]) golf(k).isLegal(ace),
      ],
      [false, false, true],
    );
    for (final wrap in [0, 1]) {
      final peaks = infoOf('tripeaks').create(
        arrangedDeal({
          18: PlayingCard.of(Suit.spades, 1),
          28: PlayingCard.of(Suit.hearts, 13),
        }),
        {'wrap': wrap, 'open': 0},
      );
      expect(peaks.isLegal(const Move(18, 29)), wrap == 1);
    }
  });

  test('Yukon moves a card with everything on top of it', () {
    final g = infoOf('yukon').tutorialGame();
    final group = layoutOf(g)[5].sublist(1);
    expect(g.play(const Move(5, 4, 5)), isTrue);
    expect(layoutOf(g)[4].sublist(1), group);
    expect(g.faceDown(5), 0);
  });
}
