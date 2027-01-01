import '../cards/playing_card.dart';
import 'move.dart';
import 'solver.dart';
import 'table_shape.dart';

/// A solitaire game in progress: a deal plus the moves made so far.
///
/// The piles are always the result of replaying [moves] on [deal], so undo and
/// saved games both come from that one list.
abstract class Solitaire {
  /// With [dealt] false the piles start empty, for [copyPiles] to fill.
  Solitaire(List<PlayingCard> deal, this.options, {bool dealt = true})
    : deal = dealt ? List.unmodifiable(deal) : deal {
    if (!dealt) return;
    if (deal.length != cardCount || deal.toSet().length != cardCount) {
      throw ArgumentError('A deal needs $cardCount different cards');
    }
    _reset();
  }

  final List<PlayingCard> deal;

  /// The rule settings this game was dealt with.
  final Map<String, int> options;

  final List<Move> _moves = [];

  /// The cards in each pile, bottom first. Only the game itself changes these.
  List<List<PlayingCard>> piles = const [];

  /// How many cards at the bottom of each pile are face down.
  List<int> faceDownCounts = const [];

  /// Times the waste has been turned back into the stock.
  int recycles = 0;

  // What each game defines.

  int get cardCount => 52;
  int get pileCount;
  TableShape get shape;
  bool get isWon;

  /// Fills the empty [piles] and [faceDownCounts] from [deal].
  void layOut();

  bool isLegal(Move move);

  /// Changes the piles for a move already known to be legal.
  void perform(Move move);

  /// Whether the top [count] cards of [pile] can be picked up together.
  bool canPick(int pile, int count);

  /// What tapping the top [count] cards of [pile] could do. If there are
  /// several answers, the player is asked to tap the other card too.
  List<Move> tapMoves(int pile, int count);

  /// An empty game of the same kind, deal and options.
  Solitaire blank();

  /// The moves worth trying from here, for the solver and for noticing that
  /// there are none left.
  List<Move> candidates();

  /// Roughly how far from won this is. Lower is better.
  num get distance;

  // What a game may refine.

  /// The one way to write moves that amount to the same thing.
  Move canonical(Move move) => move;

  /// Passes left through the stock including this one, or null if unlimited or
  /// not a thing in this game.
  int? get passesLeft => null;

  /// Whether [candidates] leaves nothing out, so that a failed search proves
  /// the game can't be won.
  bool get searchIsComplete => false;

  /// Groups of piles that are interchangeable, which shortens searches.
  List<(int, int)> get interchangeable => const [];

  /// A card the app may put away on its own, if the player wants that.
  Move? safeMove() => null;

  /// The moves that finish a game with nothing left to decide.
  List<Move>? finishingMoves() => null;

  /// Moves that win from here, if they can be found within [effort] steps.
  Solution findWin({int effort = 3000}) => solve(this, effort);

  // Shared by all games.

  List<Move> get moves => List.unmodifiable(_moves);
  int get moveCount => _moves.length;
  bool get canUndo => _moves.isNotEmpty;
  List<PlayingCard> pile(int index) => List.unmodifiable(piles[index]);
  int faceDown(int pile) => faceDownCounts[pile];
  bool get isStuck => !isWon && candidates().isEmpty;

  void _reset() {
    piles = List.generate(pileCount, (_) => []);
    faceDownCounts = List.filled(pileCount, 0);
    recycles = 0;
    layOut();
  }

  /// A game with the same cards on the table but no history.
  Solitaire copyPiles() => blank()
    ..piles = [for (final pile in piles) List.of(pile)]
    ..faceDownCounts = List.of(faceDownCounts)
    ..recycles = recycles;

  /// Makes [move] if it is legal, and says whether it was.
  bool play(Move move) {
    if (move.from < 0 || move.from >= pileCount) return false;
    if (move.to < 0 || move.to >= pileCount || move.from == move.to) {
      return false;
    }
    if (!isLegal(move)) return false;
    _moves.add(move);
    perform(move);
    return true;
  }

  /// Takes back the player's last move and any automatic moves after it.
  void undo() {
    while (_moves.isNotEmpty && _moves.removeLast().auto) {}
    _reset();
    _moves.forEach(perform);
  }

  void restart() {
    _moves.clear();
    _reset();
  }

  /// Takes [count] cards off a pile and turns over the card left on top.
  List<PlayingCard> take(int from, int count) {
    final source = piles[from];
    final start = source.length - count;
    final cards = source.sublist(start);
    source.length = start;
    if (faceDownCounts[from] > 0 && faceDownCounts[from] == start) {
      faceDownCounts[from]--;
    }
    return cards;
  }

