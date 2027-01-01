import 'dart:convert';

import 'package:cardgame/background.dart';
import 'package:cardgame/engine/game_info.dart';
import 'package:cardgame/engine/options.dart';
import 'package:cardgame/engine/solitaire.dart';
import 'package:cardgame/games/all.dart';
import 'package:cardgame/main.dart';
import 'package:cardgame/stats.dart';
import 'package:cardgame/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class MemoryStore implements Store {
  final data = <String, String>{};

  @override
  Future<Map<String, dynamic>?> read(String key) async =>
      data[key] == null ? null : json(key);

  @override
  Future<void> write(String key, Map<String, Object> value) async =>
      data[key] = jsonEncode(value);

  Map<String, dynamic> json(String key) =>
      jsonDecode(data[key]!) as Map<String, dynamic>;

  Solitaire game(GameInfo info) =>
      info.fromJson(json('${info.id}.game')['game'] as Map<String, dynamic>);

  GameStats stats(GameInfo info) =>
      GameStats.fromJson(json('${info.id}.stats'));

  /// Saves a game and makes it the one the app opens with.
  void put(GameInfo info, Solitaire game, [OptionValues? options]) {
    final values = (options ?? info.optionsFrom()).toJson();
    data['${info.id}.game'] = jsonEncode({
      'game': game.toJson(),
      'dealt': values,
      'undosUsed': 0,
      'seconds': 5,
    });
    data['${info.id}.settings'] = jsonEncode(values);
    data['lastGame'] = jsonEncode({'id': info.id});
    data['preferences'] = jsonEncode({'openWith': 'lastGame'});
  }
}

GameInfo infoOf(String id) => allGames.singleWhere((g) => g.id == id);

/// Every card's id, pile by pile.
List<List<int>> layoutOf(Solitaire g) => [
  for (final pile in g.piles) [for (final c in pile) c.id],
];

Future<void> openApp(
  WidgetTester tester,
  Store store, {
  Size size = const Size(360, 740),
}) async {
  useIsolates = false;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(CardGameApp(key: UniqueKey(), store: store));
  await tester.pumpAndSettle();
}

Future<void> openMenu(WidgetTester tester, String item) async {
  await tester.tap(find.text('Menu'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

Finder slot(int pile) => find.byKey(ValueKey('slot$pile'));
Finder topOf(Solitaire game, int pile) =>
    find.byKey(ValueKey(game.piles[pile].last));
