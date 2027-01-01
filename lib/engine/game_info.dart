import 'dart:math';

import '../cards/playing_card.dart';
import 'move.dart';
import 'options.dart';
import 'solitaire.dart';

/// One step of a guided game. Without a [move], the player just reads it.
class TutorialStep {
  const TutorialStep(this.text, [this.move]);
  final String text;
  final Move? move;
}

/// Everything the app needs to know about one kind of solitaire.
abstract class GameInfo {
  const GameInfo();

  /// Names this game in saved data, so it must never change.
  String get id;
  String get name;

  /// A few words for the list of games.
  String get tagline;

  /// Three cards to stand for the game in the list.
  List<PlayingCard> get emblem;

  /// The options that set the cards and rules.
  List<Option> get ruleOptions;

  /// What Easy and Hard change compared with Normal.
  Map<String, int> get easy;
  Map<String, int> get hard;

  /// Whether the app can put cards away by itself in this game.
  bool get hasFoundations => false;

  /// The cards to shuffle.
  List<PlayingCard> deck(Map<String, int> options) => fullDeck();

  Solitaire create(List<PlayingCard> deal, Map<String, int> options);

  /// The rules as [options] sets them: headings, each with its paragraphs.
  Map<String, List<String>> howToPlay(OptionValues options);

  Solitaire tutorialGame();
  List<TutorialStep> get tutorialSteps;

  /// Steps of searching to spend on each deal when looking for a winnable one.
  int get dealEffort => 1500;

  // Shared by all games.

  List<Option> get allOptions => [
    ...ruleOptions,
    winnableOption,
    ...helpOptions,
  ];

  OptionValues optionsFrom([Map<String, dynamic>? saved]) =>
      OptionValues(allOptions, saved);

  OptionValues withDifficulty(OptionValues values, Difficulty difficulty) =>
      switch (difficulty) {
        Difficulty.easy => optionsFrom().changed({'winnable': 1, ...easy}),
        Difficulty.normal => optionsFrom(),
        Difficulty.hard => optionsFrom().changed({
          'undoLimit': 0,
          'hints': 0,
          ...hard,
        }),
        Difficulty.custom => values,
      };

  Difficulty difficultyOf(OptionValues values) =>
      Difficulty.values.firstWhere((d) => withDifficulty(values, d) == values);

  Map<String, int> _rules(OptionValues values) => {
    for (final option in ruleOptions) option.key: values[option.key],
  };

  Solitaire shuffled(OptionValues values, [Random? random]) {
    final rules = _rules(values);
    return create(deck(rules)..shuffle(random), rules);
  }

  /// A deal the app has found a way to win, or null if none turned up.
  Solitaire? winnable(OptionValues values, [Random? random]) {
    final clock = Stopwatch()..start();
    while (clock.elapsed < const Duration(seconds: 10)) {
      final game = shuffled(values, random);
      if (game.findWin(effort: dealEffort).moves != null) return game;
    }
    return null;
  }

  /// Throws if the data doesn't describe a game that could have been played.
  Solitaire fromJson(Map<String, dynamic> json) => create(
    [for (final id in json['deal'] as List) PlayingCard(id as int)],
    _rules(optionsFrom(json['rules'] as Map<String, dynamic>)),
  )..replay(json['moves'] as List);

  String describe(OptionValues values) {
    final parts = [
      for (final option in allOptions) ?option.summary[values[option.key]],
    ];
    final text = parts.join(', ');
    return '${text[0].toUpperCase()}${text.substring(1)}.';
  }
}

/// A deal with chosen cards at some positions and the rest filled in, for
/// guided games.
List<PlayingCard> arrangedDeal(
  Map<int, PlayingCard> placed, [
  List<PlayingCard>? deck,
]) {
  final cards = deck ?? fullDeck();
  final used = placed.values.toSet();
  final rest = cards.where((c) => !used.contains(c)).iterator;
  PlayingCard next() => (rest..moveNext()).current;
  return [for (var i = 0; i < cards.length; i++) placed[i] ?? next()];
}
