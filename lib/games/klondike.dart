import '../cards/playing_card.dart';
import '../engine/game_info.dart';
import '../engine/move.dart';
import '../engine/options.dart';
import '../engine/solitaire.dart';
import '../engine/solver.dart';
import '../engine/table_shape.dart';

const _stock = 0;
const _waste = 1;
const _firstColumn = 6;
const _pileCount = 13;
const _draw = Move(_stock, _waste);
const _recycle = Move(_waste, _stock);

/// Piles: 0 stock, 1 waste, 2-5 foundations, 6-12 columns.
class Klondike extends Solitaire with SuitFoundations {
  Klondike(super.deal, super.options, {super.dealt});

  int get _drawCount => options['draw']!;
  int get _maxPasses => options['passes']!;
  bool get _anyOnEmpty => options['anyEmpty'] == 1;

  @override
  int get pileCount => _pileCount;
  @override
  int get firstFoundation => 2;
  @override
  Iterable<int> get foundationSources => [
    _waste,
    for (var c = _firstColumn; c < _pileCount; c++) c,
  ];
  @override
  Klondike blank() => Klondike(deal, options, dealt: false);

  @override
  TableShape get shape => TableShape(
    columns: 7,
    rows: 3.1,
    spots: [
      const Spot(6, 0, slot: Slot.stock, mirrors: true),
      Spot(5, 0, mirrors: true, fan: _drawCount == 3 ? Fan.sideways : Fan.none),
      for (var i = 0; i < 4; i++)
        Spot(i.toDouble(), 0, slot: Slot.ace, mirrors: true),
      for (var i = 0; i < 7; i++) Spot(i.toDouble(), 1.14, fan: Fan.down),
    ],
  );

  @override
  int? get passesLeft => _maxPasses == 0 ? null : _maxPasses - recycles;

  @override
  void layOut() {
    var next = 0;
    for (var c = 0; c < 7; c++) {
      piles[_firstColumn + c].addAll(deal.getRange(next, next + c + 1));
      faceDownCounts[_firstColumn + c] = c;
      next += c + 1;
    }
    piles[_stock].addAll(deal.skip(next));
  }

  bool _isColumn(int pile) => pile >= _firstColumn;

  @override
  bool isLegal(Move move) {
    final Move(:from, :to, :count) = move;
    if (from == _stock) return to == _waste && piles[_stock].isNotEmpty;
    if (to == _stock) {
      return from == _waste &&
          piles[_stock].isEmpty &&
          piles[_waste].isNotEmpty &&
          (passesLeft ?? 2) > 1;
    }
    if (to == _waste || !canPick(from, count)) return false;
    final card = piles[from][piles[from].length - count];
    if (isFoundation(to)) {
      return !isFoundation(from) && count == 1 && fitsFoundation(card, to);
    }
    return piles[to].isEmpty
        ? _anyOnEmpty || card.rank == 13
        : fitsColumn(card, piles[to].last);
  }

  @override
  bool canPick(int pile, int count) =>
      pile != _stock &&
      count >= 1 &&
      count <= piles[pile].length - faceDownCounts[pile] &&
      (_isColumn(pile) || count == 1);

  @override
  void perform(Move move) {
    final Move(:from, :to, :count) = move;
    if (from == _stock) {
      for (var i = 0; i < _drawCount && piles[_stock].isNotEmpty; i++) {
        piles[_waste].add(piles[_stock].removeAt(0));
      }
    } else if (to == _stock) {
      piles[_stock].addAll(piles[_waste]);
      piles[_waste].clear();
      recycles++;
    } else {
      piles[to].addAll(take(from, count));
    }
  }

  @override
  Move? get nextFromStock => isLegal(_draw)
      ? _draw
      : isLegal(_recycle)
      ? _recycle
      : null;

  @override
  List<Move> tapMoves(int pile, int count) => [
    if (pile == _stock)
      ?nextFromStock
    else if (!isFoundation(pile) && canPick(pile, count))
      ?_bestMove(pile, count),
  ];

  Move? _bestMove(int from, int count) {
    for (var to = firstFoundation; to < _firstColumn; to++) {
      final move = Move(from, to, count);
      if (isLegal(move)) return move;
    }
    Move? toEmpty;
    for (var to = _firstColumn; to < _pileCount; to++) {
      final move = Move(from, to, count);
      if (to == from || !isLegal(move)) continue;
      if (piles[to].isNotEmpty) return move;
      // Shifting a whole column to another empty one changes nothing.
      if (_isColumn(from) && count == piles[from].length) continue;
      toEmpty ??= move;
    }
    return toEmpty;
  }

