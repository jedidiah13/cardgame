import 'package:cardgame/klondike/game.dart';
import 'package:cardgame/klondike/tutorial.dart';
import 'package:cardgame/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'klondike_screen_test.dart' show MemoryStore, openMenu;

void main() {
  test('every step is legal, and a tap makes that exact move', () {
    final game = tutorialGame();
    for (final step in tutorialSteps) {
      final move = step.move;
      if (move == null) continue;
      if (move.from != stock) {
        expect(game.bestMoveFrom(move.from, move.count), move);
      }
      expect(game.play(move), isTrue, reason: step.text);
    }
  });

  testWidgets('can be followed by playing, or by being shown', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    await tester.pumpWidget(CardGameApp(store: store));
    await tester.pumpAndSettle();
    await openMenu(tester, 'How to play');
    await tester.tap(find.text('Play a guided game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // A legal move that isn't this step is explained and not made.
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('slot0'))));
    await tester.pumpAndSettle();
    expect(find.textContaining("isn't this step"), findsOneWidget);
    expect(find.text('Step 2 of 10'), findsOneWidget);

    await tester.tap(
      find.byKey(ValueKey(tutorialGame().pile(firstColumn + 1).last)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Step 3 of 10'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 10'), findsOneWidget);

    while (find.text('Show me').evaluate().isNotEmpty) {
      await tester.tap(find.text('Show me'));
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pumpAndSettle();
    }
    expect(find.text('Step 9 of 10'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Play a guided game'), findsOneWidget);
    expect(store.data['klondike.stats'], isNull);
    expect(store.game.moveCount, 0);
  });
}
