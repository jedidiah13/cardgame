import 'dart:math';

import '../cards/playing_card.dart';
import '../engine/game_info.dart';
import '../engine/move.dart';
import '../engine/options.dart';
import '../engine/solitaire.dart';
import '../engine/table_shape.dart';

const _firstColumn = 8;
const _pileCount = 16;

/// Piles: 0-3 free cells, 4-7 foundations, 8-15 columns. With fewer cells in
/// play, the unused ones stay hidden.
class FreeCell extends Solitaire with SuitFoundations {
  FreeCell(super.deal, super.options, {super.dealt});

  int get _cells => options['cells']!;

  @override
  int get pileCount => _pileCount;
  @override
  int get firstFoundation => 4;
  @override
  Iterable<int> get foundationSources => [
    for (var c = 0; c < _cells; c++) c,
    for (var c = _firstColumn; c < _pileCount; c++) c,
  ];
  @override
  FreeCell blank() => FreeCell(deal, options, dealt: false);
  @override
  List<(int, int)> get interchangeable => [(0, 4), (_firstColumn, _pileCount)];

  @override
  TableShape get shape => TableShape(
    columns: 8,
    rows: 3.3,
    gap: 0.06,
    spots: [
      for (var i = 0; i < 4; i++)
        Spot(
          i.toDouble(),
          0,
          slot: i < _cells ? Slot.empty : Slot.hidden,
          mirrors: true,
        ),
      for (var i = 4; i < 8; i++)
        Spot(i.toDouble(), 0, slot: Slot.ace, mirrors: true),
      for (var i = 0; i < 8; i++) Spot(i.toDouble(), 1.14, fan: Fan.down),
    ],
  );

  @override
  void layOut() {
    for (var i = 0; i < 52; i++) {
      piles[_firstColumn + i % 8].add(deal[i]);
    }
  }

  bool _isColumn(int pile) => pile >= _firstColumn;

  /// How many cards can move together, by parking them one by one.
  int _capacity({required bool toEmpty}) {
    var cells = 0;
    var columns = 0;
    for (var c = 0; c < _cells; c++) {
      if (piles[c].isEmpty) cells++;
    }
    for (var c = _firstColumn; c < _pileCount; c++) {
      if (piles[c].isEmpty) columns++;
    }
    if (toEmpty) columns--;
    return (cells + 1) << columns;
  }

  /// Length of the run in order at the end of a column.
  int _runLength(int pile) {
    final cards = piles[pile];
    if (cards.isEmpty) return 0;
    var length = 1;
    while (length < cards.length &&
        fitsColumn(
          cards[cards.length - length],
          cards[cards.length - length - 1],
        )) {
      length++;
    }
    return length;
  }

  @override
  bool canPick(int pile, int count) =>
      count >= 1 &&
      (_isColumn(pile)
          ? count <= _runLength(pile)
          : count == 1 && piles[pile].isNotEmpty);

  @override
  bool isLegal(Move move) {
    final Move(:from, :to, :count) = move;
    if (!canPick(from, count)) return false;
    final card = piles[from][piles[from].length - count];
    if (to < 4) return to < _cells && count == 1 && piles[to].isEmpty;
    if (isFoundation(to)) {
      return !isFoundation(from) && count == 1 && fitsFoundation(card, to);
    }
    if (piles[to].isEmpty) return count <= _capacity(toEmpty: true);
    return fitsColumn(card, piles[to].last) &&
        count <= _capacity(toEmpty: false);
  }

  @override
  void perform(Move move) => piles[move.to].addAll(take(move.from, move.count));

  @override
  List<Move> tapMoves(int pile, int count) {
    if (isFoundation(pile) || !canPick(pile, count)) return const [];
    final wholeColumn = _isColumn(pile) && count == piles[pile].length;
    final targets = [
      for (var f = 4; f < 8; f++) f,
      for (var c = _firstColumn; c < _pileCount; c++)
        if (piles[c].isNotEmpty) c,
      // Keep an empty column for runs, and park single cards in a cell.
      if (_isColumn(pile) && count == 1)
        for (var c = 0; c < _cells; c++) c,
      if (!wholeColumn)
        for (var c = _firstColumn; c < _pileCount; c++)
          if (piles[c].isEmpty) c,
    ];
    for (final to in targets) {
      final move = Move(pile, to, count);
      if (to != pile && isLegal(move)) return [move];
    }
    return const [];
  }

  @override
  List<Move> candidates() {
    // Putting away a card that can't be needed again is always right.
    final safe = safeMove();
    if (safe != null) return [safe];

    final moves = <Move>[];
    int? emptyCell;
    int? emptyColumn;
    for (var c = _cells - 1; c >= 0; c--) {
      if (piles[c].isEmpty) emptyCell = c;
    }
    for (var c = _pileCount - 1; c >= _firstColumn; c--) {
      if (piles[c].isEmpty) emptyColumn = c;
    }
    for (final from in foundationSources) {
      final cards = piles[from];
      if (cards.isEmpty) continue;
      final run = _isColumn(from) ? _runLength(from) : 1;
      if (emptyCell != null && _isColumn(from)) {
        moves.add(Move(from, emptyCell));
      }
      if (emptyColumn != null) {
        final most = min(run, _capacity(toEmpty: true));
        for (var count = most; count >= 1; count--) {
          if (_isColumn(from) && count == cards.length) continue;
          moves.add(Move(from, emptyColumn, count));
        }
      }
      for (var to = _firstColumn; to < _pileCount; to++) {
        if (to == from || piles[to].isEmpty) continue;
        // Ranks fix how many cards would have to move.
        final count = piles[to].last.rank - cards.last.rank;
        if (count < 1 || count > run) continue;
        final move = Move(from, to, count);
        if (isLegal(move)) moves.add(move);
      }
      for (var to = 4; to < 8; to++) {
        if (fitsFoundation(cards.last, to)) {
          moves.add(Move(from, to));
          break;
        }
      }
    }
    return moves;
  }

