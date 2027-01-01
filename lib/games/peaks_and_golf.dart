import '../cards/playing_card.dart';
import '../engine/game_info.dart';
import '../engine/move.dart';
import '../engine/options.dart';
import '../engine/solitaire.dart';
import '../engine/table_shape.dart';

/// Games where you clear the table by playing cards one rank up or down onto
/// the waste. The stock and waste come after the [tableSize] table piles.
abstract class _RankGame extends Solitaire {
  _RankGame(super.deal, super.options, {super.dealt});

  int get tableSize;
  int get stock => tableSize;
  int get waste => tableSize + 1;
  @override
  int get pileCount => tableSize + 2;
  @override
  bool get searchIsComplete => true;

  /// Whether the top card of a table pile is free to play.
  bool isOpen(int pile);

  /// Whether [card] can go on [onto], given that the ranks may wrap around.
  bool follows(PlayingCard card, PlayingCard onto);

  static bool isNeighbor(int a, int b) => (a - b).abs() == 1;
  static bool isWrap(int a, int b) => (a - b).abs() == 12;

  Move get _draw => Move(stock, waste);

  @override
  bool get isWon {
    for (var p = 0; p < tableSize; p++) {
      if (piles[p].isNotEmpty) return false;
    }
    return true;
  }

  @override
  bool isLegal(Move move) {
    if (move.to != waste || move.count != 1) return false;
    if (move.from == stock) return piles[stock].isNotEmpty;
    return isOpen(move.from) &&
        follows(piles[move.from].last, piles[waste].last);
  }

  @override
  bool canPick(int pile, int count) =>
      count == 1 && pile < tableSize && isOpen(pile);

  @override
  void perform(Move move) => piles[waste].add(
    move.from == stock
        ? piles[stock].removeAt(0)
        : piles[move.from].removeLast(),
  );

  @override
  List<Move> tapMoves(int pile, int count) {
    final move = Move(pile, waste);
    return [if ((pile == stock || canPick(pile, count)) && isLegal(move)) move];
  }

  @override
  List<Move> candidates() => [
    if (piles[stock].isNotEmpty) _draw,
    for (var p = 0; p < tableSize; p++)
      if (isLegal(Move(p, waste))) Move(p, waste),
  ];

  @override
  num get distance {
    var left = 0;
    for (var p = 0; p < tableSize; p++) {
      left += piles[p].length;
    }
    return left * 2 - piles[stock].length * 1.5;
  }
}

/// Piles: 0-27 the peaks from the top row down, 28 stock, 29 waste.
class TriPeaks extends _RankGame {
  TriPeaks(super.deal, super.options, {super.dealt});

  @override
  int get tableSize => 28;
  @override
  TriPeaks blank() => TriPeaks(deal, options, dealt: false);

  /// The two cards that cover each card, or null in the bottom row.
  static final List<int?> _covers = [
    for (var peak = 0; peak < 3; peak++) 3 + 2 * peak,
    for (var i = 0; i < 6; i++) 9 + i ~/ 2 * 3 + i % 2,
    for (var i = 0; i < 9; i++) 18 + i,
    for (var i = 0; i < 10; i++) null,
  ];

  @override
  TableShape get shape => TableShape(
    columns: 10,
    rows: 4.1,
    gap: 0.05,
    spots: [
      for (var peak = 0; peak < 3; peak++)
        Spot(1.5 + 3 * peak, 0, slot: Slot.hidden),
      for (var i = 0; i < 6; i++)
        Spot(1.0 + i ~/ 2 * 3 + i % 2, 0.5, slot: Slot.hidden),
      for (var i = 0; i < 9; i++) Spot(0.5 + i, 1, slot: Slot.hidden),
      for (var i = 0; i < 10; i++) Spot(i.toDouble(), 1.5, slot: Slot.hidden),
      const Spot(5.1, 3, slot: Slot.stock, mirrors: true),
      const Spot(3.9, 3, mirrors: true),
    ],
  );

  @override
  void layOut() {
    for (var i = 0; i < 28; i++) {
      piles[i].add(deal[i]);
    }
    piles[waste].add(deal[28]);
    piles[stock].addAll(deal.skip(29));
    _turnOver();
  }

  void _turnOver() {
    final allUp = options['open'] == 1;
    for (var i = 0; i < 28; i++) {
      faceDownCounts[i] = piles[i].isEmpty || allUp || isOpen(i) ? 0 : 1;
    }
  }

  @override
  void perform(Move move) {
    super.perform(move);
    if (move.from < 28) _turnOver();
  }

  @override
  bool isOpen(int pile) {
    if (pile >= 28 || piles[pile].isEmpty) return false;
    final cover = _covers[pile];
    return cover == null || piles[cover].isEmpty && piles[cover + 1].isEmpty;
  }

