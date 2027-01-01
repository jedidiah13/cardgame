import '../cards/playing_card.dart';
import '../engine/game_info.dart';
import '../engine/move.dart';
import '../engine/options.dart';
import '../engine/solitaire.dart';
import '../engine/table_shape.dart';

const _stock = 0;
const _firstColumn = 9;
const _pileCount = 19;
const _dealRow = Move(_stock, _firstColumn, 10);

/// Piles: 0 stock, 1-8 finished runs, 9-18 columns.
class Spider extends Solitaire {
  Spider(super.deal, super.options, {super.dealt});

  bool get _dealOnEmpty => options['dealEmpty'] == 1;

  @override
  int get cardCount => 104;
  @override
  int get pileCount => _pileCount;
  @override
  Spider blank() => Spider(deal, options, dealt: false);
  @override
  List<(int, int)> get interchangeable => [
    (1, _firstColumn),
    // Columns can't be swapped while rows are still to be dealt.
    if (piles[_stock].isEmpty) (_firstColumn, _pileCount),
  ];

  @override
  TableShape get shape => TableShape(
    columns: 10,
    rows: 3.6,
    gap: 0.05,
    spots: [
      const Spot(9, 0, slot: Slot.stock, mirrors: true),
      for (var i = 0; i < 8; i++)
        Spot(
          i * 0.9,
          0,
          slot: i == 0 ? Slot.empty : Slot.hidden,
          mirrors: true,
        ),
      for (var i = 0; i < 10; i++) Spot(i.toDouble(), 1.16, fan: Fan.down),
    ],
  );

  int get _runsDone {
    var done = 0;
    while (done < 8 && piles[1 + done].isNotEmpty) {
      done++;
    }
    return done;
  }

  @override
  bool get isWon => piles[8].isNotEmpty;

  @override
  void layOut() {
    for (var i = 0; i < 54; i++) {
      piles[_firstColumn + i % 10].add(deal[i]);
    }
    for (var c = 0; c < 10; c++) {
      faceDownCounts[_firstColumn + c] = c < 4 ? 5 : 4;
    }
    piles[_stock].addAll(deal.skip(54));
  }

  int _runLength(int pile) {
    final cards = piles[pile];
    if (cards.isEmpty) return 0;
    final faceUp = cards.length - faceDownCounts[pile];
    var length = 1;
    while (length < faceUp) {
      final upper = cards[cards.length - length - 1];
      final lower = cards[cards.length - length];
      if (upper.suit != lower.suit || upper.rank != lower.rank + 1) break;
      length++;
    }
    return length;
  }

  @override
  bool canPick(int pile, int count) =>
      pile >= _firstColumn && count >= 1 && count <= _runLength(pile);

  @override
  bool isLegal(Move move) {
    if (move.from == _stock) {
      if (move != _dealRow || piles[_stock].isEmpty) return false;
      if (_dealOnEmpty) return true;
      for (var c = _firstColumn; c < _pileCount; c++) {
        if (piles[c].isEmpty) return false;
      }
      return true;
    }
    final Move(:from, :to, :count) = move;
    if (to < _firstColumn || !canPick(from, count)) return false;
    final card = piles[from][piles[from].length - count];
    return piles[to].isEmpty || piles[to].last.rank == card.rank + 1;
  }

  @override
  void perform(Move move) {
    if (move.from == _stock) {
      for (var c = _firstColumn; c < _pileCount; c++) {
        piles[c].add(piles[_stock].removeAt(0));
        _collectRun(c);
      }
      return;
    }
    piles[move.to].addAll(take(move.from, move.count));
    _collectRun(move.to);
  }

  /// Puts away a complete run from king to ace.
  void _collectRun(int column) {
    if (_runLength(column) < 13) return;
    piles[1 + _runsDone].addAll(take(column, 13));
  }

  @override
  List<Move> tapMoves(int pile, int count) {
    if (pile == _stock) return [if (isLegal(_dealRow)) _dealRow];
    if (!canPick(pile, count)) return const [];
    final card = piles[pile][piles[pile].length - count];
    Move? best;
    var bestScore = 0;
    for (var to = _firstColumn; to < _pileCount; to++) {
      final move = Move(pile, to, count);
      if (to == pile || !isLegal(move)) continue;
      if (piles[to].isEmpty && count == piles[pile].length) continue;
      // Prefer the same suit, and then the longest run to join.
      final score = piles[to].isEmpty
          ? 1
          : piles[to].last.suit == card.suit
          ? 100 + _runLength(to)
          : 2 + _runLength(to);
      if (score > bestScore) {
        best = move;
        bestScore = score;
      }
    }
    return [?best];
  }

  @override
  List<Move> candidates() {
    final moves = [if (isLegal(_dealRow)) _dealRow];
    for (var from = _firstColumn; from < _pileCount; from++) {
      final cards = piles[from];
      if (cards.isEmpty) continue;
      final run = _runLength(from);
      var triedEmpty = false;
      for (var to = _firstColumn; to < _pileCount; to++) {
        if (to == from) continue;
        if (piles[to].isEmpty) {
          if (triedEmpty || run == cards.length) continue;
          triedEmpty = true;
          moves.add(Move(from, to, run));
          continue;
        }
        final count = piles[to].last.rank - cards.last.rank;
        if (count >= 1 && count <= run) moves.add(Move(from, to, count));
      }
    }
    return moves;
  }