  @override
  num get distance {
    var outOfOrder = 0;
    var emptyColumns = 0;
    for (var c = _firstColumn; c < _pileCount; c++) {
      final cards = piles[c];
      if (cards.isEmpty) emptyColumns++;
      var lowest = 14;
      for (final card in cards) {
        if (card.rank > lowest) {
          outOfOrder++;
        } else {
          lowest = card.rank;
        }
      }
    }
    var cellsUsed = 0;
    for (var c = 0; c < _cells; c++) {
      if (piles[c].isNotEmpty) cellsUsed++;
    }
    return 2 * (52 - cardsHome) +
        cardsInTheWay +
        2 * outOfOrder +
        2 * cellsUsed -
        2 * emptyColumns;
  }
}

class FreeCellInfo extends GameInfo {
  const FreeCellInfo();

  @override
  String get id => 'freecell';
  @override
  String get name => 'FreeCell';
  @override
  String get tagline => 'Every card in view, so plan ahead';
  @override
  List<PlayingCard> get emblem => [
    PlayingCard.of(Suit.hearts, 8),
    PlayingCard.of(Suit.spades, 7),
    PlayingCard.of(Suit.diamonds, 6),
  ];
  @override
  bool get hasFoundations => true;

  @override
  List<Option> get ruleOptions => const [
    Option(
      'cells',
      'Free cells',
      choices: {4: '4', 3: '3', 2: '2'},
      normal: 4,
      summary: {4: '4 free cells', 3: '3 free cells', 2: '2 free cells'},
    ),
  ];
  @override
  Map<String, int> get easy => const {};
  @override
  Map<String, int> get hard => const {'cells': 3};

  @override
  FreeCell create(List<PlayingCard> deal, Map<String, int> options) =>
      FreeCell(deal, options);

  @override
  Map<String, List<String>> howToPlay(OptionValues options) => {
    'Goal': [
      'Move all 52 cards to the four foundations marked A. Each foundation '
          'holds one suit, built up from ace to king.',
    ],
    'The table': [
      'All the cards are face up in eight columns. At the top there are '
          '${options['cells']} free cells, and each one can hold any single '
          'card.',
    ],
    'Moving cards': [
      'In the columns, build down in alternating suit colors. For example, a 6 '
          'of clubs can go on a 7 of hearts or a 7 of diamonds.',
      'Any card can go in an empty column.',
      'You can take a card out of a free cell whenever it has somewhere to go.',
    ],
    'Moving several cards': [
      'You can move cards that are already in order together, if you have the '
          'space to move them one at a time. With no empty columns, that is '
          'one more card than you have empty free cells. Each empty column '
          'doubles it.',
    ],
    'Tips': [
      'Keep free cells empty as long as you can, and dig out the aces and twos '
          'first. Nearly every deal with four free cells can be won.',
    ],
  };

  @override
  FreeCell tutorialGame() => FreeCell(
    arrangedDeal({
      24: PlayingCard.of(Suit.spades, 2),
      32: PlayingCard.of(Suit.diamonds, 13),
      40: PlayingCard.of(Suit.spades, 1),
      44: PlayingCard.of(Suit.clubs, 3),
      45: PlayingCard.of(Suit.spades, 9),
      46: PlayingCard.of(Suit.clubs, 5),
      47: PlayingCard.of(Suit.clubs, 12),
      48: PlayingCard.of(Suit.clubs, 6),
      49: PlayingCard.of(Suit.hearts, 7),
      50: PlayingCard.of(Suit.spades, 8),
      51: PlayingCard.of(Suit.clubs, 11),
    }),
    const {'cells': 4},
  );

  @override
  List<TutorialStep> get tutorialSteps => const [
    TutorialStep(
      'The goal is to move every card to the four spaces marked A, called the '
      'foundations. Each one takes a single suit, in order from ace to king. '
      'Every card is face up from the start.',
    ),
    TutorialStep(
      'In the columns, cards go in descending order and alternate suit colors. '
      'Move the 6 of clubs onto the 7 of hearts.',
      Move(8, 9),
    ),
    TutorialStep(
      'That freed an ace. Send the ace of spades to a foundation.',
      Move(8, 4),
    ),
    TutorialStep(
      'The 2 of spades is under the king of diamonds. The other four spaces at '
      'the top are free cells, and each can hold any one card. Tap the king to '
      'park it there.',
      Move(8, 0),
    ),
    TutorialStep('Now send the 2 of spades up.', Move(8, 4)),
    TutorialStep(
      'Cards in order can move together if you have room to move them one by '
      'one. With three free cells empty, you can move up to four. Tap the 7 of '
      'hearts to move it and the 6 of clubs onto the 8 of spades.',
      Move(9, 10, 2),
    ),
    TutorialStep(
      'If you empty a column, any card can go there. Keep your free cells and '
      'empty columns open as long as you can, because that is what lets you '
      'move longer runs.',
    ),
  ];
}
