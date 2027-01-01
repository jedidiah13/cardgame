import '../engine/game_info.dart';
import 'freecell.dart';
import 'klondike.dart';
import 'peaks_and_golf.dart';
import 'pyramid.dart';
import 'spider.dart';
import 'yukon.dart';

/// Every game in the app, in the order they are listed.
const List<GameInfo> allGames = [
  KlondikeInfo(),
  SpiderInfo(),
  FreeCellInfo(),
  PyramidInfo(),
  TriPeaksInfo(),
  GolfInfo(),
  YukonInfo(),
];