  @override
  num get distance {
    num total = 120 * (8 - _runsDone) + piles[_stock].length;
    for (var c = _firstColumn; c < _pileCount; c++) {
      final cards = piles[c];
      if (cards.isEmpty) {
        total -= 12;
        continue;
      }
      total += 8 * faceDownCounts[c];
      var run = 1;
      for (var i = faceDownCounts[c] + 1; i < cards.length; i++) {
        final fits = cards[i].rank == cards[i - 1].rank - 1;
        if (fits && cards[i].suit == cards[i - 1].suit) {
          run++;
          // Longer runs are worth more than the same cards in short ones.
          total -= 3 + run * 0.3;
        } else {
          run = 1;
          total += fits ? 0 : 3;
        }
      }
    }
    return total;
  }
}

class SpiderInfo extends GameInfo {
  const SpiderInfo();

  @override
  String get id => 'spider';
  @override
  String get name => 'Spider';
  @override
  String get tagline => 'Two decks, ten columns, long runs';
  @override
  List<PlayingCard> get emblem => [
    PlayingCard.of(Suit.spades, 13),
    PlayingCard.of(Suit.spades, 12),
    PlayingCard.of(Suit.spades, 11),
  ];

  @override
  int get dealEffort => 4000;

  @override
  List<Option> get ruleOptions => const [
    Option(
      'suits',
      'Suits',
      detail: 'More suits make it much harder',
      choices: {1: '1', 2: '2', 4: '4'},
      normal: 2,
      summary: {1: '1 suit', 2: '2 suits', 4: '4 suits'},
    ),
    Option(
      'dealEmpty',
      'Deal with empty columns',
      detail: 'Normally every column needs a card before you deal a row',
      normal: 0,
      summary: {1: 'deal with empty columns'},
    ),
  ];
  @override
  Map<String, int> get easy => const {'suits': 1, 'dealEmpty': 1};
  @override
  Map<String, int> get hard => const {'suits': 4};

  @override
  List<PlayingCard> deck(Map<String, int> options) {
    final suits = switch (options['suits']) {
      1 => const [Suit.spades],
      2 => const [Suit.spades, Suit.hearts],
      _ => Suit.values,
    };
    return [
      for (var copy = 0; copy < 8 ~/ suits.length; copy++)
        for (final suit in suits)
          for (var rank = 1; rank <= 13; rank++)
            PlayingCard(copy * 52 + PlayingCard.of(suit, rank).id),
    ];
  }

  @override
  Spider create(List<PlayingCard> deal, Map<String, int> options) =>
      Spider(deal, options);

  @override
  Map<String, List<String>> howToPlay(OptionValues options) => {
    'Goal': [
      'Build eight runs from king down to ace, each in a single suit. A '
          'finished run leaves the table on its own.',
    ],
    'The table': [
      'Spider uses 104 cards. This game has '
          '${options['suits'] == 1 ? 'one suit' : '${options['suits']} suits'}. '
          'There are ten columns, with the last card in each face up, and a '
          'stock with five more rows to deal.',
    ],
    'Moving cards': [
      'You can put a card on any card one rank higher, whatever its suit. For '
          'example, any 6 can go on any 7.',
      'You can move several cards together only if they are in order and all '
          'the same suit.',
      'Any card or run can go in an empty column.',
      'When you uncover a face-down card, it turns over.',
    ],
    'Dealing more cards': [
      'Tap the stock to deal one card onto every column.',
      if (!options.isOn('dealEmpty'))
        'Every column needs at least one card before you can deal.',
    ],
    'Tips': [
      'Build in the same suit when you can, because mixed runs are hard to '
          'move. Make the moves you want before you deal, as new cards will '
          'cover them.',
    ],
  };

  @override
  Spider tutorialGame() {
    const options = {'suits': 2, 'dealEmpty': 0};
    return Spider(
      arrangedDeal({
        40: PlayingCard.of(Suit.hearts, 11),
        42: PlayingCard.of(Suit.spades, 13),
        44: PlayingCard.of(Suit.spades, 10),
        45: PlayingCard.of(Suit.hearts, 13),
        46: PlayingCard.of(Suit.spades, 2),
        47: PlayingCard.of(Suit.hearts, 4),
        48: PlayingCard.of(Suit.spades, 12),
        49: PlayingCard.of(Suit.hearts, 2),
        50: PlayingCard.of(Suit.spades, 8),
        51: PlayingCard.of(Suit.spades, 9),
        52: PlayingCard.of(Suit.spades, 6),
        53: PlayingCard.of(Suit.hearts, 7),
      }, deck(options)),
      options,
    );
  }

  @override
  List<TutorialStep> get tutorialSteps => const [
    TutorialStep(
      'The goal is to build eight runs from king down to ace, each in one '
      'suit. This game uses spades and hearts.',
    ),
    TutorialStep(
      'You can put a card on one that is one rank higher. Move the 8 of spades '
      'onto the 9 of spades.',
      Move(9, 10),
    ),
    TutorialStep(
      'That turned over the card underneath. Suits don\'t have to match, so '
      'move the 6 of spades onto the 7 of hearts.',
      Move(11, 12),
    ),
    TutorialStep(
      'Those two can\'t move together, because they are different suits. The 9 '
      'and 8 of spades match, so they can. Tap the 9 to move both onto the 10 '
      'of spades.',
      Move(10, 13, 2),
    ),
    TutorialStep(
      'When you run out of good moves, tap the stock. It deals one card onto '
      'every column.',
      _dealRow,
    ),
    TutorialStep(
      'When you complete a run from king to ace in one suit, it leaves the '
      'table. Empty columns are useful because any card can go there, but '
      'normally you have to fill them before you can deal again.',
    ),
  ];
}
