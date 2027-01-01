import '../cards/playing_card.dart';
import '../engine/game_info.dart';
import '../engine/move.dart';
import '../engine/options.dart';
import '../engine/solitaire.dart';
import '../engine/table_shape.dart';

const _firstColumn = 4;
const _pileCount = 11;

/// Piles: 0-3 foundations, 4-10 columns.
class Yukon extends Solitaire with SuitFoundations {
  Yukon(super.deal, super.options, {super.dealt});

  bool get _anyOnEmpty => options['anyEmpty'] == 1;

  @override
  int get pileCount => _pileCount;
  @override
  int get firstFoundation => 0;
  @override
  Iterable<int> get foundationSources => [
    for (var c = _firstColumn; c < _pileCount; c++) c,
  ];
  @override
  Yukon blank() => Yukon(deal, options, dealt: false);
  @override
  List<(int, int)> get interchangeable => [(_firstColumn, _pileCount)];

  @override
  TableShape get shape => TableShape(
    columns: 7,
    rows: 3.4,
    spots: [
      for (var i = 0; i < 4; i++)
        Spot(i + 1.5, 0, slot: Slot.ace, mirrors: true),
      for (var i = 0; i < 7; i++) Spot(i.toDouble(), 1.14, fan: Fan.down),
    ],
  );

  @override
  void layOut() {
    var next = 0;
    for (var c = 0; c < 7; c++) {
      final size = c == 0 ? 1 : c + 5;
      piles[_firstColumn + c].addAll(deal.getRange(next, next + size));
      faceDownCounts[_firstColumn + c] = c;
      next += size;
    }
  }

  @override
  bool canPick(int pile, int count) =>
      count >= 1 &&
      count <= piles[pile].length - faceDownCounts[pile] &&
      (pile >= _firstColumn || count == 1);

  @override
  bool isLegal(Move move) {
    final Move(:from, :to, :count) = move;
    if (!canPick(from, count)) return false;
    final card = piles[from][piles[from].length - count];
    if (isFoundation(to)) {
      return !isFoundation(from) && count == 1 && fitsFoundation(card, to);
    }
    return piles[to].isEmpty
        ? _anyOnEmpty || card.rank == 13
        : fitsColumn(card, piles[to].last);
  }

  @override
  void perform(Move move) => piles[move.to].addAll(take(move.from, move.count));

