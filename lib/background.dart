import 'package:flutter/foundation.dart';

import 'engine/game_info.dart';
import 'engine/options.dart';
import 'engine/solitaire.dart';
import 'engine/solver.dart';

/// Searches can take a moment, so they run away from the screen's own thread.
/// Tests turn this off.
bool useIsolates = true;

Future<R> _run<Q, R>(R Function(Q) work, Q input) =>
    useIsolates ? compute(work, input) : Future.value(work(input));

Solution _hint(Solitaire game) => game.hint();
Future<Solution> findHint(Solitaire game) => _run(_hint, game.copyPiles());

Solitaire? _winnable((GameInfo, OptionValues) input) =>
    input.$1.winnable(input.$2);
Future<Solitaire?> findWinnable(GameInfo info, OptionValues values) =>
    _run(_winnable, (info, values));