  @override
  List<Move> candidates() => [
    ?foundationMove(),
    for (final from in foundationSources)
      for (var count = piles[from].length; count >= 1; count--)
        if (canPick(from, count)) ?_bestMove(from, count),
    ?nextFromStock,
  ];

  @override
  num get distance => 52 - cardsHome + faceDownCounts.reduce((a, b) => a + b);

  // Klondike has its own player instead of the shared solver. It only uses
  // cards the player can see or will see by going through the stock.

  /// A move that makes progress without touching the stock.
  Move? _progressMove() {
    final safe = safeMove();
    if (safe != null) return safe;

    // Uncover a face-down card, starting with the deepest stacks.
    final columns = [for (var c = _firstColumn; c < _pileCount; c++) c]
      ..sort((a, b) => faceDownCounts[b].compareTo(faceDownCounts[a]));
    for (final from in columns) {
      if (piles[from].isEmpty || faceDownCounts[from] == 0) continue;
      final move = _bestMove(from, piles[from].length - faceDownCounts[from]);
      if (move != null) return move;
    }

    if (piles[_waste].isNotEmpty) {
      for (var to = _firstColumn; to < _pileCount; to++) {
        final move = Move(_waste, to);
        if (isLegal(move)) return move;
      }
    }

    final toFoundation = foundationMove();
    if (toFoundation != null) return toFoundation;

    // Clear a column when there is something to put in the space.
    if (_kingIsWaiting) {
      for (final from in columns) {
        if (piles[from].isEmpty || faceDownCounts[from] > 0) continue;
        final move = _bestMove(from, piles[from].length);
        if (move != null) return move;
      }
    }

    // Shift part of a run when that frees a card for the foundations.
    for (final from in columns) {
      final faceUp = piles[from].length - faceDownCounts[from];
      for (var count = 1; count < faceUp; count++) {
        final freed = piles[from][piles[from].length - count - 1];
        if (foundationHeight(freed.suit) != freed.rank - 1) continue;
        for (var to = _firstColumn; to < _pileCount; to++) {
          final move = Move(from, to, count);
          if (to != from && isLegal(move)) return move;
        }
      }
    }
    return null;
  }

  bool get _kingIsWaiting {
    if (_anyOnEmpty) return true;
    if (piles[_waste].any((c) => c.rank == 13)) return true;
    if (piles[_stock].any((c) => c.rank == 13)) return true;
    for (var c = _firstColumn; c < _pileCount; c++) {
      final down = faceDownCounts[c];
      if (down > 0 && piles[c][down].rank == 13) return true;
    }
    return false;
  }

  Move? _nextMove() {
    final move = _progressMove();
    if (move != null) return move;
    // Going through the stock only helps if it turns up a card that plays.
    final ahead = copyPiles() as Klondike;
    for (var i = 0; i < 52; i++) {
      final turn = ahead.nextFromStock;
      if (turn == null) return null;
      ahead.perform(turn);
      if (ahead._progressMove() != null) return nextFromStock;
    }
    return null;
  }

  @override
  Solution hint() {
    final move = _nextMove();
    return Solution(move == null ? null : [move]);
  }

  @override
  Solution findWin({int effort = 400}) {
    final ahead = copyPiles() as Klondike;
    final path = <Move>[];
    for (var i = 0; i < effort && !ahead.isWon; i++) {
      final move = ahead._nextMove();
      if (move == null) break;
      ahead.perform(move);
      path.add(move);
    }
    return Solution(ahead.isWon ? path : null);
  }
}

class KlondikeInfo extends GameInfo {
  const KlondikeInfo();

  @override
  String get id => 'klondike';
  @override
  String get name => 'Klondike';
  @override
  String get tagline => 'The classic game of solitaire';
  @override
  List<PlayingCard> get emblem => [
    PlayingCard.of(Suit.spades, 13),
    PlayingCard.of(Suit.hearts, 12),
    PlayingCard.of(Suit.clubs, 11),
  ];
  @override
  bool get hasFoundations => true;
  @override
  int get dealEffort => 400;

