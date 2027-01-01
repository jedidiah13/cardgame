import 'package:material_ui/material_ui.dart';

import 'settings.dart';

class KlondikeSettingsScreen extends StatefulWidget {
  const KlondikeSettingsScreen({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  final KlondikeSettings initial;
  final ValueChanged<KlondikeSettings> onChanged;

  @override
  State<KlondikeSettingsScreen> createState() => _KlondikeSettingsScreenState();
}

class _KlondikeSettingsScreenState extends State<KlondikeSettingsScreen> {
  late KlondikeSettings _settings = widget.initial;

  void _set(KlondikeSettings settings) {
    setState(() => _settings = settings);
    widget.onChanged(settings);
  }

  @override
  Widget build(BuildContext context) {
    final s = _settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Klondike settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const _Heading('Difficulty'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DifficultyPicker(
              value: s.difficulty,
              onChanged: (d) => _set(s.withDifficulty(d)),
            ),
          ),
          const _Note(
            'Pick a level, or change anything below to make your own. '
            'Changes to the cards and rules start with your next deal.',
          ),
          const _Heading('Cards and rules'),
          _Choice(
            title: 'Cards drawn at a time',
            value: s.drawCount,
            options: const {1: '1', 3: '3'},
            onChanged: (v) => _set(s.copyWith(drawCount: v)),
          ),
          _Choice(
            title: 'Times through the stock',
            value: s.maxPasses,
            options: const {0: 'No limit', 3: '3', 1: '1'},
            onChanged: (v) => _set(s.copyWith(maxPasses: v)),
          ),
          SwitchListTile(
            title: const Text('Winnable deals only'),
            subtitle: const Text('Deals the app has already solved'),
            value: s.winnableDeals,
            onChanged: (v) => _set(s.copyWith(winnableDeals: v)),
          ),
          SwitchListTile(
            title: const Text('Any card in an empty column'),
            subtitle: const Text('Normally only a king can go there'),
            value: s.anyCardOnEmpty,
            onChanged: (v) => _set(s.copyWith(anyCardOnEmpty: v)),
          ),
          const _Heading('Help'),
          _Choice(
            title: 'Undos per game',
            value: s.undoLimit ?? -1,
            options: const {-1: 'No limit', 3: '3', 0: 'None'},
            onChanged: (v) =>
                _set(s.copyWith(undoLimit: () => v < 0 ? null : v)),
          ),
          SwitchListTile(
            title: const Text('Hints'),
            value: s.hints,
            onChanged: (v) => _set(s.copyWith(hints: v)),
          ),
          const _Heading('Comfort'),
          SwitchListTile(
            title: const Text('Move cards up automatically'),
            subtitle: const Text(
              'Sends a card to the foundations once you no longer need it',
            ),
            value: s.autoFoundation,
            onChanged: (v) => _set(s.copyWith(autoFoundation: v)),
          ),
          SwitchListTile(
            title: const Text('Left-handed layout'),
            subtitle: const Text('Puts the stock on the left'),
            value: s.leftHanded,
            onChanged: (v) => _set(s.copyWith(leftHanded: v)),
          ),
          SwitchListTile(
            title: const Text('Show time'),
            value: s.showTime,
            onChanged: (v) => _set(s.copyWith(showTime: v)),
          ),
          SwitchListTile(
            title: const Text('Show moves'),
            value: s.showMoves,
            onChanged: (v) => _set(s.copyWith(showMoves: v)),
          ),
        ],
      ),
    );
  }
}

/// Easy, Normal and Hard. Custom shows as none of them chosen.
class DifficultyPicker extends StatelessWidget {
  const DifficultyPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final Difficulty value;
  final ValueChanged<Difficulty> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<Difficulty>(
    showSelectedIcon: false,
    emptySelectionAllowed: true,
    segments: [
      for (final d in Difficulty.values)
        if (d != Difficulty.custom)
          ButtonSegment(value: d, label: Text(d.label)),
    ],
    selected: {if (value != Difficulty.custom) value},
    onSelectionChanged: (chosen) {
      if (chosen.isNotEmpty) onChanged(chosen.first);
    },
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String title;
  final int value;
  final Map<int, String> options;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodyLarge),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (final MapEntry(:key, :value) in options.entries)
                ButtonSegment(value: key, label: Text(value)),
            ],
            selected: {value},
            onSelectionChanged: (chosen) => onChanged(chosen.first),
          ),
        ),
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}
