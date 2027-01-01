import 'dart:convert';
import 'dart:math';

import 'package:cardgame/cards/playing_card.dart';
import 'package:cardgame/klondike/game.dart';
import 'package:cardgame/klondike/settings.dart';
import 'package:cardgame/main.dart';
import 'package:cardgame/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class MemoryStore implements Store {
  final data = <String, String>{};

  @override
  Future<Map<String, dynamic>?> read(String key) async =>
      data[key] == null ? null : jsonDecode(data[key]!) as Map<String, dynamic>;

  @override
  Future<void> write(String key, Map<String, Object> value) async =>
      data[key] = jsonEncode(value);

  KlondikeGame get game => KlondikeGame.fromJson(
    (jsonDecode(data['klondike.game']!) as Map)['game'] as Map<String, dynamic>,
  );

  void put(KlondikeGame game, [KlondikeSettings? settings]) {
    data['klondike.game'] = jsonEncode({
      'game': game.toJson(),
      'undosUsed': 0,
      'seconds': 5,
    });
    if (settings != null) {
      data['klondike.settings'] = jsonEncode(settings.toJson());
    }
  }
}

/// A red seven on the first column and a black six on the second.
KlondikeGame sevenAndSix() {
  final front = [
    PlayingCard.of(Suit.hearts, 7),
    PlayingCard.of(Suit.spades, 13),
    PlayingCard.of(Suit.clubs, 6),
  ];
  return KlondikeGame([
    ...front,
    ...fullDeck().where((c) => !front.contains(c)),
  ], const KlondikeRules());
}

Finder cardFinder(PlayingCard card) => find.byKey(ValueKey(card));

void main() {
  Future<void> open(WidgetTester tester, Store store) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(CardGameApp(store: store));
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets('drag moves a card, a bad drop returns it', (tester) async {
    final store = MemoryStore()..put(sevenAndSix());
    await open(tester, store);
    final six = cardFinder(PlayingCard.of(Suit.clubs, 6));
    final seven = cardFinder(PlayingCard.of(Suit.hearts, 7));
    final start = tester.getCenter(six);

    await tester.dragFrom(start, const Offset(150, 200));
    await tester.pumpAndSettle();
    expect(tester.getCenter(six), start);
    expect(store.game.moveCount, 0);

    await tester.dragFrom(start, tester.getCenter(seven) - start);
    await tester.pumpAndSettle();
    expect(store.game.moves, [const Move(7, 6)]);
    expect(tester.getTopLeft(six).dx, tester.getTopLeft(seven).dx);
  });

  testWidgets('tap moves a card, undo returns it, and limits hold', (
    tester,
  ) async {
    final store = MemoryStore()
      ..put(sevenAndSix(), KlondikeSettings(undoLimit: 3));
    await open(tester, store);
    final six = cardFinder(PlayingCard.of(Suit.clubs, 6));
    for (var left = 3; left > 0; left--) {
      await tester.tap(six);
      await tester.pumpAndSettle();
      expect(store.game.moveCount, 1);
      await tester.tap(find.text('Undo ($left)'));
      await tester.pumpAndSettle();
      expect(store.game.moveCount, 0);
    }
    await tester.tap(six);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo (0)'));
    await tester.pumpAndSettle();
    expect(store.game.moveCount, 1);
  });

  testWidgets('tapping the stock draws and then turns the waste over', (
    tester,
  ) async {
    final store = MemoryStore()..put(sevenAndSix());
    await open(tester, store);
    final at = tester.getCenter(find.byKey(const ValueKey('slot0')));
    for (var i = 0; i < 24; i++) {
      await tester.tapAt(at);
      await tester.pumpAndSettle();
    }
    expect(store.game.pile(waste), hasLength(24));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(store.game.pile(stock), hasLength(24));
  });

  testWidgets('finish button wins the game', (tester) async {
    final game = KlondikeGame.winnable(const KlondikeRules(), Random(1))!;
    while (game.finishingMoves() == null) {
      game.play(game.hint()!);
    }
    await open(tester, MemoryStore()..put(game));
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('You won!'), findsOneWidget);
    await tester.tap(find.text('Deal again'));
    await tester.pumpAndSettle();
    expect(find.text('Moves 0'), findsOneWidget);
  });

  testWidgets('settings change the next deal and are saved', (tester) async {
    final store = MemoryStore()..put(sevenAndSix());
    await open(tester, store);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(store.game.rules.drawCount, 3);
    expect(store.game.rules.maxPasses, 3);
    expect(find.text('Hint'), findsNothing);
    expect(find.textContaining('Undo'), findsNothing);
    expect(find.text('Passes left 3'), findsOneWidget);
  });

  testWidgets('new rules leave a game in progress alone', (tester) async {
    final game = sevenAndSix()..play(Move.draw);
    final store = MemoryStore()..put(game);
    await open(tester, store);
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();
    expect(store.game.deal, game.deal);
    expect(store.game.rules.drawCount, 1);
  });

  testWidgets('moves safe cards up on its own when asked', (tester) async {
    final ace = PlayingCard.of(Suit.hearts, 1);
    final game = KlondikeGame([
      PlayingCard.of(Suit.spades, 9),
      ace,
      PlayingCard.of(Suit.clubs, 4),
      ...fullDeck().where(
        (c) => ![
          ace,
          PlayingCard.of(Suit.spades, 9),
          PlayingCard.of(Suit.clubs, 4),
        ].contains(c),
      ),
    ], const KlondikeRules());
    final store = MemoryStore()
      ..put(game, const KlondikeSettings(autoFoundation: true));
    await open(tester, store);
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('slot0'))));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(
      store.game.moves.skip(1).every((m) => m.auto && isFoundation(m.to)),
      isTrue,
    );
    expect(store.game.foundationMove(safeOnly: true), isNull);
  });

  testWidgets('a damaged save starts a new game', (tester) async {
    final store = MemoryStore()..data['klondike.game'] = '{"game": 3}';
    await open(tester, store);
    expect(find.text('Moves 0'), findsOneWidget);
  });

  testWidgets('fits small, wide and large-text screens', (tester) async {
    for (final size in const [
      Size(320, 560),
      Size(740, 360),
      Size(1000, 700),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        CardGameApp(key: UniqueKey(), store: MemoryStore()),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$size settings');
    }
  });

  test('settings survive saving, and presets are recognized', () {
    for (final d in Difficulty.values) {
      final s = const KlondikeSettings(leftHanded: true).withDifficulty(d);
      final loaded = KlondikeSettings.fromJson(
        jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
      );
      expect(loaded.toJson(), s.toJson());
      if (d != Difficulty.custom) expect(loaded.difficulty, d);
    }
    expect(const KlondikeSettings(drawCount: 3).difficulty, Difficulty.custom);
  });
}