  @override
  bool follows(PlayingCard card, PlayingCard onto) =>
      _RankGame.isNeighbor(card.rank, onto.rank) ||
      options['wrap'] == 1 && _RankGame.isWrap(card.rank, onto.rank);
}

/// Piles: 0-6 columns, 7 stock, 8 waste.
class Golf extends _RankGame {
  Golf(super.deal, super.options, {super.dealt});

  @override
  int get tableSize => 7;
  @override
  Golf blank() => Golf(deal, options, dealt: false);
  @override
  List<(int, int)> get interchangeable => const [(0, 7)];

  @override
  TableShape get shape => TableShape(
    columns: 7,
    rows: 3.5,
    spots: [
      for (var i = 0; i < 7; i++)
        Spot(i.toDouble(), 1.14, fan: Fan.down, slot: Slot.hidden),
      const Spot(6, 0, slot: Slot.stock, mirrors: true),
      const Spot(5, 0, mirrors: true),
    ],
  );

  @override
  void layOut() {
    for (var i = 0; i < 35; i++) {
      piles[i ~/ 5].add(deal[i]);
    }
    piles[waste].add(deal[35]);
    piles[stock].addAll(deal.skip(36));
  }

  @override
  bool isOpen(int pile) => pile < 7 && piles[pile].isNotEmpty;

  @override
  bool follows(PlayingCard card, PlayingCard onto) {
    final kings = options['kings'];
    if (_RankGame.isWrap(card.rank, onto.rank)) return kings == 2;
    if (onto.rank == 13 && kings == 0) return false;
    return _RankGame.isNeighbor(card.rank, onto.rank);
  }
}

class TriPeaksInfo extends GameInfo {
  const TriPeaksInfo();

  @override
  String get id => 'tripeaks';
  @override
  String get name => 'TriPeaks';
  @override
  String get tagline => 'Clear three peaks, one rank up or down';
  @override
  List<PlayingCard> get emblem => [
    PlayingCard.of(Suit.clubs, 5),
    PlayingCard.of(Suit.diamonds, 6),
    PlayingCard.of(Suit.spades, 7),
  ];

  @override
  List<Option> get ruleOptions => const [
    Option(
      'wrap',
      'Kings and aces connect',
      detail: 'A king can go on an ace, and an ace on a king',
      normal: 1,
      summary: {1: 'kings and aces connect', 0: "kings and aces don't connect"},
    ),
    Option(
      'open',
      'Show all cards',
      detail: 'Covered cards start face up',
      normal: 0,
      summary: {1: 'all cards showing'},
    ),
  ];
  @override
  Map<String, int> get easy => const {'open': 1};
  @override
  Map<String, int> get hard => const {'wrap': 0};

  @override
  TriPeaks create(List<PlayingCard> deal, Map<String, int> options) =>
      TriPeaks(deal, options);

  @override
  Map<String, List<String>> howToPlay(OptionValues options) => {
    'Goal': ['Clear all 28 cards from the three peaks.'],
    'Playing cards': [
      'Play a card from the peaks if it is one rank higher or lower than the '
          'face-up card at the bottom. For example, a 6 or an 8 can go on a 7. '
          'Suits don\'t matter.',
      options.isOn('wrap')
          ? 'Kings and aces connect, so a king can go on an ace and an ace on '
                'a king.'
          : 'Kings and aces don\'t connect. Only a 2 can go on an ace, and '
                'only a queen can go on a king.',
      'You can only use a card when no other card covers any part of it.',
      if (!options.isOn('open')) 'Covered cards turn over once they are free.',
    ],
    'Using the stock': [
      'When nothing fits, tap the stock to turn over a new card. You can go '
          'through the stock only once.',
    ],
    'Tips': [
      'Look for long chains, such as 7, 8, 7, 6, 5, before you start one. When '
          'you have a choice, take the card that uncovers more.',
    ],
  };

  @override
  TriPeaks tutorialGame() => TriPeaks(
    arrangedDeal({
      9: PlayingCard.of(Suit.clubs, 10),
      18: PlayingCard.of(Suit.spades, 8),
      19: PlayingCard.of(Suit.diamonds, 9),
      20: PlayingCard.of(Suit.hearts, 2),
      21: PlayingCard.of(Suit.clubs, 1),
      22: PlayingCard.of(Suit.diamonds, 13),
      28: PlayingCard.of(Suit.hearts, 7),
      29: PlayingCard.of(Suit.spades, 3),
    }),
    const {'wrap': 1, 'open': 0},
  );

