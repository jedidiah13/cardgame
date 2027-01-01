import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'cards/appearance.dart';
import 'cards/appearance_screen.dart';
import 'cards/card_view.dart';
import 'cards/playing_card.dart';
import 'engine/game_info.dart';
import 'engine/game_screen.dart';
import 'engine/settings_screen.dart';
import 'games/all.dart';
import 'stats.dart';
import 'store.dart';

const _lastGameKey = 'lastGame';

/// Opens a game, and remembers it as the last one played.
Route<void> gameRoute(GameInfo info, Store store) {
  store.write(_lastGameKey, {'id': info.id});
  return MaterialPageRoute<void>(
    builder: (_) => GameScreen(info: info, store: store),
  );
}

/// The game played last, or null if there wasn't one.
Future<GameInfo?> lastGame(Store store) async {
  // Before version 1.2.0 Klondike was the only game, so it wasn't recorded.
  final id = (await store.read(_lastGameKey))?['id'] ?? 'klondike';
  return allGames.where((g) => g.id == id).firstOrNull;
}

/// Whether [info] has a game that was started and not finished.
Future<bool> isUnfinished(GameInfo info, Store store) async {
  final saved = await store.read('${info.id}.game');
  if (saved == null) return false;
  final game = info.fromJson(saved['game'] as Map<String, dynamic>);
  return game.canUndo && !game.isWon;
}

/// The list of games.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});

  final Store store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Map<String, String> _status = {};

  // Runs at the start and again on coming back from a game, which can change
  // what the list says about it.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) ?? false) _refresh();
  }

  Future<void> _refresh() async {
    final status = <String, String>{};
    for (final info in allGames) {
      try {
        final saved = await widget.store.read('${info.id}.stats');
        final stats = saved == null ? GameStats() : GameStats.fromJson(saved);
        status[info.id] = [
          if (await isUnfinished(info, widget.store)) 'Game in progress',
          if (stats.played > 0) 'Won ${stats.won} of ${stats.played}',
        ].join(' · ');
      } catch (error) {
        debugPrint('Ignoring unreadable ${info.id} data: $error');
      }
    }
    if (mounted) setState(() => _status.addAll(status));
  }

  void _open(Widget screen) => unawaited(
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Games'),
      actions: [
        IconButton(
          tooltip: 'Colors',
          icon: const Icon(Icons.palette_outlined),
          onPressed: () => _open(const AppearanceScreen()),
        ),
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => _open(const AppSettingsScreen()),
        ),
      ],
    ),
    body: SafeArea(
      child: GridView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 480,
          mainAxisExtent: 56 + MediaQuery.textScalerOf(context).scale(44),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        children: [
          for (final info in allGames)
            _GameTile(
              info: info,
              status: _status[info.id] ?? '',
              onTap: () => unawaited(
                Navigator.of(context).push(gameRoute(info, widget.store)),
              ),
            ),
        ],
      ),
    ),
  );
}

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.info,
    required this.status,
    required this.onTap,
  });

  final GameInfo info;
  final String status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            _Emblem(info.emblem),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.name,
                      maxLines: 1,
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      info.tagline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (status.isNotEmpty)
                      Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three fanned cards on a patch of the player's table.
class _Emblem extends StatelessWidget {
  const _Emblem(this.cards);
  final List<PlayingCard> cards;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 112,
      height: double.infinity,
      color: AppearanceScope.of(context).table.color,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (final (i, card) in cards.indexed)
            Transform.translate(
              offset: Offset((i - 1) * 24, (i - 1).abs() * 4),
              child: Transform.rotate(
                angle: (i - 1) * 0.16,
                child: SizedBox(
                  width: 46,
                  height: 65,
                  child: CardView(card: card, faceUp: true),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
