import 'package:material_ui/material_ui.dart';

import '../preferences.dart';
import '../widgets.dart';
import 'game_info.dart';
import 'options.dart';

/// Settings for one game, followed by the ones shared by every game.
class GameSettingsScreen extends StatefulWidget {
  const GameSettingsScreen({
    super.key,
    required this.info,
    required this.initial,
    required this.onChanged,
  });

  final GameInfo info;
  final OptionValues initial;
  final ValueChanged<OptionValues> onChanged;

  @override
  State<GameSettingsScreen> createState() => _GameSettingsScreenState();
}

class _GameSettingsScreenState extends State<GameSettingsScreen> {
  late OptionValues _values = widget.initial;

  void _set(OptionValues values) {
    setState(() => _values = values);
    widget.onChanged(values);
  }

  Widget _option(Option option) {
    final choices = option.choices;
    final value = _values[option.key];
    return choices == null
        ? SwitchListTile(
            title: Text(option.title),
            subtitle: option.detail == null ? null : Text(option.detail!),
            value: value == 1,
            onChanged: (on) => _set(_values.changed({option.key: on ? 1 : 0})),
          )
        : _Choice(
            title: option.title,
            detail: option.detail,
            value: value,
            options: choices,
            onChanged: (v) => _set(_values.changed({option.key: v})),
          );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${widget.info.name} settings')),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const SectionHeading('Difficulty'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DifficultyPicker(
            value: widget.info.difficultyOf(_values),
            onChanged: (d) => _set(widget.info.withDifficulty(_values, d)),
          ),
        ),
        const Note(
          'Pick a level, or change anything below to make your own. '
          'Changes to the rules and help start with your next deal.',
        ),
        const SectionHeading('Cards and rules'),
        for (final option in widget.info.ruleOptions) _option(option),
        _option(winnableOption),
        const SectionHeading('Help'),
        for (final option in helpOptions) _option(option),
        ...preferenceTiles(
          context,
          withFoundations: widget.info.hasFoundations,
        ),
      ],
    ),
  );
}

/// The settings shared by every game, on a screen of their own.
class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        ...preferenceTiles(context, withFoundations: true),
        const Note(
          "Difficulty is set for each game, in that game's own settings.",
        ),
      ],
    ),
  );
}

List<Widget> preferenceTiles(
  BuildContext context, {
  required bool withFoundations,
}) {
  final controller = PreferencesScope.controllerOf(context);
  final prefs = controller.value;
  return [
    const SectionHeading('All games'),
    SwitchListTile(
      title: const Text('Sound effects'),
      value: prefs.sounds,
      onChanged: (v) => controller.choose(prefs.copyWith(sounds: v)),
    ),
    SwitchListTile(
      title: const Text('Win animation'),
      value: prefs.winAnimation,
      onChanged: (v) => controller.choose(prefs.copyWith(winAnimation: v)),
    ),
    if (withFoundations)
      SwitchListTile(
        title: const Text('Move cards up automatically'),
        subtitle: const Text(
          'Sends a card to the foundations once you no longer need it',
        ),
        value: prefs.autoFoundation,
        onChanged: (v) => controller.choose(prefs.copyWith(autoFoundation: v)),
      ),
    SwitchListTile(
      title: const Text('Left-handed layout'),
      subtitle: const Text('Puts the stock on the left'),
      value: prefs.leftHanded,
      onChanged: (v) => controller.choose(prefs.copyWith(leftHanded: v)),
    ),
    SwitchListTile(
      title: const Text('Show time'),
      value: prefs.showTime,
      onChanged: (v) => controller.choose(prefs.copyWith(showTime: v)),
    ),
    SwitchListTile(
      title: const Text('Show moves'),
      value: prefs.showMoves,
      onChanged: (v) => controller.choose(prefs.copyWith(showMoves: v)),
    ),
    const SectionHeading('When the app opens, show'),
    RadioGroup<OpenWith>(
      groupValue: prefs.openWith,
      onChanged: (v) => controller.choose(prefs.copyWith(openWith: v)),
      child: Column(
        children: [
          for (final choice in OpenWith.values)
            RadioListTile(value: choice, title: Text(choice.label)),
        ],
      ),
    ),
  ];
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
    required this.detail,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String title;
  final String? detail;
  final int value;
  final Map<int, String> options;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodyLarge),
        if (detail != null)
          Text(detail!, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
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