  @override
  List<TutorialStep> get tutorialSteps => const [
    TutorialStep(
      'The goal is to clear all three peaks. You play cards onto the face-up '
      'card at the bottom, going one rank up or down each time. Suits don\'t '
      'matter.',
    ),
    TutorialStep(
      'The card at the bottom is a 7, so a 6 or an 8 fits. Tap the 8 of '
      'spades.',
      Move(18, 29),
    ),
    TutorialStep('Now a 7 or a 9 fits. Tap the 9 of diamonds.', Move(19, 29)),
    TutorialStep(
      'With nothing covering it any more, the 10 of clubs turned over. It fits '
      'too, so tap it.',
      Move(9, 29),
    ),
    TutorialStep(
      'If nothing fits, tap the stock to turn over a new card.',
      Move(28, 29),
    ),
    TutorialStep('The 2 of hearts goes on the 3. Tap it.', Move(20, 29)),
    TutorialStep('Then tap the ace of clubs.', Move(21, 29)),
    TutorialStep(
      'With this setting, kings and aces connect. Tap the king of diamonds.',
      Move(22, 29),
    ),
    TutorialStep(
      'You only go through the stock once, so try to play long chains before '
      'you turn over a new card.',
    ),
  ];
}

class GolfInfo extends GameInfo {
  const GolfInfo();

  @override
  String get id => 'golf';
  @override
  String get name => 'Golf';
  @override
  String get tagline => 'Quick games: clear seven short columns';
  @override
  List<PlayingCard> get emblem => [
    PlayingCard.of(Suit.hearts, 3),
    PlayingCard.of(Suit.spades, 4),
    PlayingCard.of(Suit.hearts, 5),
  ];

  @override
  List<Option> get ruleOptions => const [
    Option(
      'kings',
      'What can go on a king',
      choices: {2: 'Queen or ace', 1: 'Queen', 0: 'Nothing'},
      normal: 1,
      summary: {
        2: 'kings and aces connect',
        1: 'queens go on kings',
        0: 'nothing goes on a king',
      },
    ),
  ];
  @override
  Map<String, int> get easy => const {'kings': 2};
  @override
  Map<String, int> get hard => const {'kings': 0};

  @override
  Golf create(List<PlayingCard> deal, Map<String, int> options) =>
      Golf(deal, options);

  @override
  Map<String, List<String>> howToPlay(OptionValues options) => {
    'Goal': ['Clear all 35 cards from the seven columns.'],
    'Playing cards': [
      'Play the last card of any column if it is one rank higher or lower than '
          'the face-up card at the top. For example, a 6 or an 8 can go on a '
          '7. Suits don\'t matter.',
      switch (options['kings']) {
        2 =>
          'Kings and aces connect, so a king can go on an ace and an ace on a '
              'king.',
        1 => 'Only a 2 can go on an ace, and only a queen can go on a king.',
        _ =>
          'Only a 2 can go on an ace. Nothing can go on a king, so you have to '
              'turn over a new card after one.',
      },
    ],
    'Using the stock': [
      'When nothing fits, tap the stock to turn over a new card. You can go '
          'through the stock only once.',
    ],
    'Tips': [
      'All the cards are in view, so plan the longest chain you can before you '
          'turn over a new card.',
    ],
  };

  @override
  Golf tutorialGame() => Golf(
    arrangedDeal({
      3: PlayingCard.of(Suit.clubs, 8),
      4: PlayingCard.of(Suit.spades, 6),
      9: PlayingCard.of(Suit.hearts, 7),
      14: PlayingCard.of(Suit.spades, 12),
      19: PlayingCard.of(Suit.hearts, 13),
      24: PlayingCard.of(Suit.clubs, 2),
      29: PlayingCard.of(Suit.hearts, 3),
      34: PlayingCard.of(Suit.spades, 2),
      35: PlayingCard.of(Suit.diamonds, 5),
      36: PlayingCard.of(Suit.diamonds, 11),
    }),
    const {'kings': 1},
  );

  @override
  List<TutorialStep> get tutorialSteps => const [
    TutorialStep(
      'The goal is to clear all seven columns. You play the last card of a '
      'column onto the face-up card at the top, going one rank up or down each '
      'time. Suits don\'t matter.',
    ),
    TutorialStep(
      'The card at the top is a 5, so a 4 or a 6 fits. Tap the 6 of spades.',
      Move(0, 8),
    ),
    TutorialStep('Now tap the 7 of hearts.', Move(1, 8)),
    TutorialStep(
      'Playing the 6 freed the 8 of clubs, and it fits. Tap it.',
      Move(0, 8),
    ),
    TutorialStep(
      'If nothing fits, tap the stock to turn over a new card.',
      Move(7, 8),
    ),
    TutorialStep('The queen of spades goes on the jack. Tap it.', Move(2, 8)),
    TutorialStep('Then tap the king of hearts.', Move(3, 8)),
    TutorialStep(
      'Your settings decide what can go on a king. In this game, only a queen '
      'can. You go through the stock once, so save it for when you need it.',
    ),
  ];
}