  @override
  List<Move> tapMoves(int pile, int count) {
    if (isFoundation(pile) || !canPick(pile, count)) return const [];
    final targets = [
      for (var f = 0; f < 4; f++) f,
      for (var c = _firstColumn; c < _pileCount; c++)
        if (piles[c].isNotEmpty) c,
      if (count < piles[pile].length)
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
    final safe = safeMove();
    if (safe != null) return [safe];

    final moves = <Move>[];
    for (final from in foundationSources) {
      final cards = piles[from];
      var triedEmpty = false;
      for (var to = _firstColumn; to < _pileCount; to++) {
        if (to == from) continue;
        if (piles[to].isEmpty && triedEmpty) continue;
        if (piles[to].isEmpty) triedEmpty = true;
        for (var i = faceDownCounts[from]; i < cards.length; i++) {
          // A whole column moved to an empty one changes nothing.
          if (piles[to].isEmpty && i == 0) continue;
          final move = Move(from, to, cards.length - i);
          if (isLegal(move)) moves.add(move);
        }
      }
      if (cards.isEmpty) continue;
      for (var to = 0; to < 4; to++) {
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
    var inOrder = 0;
    for (var c = _firstColumn; c < _pileCount; c++) {
      final cards = piles[c];
      for (var i = faceDownCounts[c] + 1; i < cards.length; i++) {
        if (fitsColumn(cards[i], cards[i - 1])) inOrder++;
      }
    }
    return 3 * (52 - cardsHome) +
        5 * faceDownCounts.reduce((a, b) => a + b) +
        cardsInTheWay -
        2 * inOrder;
  }
}

class YukonInfo extends GameInfo {
  const YukonInfo();

  @override
  String get id => 'yukon';
  @override
  String get name => 'Yukon';
  @override
  String get tagline => 'Like Klondike, but you move cards in big groups';
  @override
  List<PlayingCard> get emblem => [
    PlayingCard.of(Suit.diamonds, 10),
    PlayingCard.of(Suit.spades, 9),
    PlayingCard.of(Suit.hearts, 4),
  ];
  @override
  bool get hasFoundations => true;

  @override
  List<Option> get ruleOptions => const [
    Option(
      'anyEmpty',
      'Any card in an empty column',
      detail: 'Normally only a king can go there',
      normal: 0,
      summary: {1: 'any card in an empty column'},
    ),
  ];
  @override
  Map<String, int> get easy => const {'anyEmpty': 1};
  @override
  Map<String, int> get hard => const {};

  @override
  Yukon create(List<PlayingCard> deal, Map<String, int> options) =>
      Yukon(deal, options);

  @override
  Map<String, List<String>> howToPlay(OptionValues options) => {
    'Goal': [
      'Move all 52 cards to the four foundations at the top. Each foundation '
          'holds one suit, built up from ace to king.',
    ],
    'The table': [
      'All the cards are dealt into seven columns, so there is no stock to '
          'draw from. Some cards at the top of each column start face down.',
    ],
    'Moving cards': [
      'In the columns, build down in alternating suit colors. For example, a 6 '
          'of clubs can go on a 7 of hearts or a 7 of diamonds.',
      'You can move any face-up card. Every card on top of it comes along, '
          'even if those cards are not in order.',
      'When you uncover a face-down card, it turns over.',
      options.isOn('anyEmpty')
          ? 'Any card can go in an empty column, along with the cards on top '
                'of it.'
          : 'Only a king, along with the cards on top of it, can go in an '
                'empty column.',
    ],
    'Tips': [
      'Uncover face-down cards first, and look for the aces and twos early.',
    ],
  };

  @override
  Yukon tutorialGame() => Yukon(
    arrangedDeal({
      0: PlayingCard.of(Suit.hearts, 10),
      1: PlayingCard.of(Suit.diamonds, 1),
      2: PlayingCard.of(Suit.clubs, 9),
      3: PlayingCard.of(Suit.diamonds, 4),
      4: PlayingCard.of(Suit.diamonds, 12),
      5: PlayingCard.of(Suit.clubs, 2),
      6: PlayingCard.of(Suit.spades, 11),
      8: PlayingCard.of(Suit.diamonds, 2),
      9: PlayingCard.of(Suit.spades, 13),
      13: PlayingCard.of(Suit.spades, 3),
      21: PlayingCard.of(Suit.spades, 5),
      30: PlayingCard.of(Suit.spades, 7),
      40: PlayingCard.of(Suit.spades, 8),
      51: PlayingCard.of(Suit.spades, 6),
    }),
    const {'anyEmpty': 0},
  );

  @override
  List<TutorialStep> get tutorialSteps => const [
    TutorialStep(
      'The goal is to move every card to the four spaces marked A, called the '
      'foundations. Each one takes a single suit, in order from ace to king.',
    ),
    TutorialStep(
      'In the columns, cards go in descending order and alternate suit colors. '
      'The special rule is that you can move any face-up card, and everything '
      'on top of it comes along. Move the 9 of clubs onto the 10 of hearts.',
      Move(5, 4, 5),
    ),
    TutorialStep(
      'That turned over the ace of diamonds. Send it to a foundation.',
      Move(5, 0),
    ),
    TutorialStep(
      'Now there is an empty column, and only a king can go there. Move the '
      'king of spades with everything on top of it.',
      Move(6, 5, 5),
    ),
    TutorialStep('That uncovered the 2 of diamonds. Send it up.', Move(6, 0)),
    TutorialStep(
      'There is no stock in Yukon, so every card you need is already on the '
      'table. Uncover the face-down cards first.',
    ),
  ];
}