  @override
  List<Option> get ruleOptions => const [
    Option(
      'draw',
      'Cards drawn at a time',
      choices: {1: '1', 3: '3'},
      normal: 1,
      summary: {1: 'draw 1', 3: 'draw 3'},
    ),
    Option(
      'passes',
      'Times through the stock',
      choices: {0: 'No limit', 3: '3', 1: '1'},
      normal: 0,
      summary: {3: '3 times through the stock', 1: 'once through the stock'},
    ),
    Option(
      'anyEmpty',
      'Any card in an empty column',
      detail: 'Normally only a king can go there',
      normal: 0,
      summary: {1: 'any card in an empty column'},
    ),
  ];
  @override
  Map<String, int> get easy => const {};
  @override
  Map<String, int> get hard => const {'draw': 3, 'passes': 3};

  @override
  Klondike create(List<PlayingCard> deal, Map<String, int> options) =>
      Klondike(deal, options);

  @override
  Map<String, List<String>> howToPlay(OptionValues options) => {
    'Goal': [
      'Move all 52 cards to the four foundations at the top. Each foundation '
          'holds one suit, built up from ace to king.',
    ],
    'The table': [
      'There are seven columns. Only the last card in each starts face up. The '
          'rest of the cards are in the stock, the face-down pile in the top '
          'corner.',
    ],
    'Moving cards': [
      'In the columns, build down in alternating suit colors. For example, a 6 '
          'of clubs can go on a 7 of hearts or a 7 of diamonds.',
      'You can move several face-up cards together when they are already in '
          'order.',
      'When you move the last face-up card off a face-down one, the face-down '
          'card turns over.',
      options.isOn('anyEmpty')
          ? 'Any card can go in an empty column.'
          : 'Only a king, or a run that starts with a king, can go in an empty '
                'column.',
      'You can drag the top card of a foundation back to a column if you need '
          'it.',
    ],
    'Using the stock': [
      options['draw'] == 1
          ? 'Tap the stock to turn over one card. You can play that card on a '
                'column or a foundation.'
          : 'Tap the stock to turn over three cards. You can only play the top '
                'one, which then frees the card under it.',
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
      'Uncover face-down cards early, and try not to empty a column unless you '
          'have something to put there.',
    ],
  };

  @override
  Klondike tutorialGame() => Klondike(
    arrangedDeal({
      0: PlayingCard.of(Suit.hearts, 7),
      1: PlayingCard.of(Suit.spades, 1),
      2: PlayingCard.of(Suit.clubs, 6),
      3: PlayingCard.of(Suit.hearts, 4),
      4: PlayingCard.of(Suit.spades, 2),
      5: PlayingCard.of(Suit.hearts, 13),
      9: PlayingCard.of(Suit.spades, 8),
      14: PlayingCard.of(Suit.clubs, 3),
      20: PlayingCard.of(Suit.spades, 9),
      27: PlayingCard.of(Suit.clubs, 11),
      28: PlayingCard.of(Suit.diamonds, 5),
    }),
    const {'draw': 1, 'passes': 0, 'anyEmpty': 0},
  );

  @override
  List<TutorialStep> get tutorialSteps => const [
    TutorialStep(
      'The goal is to move every card to the four spaces marked A, called the '
      'foundations. Each one takes a single suit, in order from ace to king.',
    ),
    TutorialStep(
      'In the columns, cards go in descending order and alternate suit colors. '
      'Move the 6 of clubs onto the 7 of hearts. Tap it or drag it.',
      Move(7, 6),
    ),
    TutorialStep(
      'That turned over the card underneath, and it is an ace. Aces start the '
      'foundations, so send the ace of spades up.',
      Move(7, 2),
    ),
    TutorialStep(
      'Now you have an empty column. Only a king can go there, so move the '
      'king of hearts into it.',
      Move(8, 7),
    ),
    TutorialStep(
      'The 2 of spades turned over, and its ace is already up. Send the 2 to '
      'the foundation too.',
      Move(8, 2),
    ),
    TutorialStep(
      'Cards already in order can move together. Tap or drag the 7 of hearts '
      'to move it and the 6 of clubs onto the 8 of spades.',
      Move(6, 9, 2),
    ),
    TutorialStep(
      'When you need another card, use the stock, the face-down pile at the '
      'top. Tap it to turn over a card.',
      _draw,
    ),
    TutorialStep(
      'You can play the card you just turned over. Move the 5 of diamonds onto '
      'the 6 of clubs.',
      Move(_waste, 9),
    ),
    TutorialStep(
      'When the stock runs out, tap its empty space to go through it again. '
      'Some settings turn over three cards at a time or limit how often you '
      'can do this.',
    ),
  ];
}
