import '../cards/playing_card.dart';
import '../engine/game_info.dart';
import '../engine/move.dart';
import '../engine/options.dart';
import '../engine/solitaire.dart';
import '../engine/table_shape.dart';

const _stock = 28;
const _waste = 29;
const _discard = 30;
const _pileCount = 31;
const _draw = Move(_stock, _waste);
const _recycle = Move(_waste, _stock);

/// Piles: 0-27 the pyramid from the top, 28 stock, 29 waste, 30 discard. A move
/// between two cards removes both, and a king goes straight to the discard.
class Pyramid extends Solitaire {
  Pyramid(super.deal, super.options, {super.dealt});

  int get _maxPasses => options['passes']!;

  @override
  int get pileCount => _pileCount;
  @override
  Pyramid blank() => Pyramid(deal, options, dealt: false);
  @override
  bool get searchIsComplete => true;
  @override
  int? get passesLeft => _maxPasses == 0 ? null : _maxPasses - recycles;

  /// Row of each pyramid card, counted from the top.
  static final List<int> _rows = [
    for (var row = 0; row < 7; row++)
      for (var i = 0; i <= row; i++) row,
  ];

  @override
  TableShape get shape => TableShape(
    columns: 7,
    rows: 4,
    spots: [
      for (var row = 0; row < 7; row++)
        for (var i = 0; i <= row; i++)
          Spot(3 - row / 2 + i, row * 0.5, slot: Slot.hidden),
      const Spot(6, 0, slot: Slot.stock, mirrors: true),
      const Spot(5, 0, mirrors: true),
      const Spot(0, 0, mirrors: true),
    ],
  );

  @override
  bool get isWon => piles[0].isEmpty;

  @override
  void layOut() {
    for (var i = 0; i < 28; i++) {
      piles[i].add(deal[i]);
    }
    piles[_stock].addAll(deal.skip(28));
  }

  /// Whether a card is there and nothing covers it.
  bool _isOpen(int pile) {
    if (pile == _stock || pile == _discard || piles[pile].isEmpty) return false;
    if (pile == _waste) return true;
    final below = pile + _rows[pile] + 1;
    return below >= 28 || piles[below].isEmpty && piles[below + 1].isEmpty;
  }

  @override
  Move canonical(Move move) =>
      move.from > move.to && move.from != _waste && move.from != _stock ||
          move.from == _waste && move.to < 28
      ? Move(move.to, move.from, move.count, move.auto)
      : move;

  @override
  bool isLegal(Move move) {
    final Move(:from, :to) = move;
    if (move.count != 1) return false;
    if (from == _stock) return to == _waste && piles[_stock].isNotEmpty;
    if (to == _stock) {
      return from == _waste &&
          piles[_stock].isEmpty &&
          piles[_waste].isNotEmpty &&
          (passesLeft ?? 2) > 1;
    }
    if (!_isOpen(from)) return false;
    final rank = piles[from].last.rank;
    if (to == _discard) return rank == 13;
    return _isOpen(to) && rank + piles[to].last.rank == 13;
  }

  @override
  bool canPick(int pile, int count) => count == 1 && _isOpen(pile);

  @override
  void perform(Move move) {
    final Move(:from, :to) = move;
    if (from == _stock) {
      piles[_waste].add(piles[_stock].removeAt(0));
    } else if (to == _stock) {
      piles[_stock].addAll(piles[_waste]);
      piles[_waste].clear();
      recycles++;
    } else {
      piles[_discard].add(piles[from].removeLast());
      if (to != _discard) piles[_discard].add(piles[to].removeLast());
    }
  }

  @override
  List<Move> tapMoves(int pile, int count) {
    if (pile == _stock) {
      return [if (isLegal(_draw)) _draw else if (isLegal(_recycle)) _recycle];
    }
    if (!canPick(pile, count)) return const [];
    return [
      for (var to = 0; to <= _discard; to++)
        if (to != pile && to != _stock && isLegal(Move(pile, to)))
          Move(pile, to),
    ];
  }

  @override
  List<Move> candidates() {
    final open = [
      for (var p = 0; p <= _waste; p++)
        if (_isOpen(p)) p,
    ];
    final moves = [
      if (isLegal(_draw)) _draw else if (isLegal(_recycle)) _recycle,
    ];
    for (var i = 0; i < open.length; i++) {
      final king = Move(open[i], _discard);
      if (isLegal(king)) {
        // Nothing else can use a king in the pyramid, so remove it at once.
        if (open[i] != _waste) return [king];
        moves.add(king);
      }
      for (var j = i + 1; j < open.length; j++) {
        final pair = Move(open[i], open[j]);
        if (isLegal(pair)) moves.add(pair);
      }
    }
    return moves;
  }

