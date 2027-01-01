import 'package:material_ui/material_ui.dart';

import 'stats.dart';
import 'widgets.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({
    super.key,
    required this.gameName,
    required this.stats,
    required this.levels,
    required this.onReset,
  });

  final String gameName;
  final GameStats stats;

  /// Level names as stored in the stats, with the labels to show for them.
  final Map<String, String> levels;
  final VoidCallback onReset;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late GameStats _stats = widget.stats;

  Future<void> _reset() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Reset ${widget.gameName} stats?'),
        content: const Text("This can't be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    widget.onReset();
    setState(() => _stats = GameStats());
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    final fastest = s.fastestSeconds;
    final tiles = [
      ('Games played', '${s.played}'),
      (
        'Games won',
        s.played == 0 ? '–' : '${(100 * s.won / s.played).round()}%',
      ),
      ('Current win streak', '${s.streak}'),
      ('Longest win streak', '${s.bestStreak}'),
      ('Fastest win', fastest == null ? '–' : formatTime(fastest)),
      ('Fewest moves to win', '${s.fewestMoves ?? '–'}'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text('${widget.gameName} stats')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              spacing: 12,
              children: [
                for (var i = 0; i < tiles.length; i += 2)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [
                        for (final (label, value) in tiles.getRange(i, i + 2))
                          Expanded(child: _Tile(label, value)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SectionHeading('Wins by difficulty'),
          for (final MapEntry(key: level, value: label)
              in widget.levels.entries)
            _LevelRow(label, s.wonAt(level), s.playedAt(level)),
          const Note(
            'A game counts once you make a move. Leaving it for a new deal, or '
            'restarting it, counts as a loss.',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: OutlinedButton(
              onPressed: s.played == 0 ? null : _reset,
              child: const Text('Reset stats'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: theme.textTheme.headlineMedium),
            Text(label, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _LevelRow extends StatelessWidget {
  const _LevelRow(this.label, this.won, this.played);
  final String label;
  final int won;
  final int played;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        spacing: 6,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text(label), Text('$won of $played')],
          ),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: played == 0 ? 0 : won / played,
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ],
      ),
    ),
  );
}
