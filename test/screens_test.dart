import 'dart:convert';
import 'dart:math';

import 'package:cardgame/cards/appearance.dart';
import 'package:cardgame/cards/playing_card.dart';
import 'package:cardgame/engine/celebration.dart';
import 'package:cardgame/engine/game_info.dart';
import 'package:cardgame/engine/move.dart';
import 'package:cardgame/engine/options.dart';
import 'package:cardgame/engine/solitaire.dart';
import 'package:cardgame/games/all.dart';
import 'package:cardgame/preferences.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

final klondike = infoOf('klondike');
final _seven = PlayingCard.of(Suit.hearts, 7);
final _six = PlayingCard.of(Suit.clubs, 6);

/// A red seven on the first column and a black six on the second.
Solitaire sevenAndSix() => klondike.create(
  arrangedDeal({0: _seven, 1: PlayingCard.of(Suit.spades, 13), 2: _six}),
  const {'draw': 1, 'passes': 0, 'anyEmpty': 0},
);

void main() {
  testWidgets('drag moves a card, a bad drop returns it', (tester) async {
    final store = MemoryStore()..put(klondike, sevenAndSix());
    await openApp(tester, store);
    final six = find.byKey(ValueKey(_six));
    final seven = find.byKey(ValueKey(_seven));
    final start = tester.getCenter(six);

    await tester.dragFrom(start, const Offset(150, 200));
    await tester.pumpAndSettle();
    expect(tester.getCenter(six), start);
    expect(store.game(klondike).moveCount, 0);

    await tester.dragFrom(start, tester.getCenter(seven) - start);
    await tester.pumpAndSettle();
    expect(store.game(klondike).moves, [const Move(7, 6)]);
    expect(tester.getTopLeft(six).dx, tester.getTopLeft(seven).dx);
  });

  testWidgets('undo returns a card until the limit is used up', (tester) async {
    final store = MemoryStore()
      ..put(
        klondike,
        sevenAndSix(),
        klondike.optionsFrom().changed({'undoLimit': 3}),
      );
    await openApp(tester, store);
    final six = find.byKey(ValueKey(_six));
    for (var left = 3; left > 0; left--) {
      await tester.tap(six);
      await tester.pumpAndSettle();
      expect(store.game(klondike).moveCount, 1);
      await tester.tap(find.text('Undo ($left)'));
      await tester.pumpAndSettle();
      expect(store.game(klondike).moveCount, 0);
    }
    await tester.tap(six);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo (0)'));
    await tester.pumpAndSettle();
    expect(store.game(klondike).moveCount, 1);
  });

  testWidgets('finish wins, celebrates, counts the win and deals again', (
    tester,
  ) async {
    final game = klondike.winnable(klondike.optionsFrom(), Random(1))!;
    while (game.finishingMoves() == null) {
      game.play(game.hint().moves!.first);
    }
    final store = MemoryStore()..put(klondike, game);
    await openApp(tester, store);
    await tester.tap(find.text('Finish'));
    while (find.byType(Celebration).evaluate().isEmpty) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('You won!'), findsNothing);
    await tester.tap(find.byType(Celebration));
    await tester.pumpAndSettle();
    expect(find.text('You won!'), findsOneWidget);
    await tester.tap(find.text('Deal again'));
    await tester.pumpAndSettle();
    expect(find.text('Moves 0'), findsOneWidget);
    final stats = store.stats(klondike);
    expect((stats.played, stats.won, stats.streak), (1, 1, 1));
  });

  testWidgets('leaving a started game is a loss, an untouched one is not', (
    tester,
  ) async {
    final store = MemoryStore()..put(klondike, sevenAndSix());
    await openApp(tester, store);
    Future<void> dealNew() async {
      await tester.tap(find.text('New'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deal new cards'));
      await tester.pumpAndSettle();
    }

    await dealNew();
    expect(store.data['klondike.stats'], isNull);
    await tester.tapAt(tester.getCenter(slot(0)));
    await tester.pumpAndSettle();
    await dealNew();
    expect(store.stats(klondike).playedAt('normal'), 1);
    expect(store.stats(klondike).won, 0);

    await openMenu(tester, 'Stats');
    expect(find.text('0 of 1'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Reset stats'), 200);
    await tester.tap(find.text('Reset stats'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(store.stats(klondike).played, 0);
  });

  testWidgets('new settings wait for the next deal once a game has started', (
    tester,
  ) async {
    Future<void> chooseHard() async {
      await openMenu(tester, 'Settings');
      await tester.tap(find.text('Hard'));
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    final store = MemoryStore()
      ..put(klondike, sevenAndSix()..play(const Move(0, 1)));
    await openApp(tester, store);
    await chooseHard();
    expect(find.text('Hint'), findsOneWidget);
    expect(store.game(klondike).options['draw'], 1);

    store.put(klondike, sevenAndSix());
    await openApp(tester, store);
    await chooseHard();
    expect(find.text('Hint'), findsNothing);
    expect(find.textContaining('Undo'), findsNothing);
    expect(find.text('Passes left 3'), findsOneWidget);
  });

  testWidgets('moves safe cards up on its own when asked', (tester) async {
    final game = klondike.create(
      arrangedDeal({2: PlayingCard.of(Suit.hearts, 1)}),
      const {'draw': 1, 'passes': 0, 'anyEmpty': 0},
    );
    final store = MemoryStore()..put(klondike, game);
    store.data['preferences'] = jsonEncode({
      'openWith': 'lastGame',
      'autoFoundation': true,
    });
    await openApp(tester, store);
    await tester.tapAt(tester.getCenter(slot(0)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    final after = store.game(klondike);
    expect(after.moveCount, greaterThan(1));
    expect(after.moves.skip(1).every((m) => m.auto), isTrue);
    expect(after.safeMove(), isNull);
  });

  testWidgets('Pyramid asks which match to use when there are two', (
    tester,
  ) async {
    final pyramid = infoOf('pyramid');
    final game = pyramid.create(
      arrangedDeal({
        21: PlayingCard.of(Suit.spades, 10),
        22: PlayingCard.of(Suit.hearts, 3),
        23: PlayingCard.of(Suit.clubs, 3),
      }),
      const {'passes': 3},
    );
    final store = MemoryStore()..put(pyramid, game);
    await openApp(tester, store);
    await tester.tap(topOf(game, 21));
    await tester.pumpAndSettle();
    expect(store.game(pyramid).moveCount, 0);
    await tester.tap(topOf(game, 23));
    await tester.pumpAndSettle();
    expect(store.game(pyramid).moves, [const Move(21, 23)]);
  });

  testWidgets('opens the list, an unfinished game or the last game', (
    tester,
  ) async {
    Future<void> openWith(MemoryStore store, OpenWith choice) async {
      store.data['preferences'] = jsonEncode({'openWith': choice.name});
      await openApp(tester, store);
    }

    final list = find.text('Games');
    await openApp(tester, MemoryStore());
    expect(list, findsOneWidget);

    final store = MemoryStore()..put(klondike, sevenAndSix());
    await openWith(store, OpenWith.unfinished);
    expect(list, findsOneWidget, reason: 'no move made yet');
    await openWith(store, OpenWith.lastGame);
    expect(list, findsNothing);

    store.put(klondike, sevenAndSix()..play(const Move(0, 1)));
    await openWith(store, OpenWith.unfinished);
    expect(list, findsNothing);
    await openMenu(tester, 'All games');
    expect(list, findsOneWidget);
    expect(find.text('Game in progress'), findsOneWidget);
    await openWith(store, OpenWith.list);
    expect(list, findsOneWidget);
  });

  testWidgets('keeps the game and preferences of version 1.1.0', (
    tester,
  ) async {
    final store = MemoryStore();
    final old = (sevenAndSix()..play(const Move(7, 6))).toJson();
    old['rules'] = {'draw': 1, 'passes': 0, 'anyEmpty': false};
    final settings = {
      'draw': 1,
      'passes': 0,
      'anyEmpty': false,
      'winnable': false,
      'undoLimit': -1,
      'hints': true,
      'autoFoundation': false,
      'showTime': false,
      'showMoves': true,
      'leftHanded': true,
    };
    store.data['klondike.settings'] = jsonEncode(settings);
    store.data['klondike.game'] = jsonEncode({
      'game': old,
      'dealt': settings,
      'undosUsed': 2,
      'seconds': 65,
    });
    await openApp(tester, store);
    expect(find.text('Moves 1'), findsOneWidget);
    expect(find.text('1:05'), findsNothing, reason: 'time was hidden');
    expect(tester.getCenter(slot(0)).dx, lessThan(100), reason: 'left-handed');
  });

  testWidgets('plays sounds on Android unless they are off', (tester) async {
    final played = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('cardgame/sounds'),
      (call) async => played.add(call.arguments),
    );
    final store = MemoryStore()..put(klondike, sevenAndSix());
    await openApp(tester, store);
    await tester.tapAt(tester.getCenter(slot(0)));
    await tester.pumpAndSettle();
    expect(played, ['draw']);

    store.data['preferences'] = jsonEncode({
      'openWith': 'lastGame',
      'sounds': false,
    });
    await openApp(tester, store);
    await tester.tapAt(tester.getCenter(slot(0)));
    await tester.pumpAndSettle();
    expect(played, ['draw']);
  });

  testWidgets('colors apply, are saved, and clashing ones are blocked', (
    tester,
  ) async {
    final store = MemoryStore()..put(klondike, sevenAndSix());
    await openApp(tester, store);
    await openMenu(tester, 'Colors');
    Future<void> pick(String name) async {
      final swatch = find.byKey(ValueKey(name));
      await tester.scrollUntilVisible(swatch, 100);
      await tester.ensureVisible(swatch);
      await tester.pumpAndSettle();
      await tester.tap(swatch);
      await tester.pumpAndSettle();
    }

    await pick('table blue');
    await pick('red blue');
    expect(store.json('appearance')['redSuits'], 'blue');
    await pick('black blue');
    expect(store.json('appearance')['blackSuits'], 'black');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      TableColor.blue.color,
    );
  });

  testWidgets('a damaged save starts a new game', (tester) async {
    final store = MemoryStore()..put(klondike, sevenAndSix());
    store.data['klondike.game'] = '{"game": 3}';
    await openApp(tester, store);
    expect(find.text('Moves 0'), findsOneWidget);
  });

  for (final info in allGames) {
    testWidgets('${info.name} guided game can be followed to the end', (
      tester,
    ) async {
      final store = MemoryStore()
        ..put(info, info.shuffled(info.optionsFrom(), Random(1)));
      await openApp(tester, store);
      await openMenu(tester, 'How to play');
      await tester.tap(find.text('Play a guided game'));
      await tester.pumpAndSettle();
      for (var i = 0; find.text('Done').evaluate().isEmpty; i++) {
        expect(i, lessThan(20));
        final next = find.text('Next');
        if (next.evaluate().isNotEmpty) {
          await tester.tap(next);
        } else {
          await tester.tap(find.text('Show me'));
          await tester.pump(const Duration(milliseconds: 1300));
        }
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(store.data['${info.id}.stats'], isNull);
      expect(store.game(info).moveCount, 0);
    });

    testWidgets('${info.name} gives a hint, and fits every screen', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      for (final size in const [
        Size(320, 560),
        Size(740, 360),
        Size(1000, 700),
      ]) {
        final game = info.shuffled(info.optionsFrom(), Random(3));
        final store = MemoryStore()..put(info, game);
        await openApp(tester, store, size: size);
        expect(tester.takeException(), isNull, reason: '$size');
        for (final pile in game.piles) {
          for (final card in pile) {
            final box = tester.getRect(find.byKey(ValueKey(card)));
            expect(
              (Offset.zero & size).inflate(0.1).contains(box.topLeft) &&
                  (Offset.zero & size).inflate(0.1).contains(box.bottomRight),
              isTrue,
              reason: '${card.name} at $box on $size',
            );
          }
        }
        await tester.tap(find.text('Hint'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 3));
        for (final screen in ['How to play', 'Stats', 'Colors', 'Settings']) {
          // Messages must not cover the buttons.
          await openMenu(tester, screen);
          expect(tester.takeException(), isNull, reason: '$size $screen');
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
        await openMenu(tester, 'All games');
        expect(tester.takeException(), isNull, reason: '$size list');
      }
    });
  }

  test('each game has its own saved data', () {
    expect({for (final g in allGames) g.id}, hasLength(allGames.length));
    for (final info in allGames) {
      expect(
        info.difficultyOf(
          info.withDifficulty(info.optionsFrom(), Difficulty.easy),
        ),
        Difficulty.easy,
      );
    }
  });
}