  @override
  num get distance {
    var left = 0;
    for (var i = 0; i < 28; i++) {
      if (piles[i].isNotEmpty) left++;
    }
    return left * 4 + recycles * 2 - piles[_stock].length * 0.05;
  }
}

class PyramidInfo extends GameInfo {
  const PyramidInfo();

  @override
  String get id => 'pyramid';
  @override
  String get name => 'Pyramid';
  @override
  String get tagline => 'Pair cards that add up to 13';
  @override
  List<PlayingCard> get emblem => [
    PlayingCard.of(Suit.hearts, 9),
    PlayingCard.of(Suit.clubs, 4),
    PlayingCard.of(Suit.diamonds, 13),
  ];

  @override
  List<Option> get ruleOptions => const [
    Option(
      'passes',
      'Times through the stock',
      choices: {0: 'No limit', 3: '3', 1: '1'},
      normal: 3,
      summary: {
        0: 'no limit on the stock',
        3: '3 times through the stock',
        1: 'once through the stock',
      },
    ),
  ];
  @override
  Map<String, int> get easy => const {'passes': 0};
  @override
  Map<String, int> get hard => const {'passes': 1};

  @override
  Pyramid create(List<PlayingCard> deal, Map<String, int> options) =>
      Pyramid(deal, options);

  @override
  Map<String, List<String>> howToPlay(OptionValues options) => {
    'Goal': ['Clear all 28 cards of the pyramid.'],
    'Removing cards': [
      'Remove two cards at a time that add up to 13. An ace counts as 1, a '
          'jack as 11 and a queen as 12. Suits don\'t matter.',
      'The pairs are ace and queen, 2 and jack, 3 and 10, 4 and 9, 5 and 8, '
          'and 6 and 7.',
      'A king is 13 on its own, so you remove it by itself.',
      'You can only use a card when no other card covers any part of it.',
      'Tap a card to remove it with its match. If it has more than one match, '
          'tap the one you want next. You can also drag a card onto its match.',
    ],
    'Using the stock': [
      'Tap the stock to turn over a card. You can pair the top card of that '
          'pile with a card in the pyramid.',
      switch (options['passes']) {
        0 =>
          'When the stock runs out, tap its empty space to go through it '
              'again, as often as you like.',
        1 => 'You can go through the stock only once.',
        final n =>
          'When the stock runs out, tap its empty space to go through it '
              'again. You can go through it $n times in total.',
      },
    ],
    'Tips': [
      'Before you use a card, check where the others that match it are. '
          'If they are all gone, a card in the pyramid may get stuck.',
    ],
  };

  @override
  Pyramid tutorialGame() => Pyramid(
    arrangedDeal({
      15: PlayingCard.of(Suit.diamonds, 9),
      16: PlayingCard.of(Suit.spades, 4),
      21: PlayingCard.of(Suit.spades, 10),
      22: PlayingCard.of(Suit.hearts, 3),
      23: PlayingCard.of(Suit.clubs, 13),
      24: PlayingCard.of(Suit.spades, 1),
      25: PlayingCard.of(Suit.clubs, 5),
      26: PlayingCard.of(Suit.diamonds, 2),
      27: PlayingCard.of(Suit.spades, 7),
      28: PlayingCard.of(Suit.hearts, 12),
    }),
    const {'passes': 3},
  );

  @override
  List<TutorialStep> get tutorialSteps => const [
    TutorialStep(
      'The goal is to clear the pyramid. You remove cards in pairs that add up '
      'to 13. An ace is 1, a jack 11 and a queen 12.',
    ),
    TutorialStep(
      'You can use cards that nothing covers, so start in the bottom row. Tap '
      'the 10 of spades to remove it with the 3 of hearts.',
      Move(21, 22),
    ),
    TutorialStep(
      'A king is 13 by itself. Tap the king of clubs to remove it.',
      Move(23, _discard),
    ),
    TutorialStep(
      'That uncovered two cards in the next row, and 9 and 4 make 13. Tap '
      'either one.',
      Move(15, 16),
    ),
    TutorialStep(
      'When you need another card, tap the stock, the face-down pile at the '
      'top.',
      _draw,
    ),
    TutorialStep(
      'You can pair the card you turned over with one in the pyramid. A queen '
      'goes with an ace, so tap the queen of hearts.',
      Move(24, _waste),
    ),
    TutorialStep(
      'If a card has more than one match, tap it and then tap the match you '
      'want. Your settings decide how often you can go through the stock.',
    ),
  ];
}