  /// The next useful move with the ones to follow it, or why there is none.
  Solution hint() {
    final solution = findWin();
    if (solution.moves != null || solution.isHopeless) return solution;
    Move? best;
    var bestDistance = distance;
    for (final move in candidates()) {
      final after = copyPiles()..perform(move);
      if (after.distance < bestDistance) {
        bestDistance = after.distance;
        best = move;
      }
    }
    return Solution(best == null ? null : [best]);
  }

  Map<String, Object> toJson() => {
    'deal': [for (final card in deal) card.id],
    'rules': options,
    'moves': [for (final move in _moves) move.toJson()],
  };

  /// Replays saved moves. Throws if they couldn't have been played.
  void replay(List<dynamic> saved) {
    for (final move in saved) {
      if (!play(Move.fromJson(move as List))) {
        throw const FormatException('Saved game has an illegal move');
      }
    }
  }
}

/// Four foundations built up by suit from the ace, over columns built down in
/// alternating colors.
mixin SuitFoundations on Solitaire {
  int get firstFoundation;

  /// Piles whose top card can go to a foundation.
  Iterable<int> get foundationSources;

  bool isFoundation(int pile) =>
      pile >= firstFoundation && pile < firstFoundation + 4;

  @override
  bool get isWon => cardsHome == 52;

  int get cardsHome {
    var total = 0;
    for (var f = firstFoundation; f < firstFoundation + 4; f++) {
      total += piles[f].length;
    }
    return total;
  }

  bool fitsFoundation(PlayingCard card, int foundation) {
    final pile = piles[foundation];
    return pile.isEmpty
        ? card.rank == 1
        : card.suit == pile.last.suit && card.rank == pile.last.rank + 1;
  }

  bool fitsColumn(PlayingCard card, PlayingCard onto) =>
      card.isRed != onto.isRed && card.rank == onto.rank - 1;

  int foundationHeight(Suit suit) {
    for (var f = firstFoundation; f < firstFoundation + 4; f++) {
      if (piles[f].isNotEmpty && piles[f].first.suit == suit) {
        return piles[f].length;
      }
    }
    return 0;
  }

  /// A move of a card to the foundations. With [safeOnly], only cards that
  /// can't be needed in the columns any more.
  Move? foundationMove({bool safeOnly = false}) {
    for (final from in foundationSources) {
      if (piles[from].isEmpty) continue;
      final card = piles[from].last;
      if (safeOnly && !_isSafe(card)) continue;
      for (var to = firstFoundation; to < firstFoundation + 4; to++) {
        if (fitsFoundation(card, to)) return Move(from, to);
      }
    }
    return null;
  }

  bool _isSafe(PlayingCard card) {
    if (card.rank <= 2) return true;
    return Suit.values
        .where((s) => s.isRed != card.isRed)
        .every((s) => foundationHeight(s) >= card.rank - 1);
  }

  /// Taking a card back from a foundation isn't worth searching, but it is
  /// still a move the player could make.
  @override
  bool get isStuck {
    if (!super.isStuck) return false;
    for (var from = firstFoundation; from < firstFoundation + 4; from++) {
      for (var to = 0; to < pileCount; to++) {
        if (to != from && isLegal(Move(from, to))) return false;
      }
    }
    return true;
  }

  @override
  Move? safeMove() => foundationMove(safeOnly: true);

  /// Turns over more stock while finishing, if the game has one.
  Move? get nextFromStock => null;

  /// Once every card is face up, sends them all to the foundations, if that
  /// works without moving any between columns.
  @override
  List<Move>? finishingMoves() {
    if (isWon || faceDownCounts.any((n) => n > 0)) return null;
    final ahead = copyPiles() as SuitFoundations;
    final result = <Move>[];
    var idle = 0;
    while (!ahead.isWon) {
      var move = ahead.foundationMove();
      if (move == null) {
        if (++idle > 52) return null;
        move = ahead.nextFromStock;
        if (move == null) return null;
      } else {
        idle = 0;
      }
      ahead.perform(move);
      result.add(move.asAuto);
    }
    return result;
  }

  /// Cards lying on top of the next card each suit needs.
  int get cardsInTheWay {
    var total = 0;
    final heights = [for (final suit in Suit.values) foundationHeight(suit)];
    for (final pile in piles) {
      for (var i = 0; i < pile.length; i++) {
        if (pile[i].rank == heights[pile[i].suit.index] + 1) {
          total += pile.length - 1 - i;
        }
      }
    }
    return total;
  }
}
