import 'package:flutter/foundation.dart';

enum Difficulty {
  easy('Easy'),
  normal('Normal'),
  hard('Hard'),
  custom('Custom');

  const Difficulty(this.label);
  final String label;
}

/// One thing the player can set for a game. Values are numbers, and a switch
/// uses 1 for on and 0 for off.
class Option {
  const Option(
    this.key,
    this.title, {
    this.detail,
    this.choices,
    required this.normal,
    required this.summary,
  });

  final String key;
  final String title;
  final String? detail;

  /// Labels for each value, or null for a switch.
  final Map<int, String>? choices;

  /// The value at Normal difficulty.
  final int normal;

  /// How to describe each value in a few words. Values left out aren't
  /// mentioned.
  final Map<int, String> summary;
}

const winnableOption = Option(
  'winnable',
  'Winnable deals only',
  detail: 'Deals the app has already solved',
  normal: 0,
  summary: {1: 'winnable deals'},
);

/// Every game has these. They come under Help.
const helpOptions = [
  Option(
    'undoLimit',
    'Undos per game',
    choices: {-1: 'No limit', 3: '3', 0: 'None'},
    normal: -1,
    summary: {-1: 'unlimited undo', 3: '3 undos', 0: 'no undo'},
  ),
  Option('hints', 'Hints', normal: 1, summary: {1: 'hints', 0: 'no hints'}),
];

/// The values a player has chosen for one game's options.
@immutable
class OptionValues {
  OptionValues(List<Option> options, [Map<String, dynamic>? saved])
    : _values = {
        for (final option in options)
          option.key: switch (saved?[option.key]) {
            // Version 1.1.0 and earlier stored switches as true or false.
            final bool on => on ? 1 : 0,
            final int value
                when option.choices?.containsKey(value) ??
                    value == 0 || value == 1 =>
              value,
            _ => option.normal,
          },
      };

  const OptionValues._(this._values);

  final Map<String, int> _values;

  int operator [](String key) => _values[key]!;
  bool isOn(String key) => this[key] == 1;

  bool get hints => isOn('hints');
  bool get winnable => isOn('winnable');

  /// Undos allowed per game, or null for no limit.
  int? get undoLimit => this['undoLimit'] < 0 ? null : this['undoLimit'];

  OptionValues changed(Map<String, int> changes) =>
      OptionValues._({..._values, ...changes});

  Map<String, int> toJson() => _values;

  @override
  bool operator ==(Object other) =>
      other is OptionValues && mapEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAllUnordered(
    _values.entries.map((e) => Object.hash(e.key, e.value)),
  );
}
