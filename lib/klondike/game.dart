import 'dart:math';

import '../cards/playing_card.dart';

/// The rules fixed when a game is dealt.
class KlondikeRules {
  const KlondikeRules({
    this.drawCount = 1,
    this.maxPasses = 0,
    this.anyCardOnEmpty = false,
  });

  /// Cards turned over from the stock at a time: 1 or 3.
  final int drawCount;

  /// How many times the stock may be gone through. 0 means no limit.
  final int maxPasses;

  /// Whether any card, not only a king, may start an empty column.
  final bool anyCardOnEmpty;

  Map<String, Object> toJson() => {
    'draw': drawCount,
    'passes': maxPasses,
    'anyEmpty': anyCardOnEmpty,
  };

  factory KlondikeRules.fromJson(Map<String, dynamic> json) => KlondikeRules(
    drawCount: json['draw'] as int,
    maxPasses: json['passes'] as int,
    anyCardOnEmpty: json['anyEmpty'] as bool,
  );
}

/// Pile numbers: 0 stock, 1 waste, 2-5 foundations, 6-12 tableau columns.
const stock = 0;
const waste = 1;
const firstFoundation = 2;
const firstColumn = 6;
const pileCount = 13;

bool isFoundation(int pile) => pile >= firstFoundation && pile < firstColumn;
bool isColumn(int pile) => pile >= firstColumn && pile < pileCount;

/// Moves [count] cards between piles. Stock to waste is a draw, and waste to
/// stock turns the whole waste over. An [auto] move was made by the app, and is
/// undone together with the player's move before it.
class Move {
  const Move(this.from, this.to, [this.count = 1, this.auto = false]);

  final int from;
  final int to;
  final int count;
  final bool auto;

  static const draw = Move(stock, waste);
  static const recycle = Move(waste, stock);

  Move get asAuto => Move(from, to, count, true);

  List<int> toJson() => [from, to, count, auto ? 1 : 0];

  factory Move.fromJson(List<dynamic> json) =>
      Move(json[0] as int, json[1] as int, json[2] as int, json[3] == 1);

  @override
  bool operator ==(Object other) =>
      other is Move &&
      other.from == from &&
      other.to == to &&
      other.count == count;

  @override
  int get hashCode => Object.hash(from, to, count);

  @override
  String toString() => 'Move($from -> $to x$count${auto ? ' auto' : ''})';
}

/// A game of Klondike: a deal plus the moves made so far.
///
/// The piles are always the result of replaying [moves] on [deal], so undo and
/// saved games both come from that one list.
class KlondikeGame {
  KlondikeGame(List<PlayingCard> deal, this.rules)
    : deal = List.unmodifiable(deal) {
    if (deal.length != 52 || deal.toSet().length != 52) {
      throw ArgumentError('A deal needs all 52 cards');
    }
    _layOut();
  }

  factory KlondikeGame.shuffled(KlondikeRules rules, [Random? random]) =>
      KlondikeGame(fullDeck()..shuffle(random), rules);

  /// A deal that is known to be winnable, because a simple player won it.
  /// Null if none turns up in [attempts], which happens with very strict rules.
  static KlondikeGame? winnable(
    KlondikeRules rules, [
    Random? random,
    int attempts = 400,
  ]) {
    for (var i = 0; i < attempts; i++) {
      final game = KlondikeGame.shuffled(rules, random);
      if (game.copy().playOut()) return game;
    }
    return null;
  }

  final List<PlayingCard> deal;
  final KlondikeRules rules;

  final List<Move> _moves = [];
  List<Move> get moves => List.unmodifiable(_moves);

  late List<List<PlayingCard>> _piles;
  late List<int> _faceDown;
  late int _recycles;

  List<PlayingCard> pile(int index) => List.unmodifiable(_piles[index]);

  /// Number of face-down cards at the base of a column.
  int faceDown(int pile) => _faceDown[pile];

  int get moveCount => _moves.length;
  bool get canUndo => _moves.isNotEmpty;
  bool get isWon =>
      [for (var f = firstFoundation; f < firstColumn; f++) _piles[f].length]
          .every((length) => length == 13);

  /// Passes left through the stock including this one, or null if unlimited.
  int? get passesLeft =>
      rules.maxPasses == 0 ? null : rules.maxPasses - _recycles;

  void _layOut() {
    _piles = List.generate(pileCount, (_) => []);
    _faceDown = List.filled(pileCount, 0);
    _recycles = 0;
    var next = 0;
    for (var c = 0; c < 7; c++) {
      _piles[firstColumn + c].addAll(deal.getRange(next, next + c + 1));
      _faceDown[firstColumn + c] = c;
      next += c + 1;
    }
    _piles[stock].addAll(deal.skip(next));
  }

  KlondikeGame copy() {
    final other = KlondikeGame(deal, rules);
    for (final move in _moves) {
      other._apply(move);
    }
    return other;
  }

  bool isLegal(Move move) {
    final Move(:from, :to, :count) = move;
    if (from < 0 || from >= pileCount || to < 0 || to >= pileCount) {
      return false;
    }
    if (from == to) return false;
    if (from == stock) return to == waste && _piles[stock].isNotEmpty;
    if (to == stock) {
      return from == waste &&
          _piles[stock].isEmpty &&
          _piles[waste].isNotEmpty &&
          (passesLeft ?? 2) > 1;
    }
    if (to == waste) return false;

    final source = _piles[from];
    if (count < 1 || count > source.length - _faceDown[from]) return false;
    if (!isColumn(from) && count != 1) return false;
    final card = source[source.length - count];
    final target = _piles[to];

    if (isFoundation(to)) {
      if (isFoundation(from) || count != 1) return false;
      return target.isEmpty
          ? card.rank == 1
          : card.suit == target.last.suit && card.rank == target.last.rank + 1;
    }
    if (target.isEmpty) return rules.anyCardOnEmpty || card.rank == 13;
    return card.isRed != target.last.isRed && card.rank == target.last.rank - 1;
  }

  /// Makes [move] if it is legal, and says whether it was.
  bool play(Move move) {
    if (!isLegal(move)) return false;
    _apply(move);
    return true;
  }

  void _apply(Move move) {
    _moves.add(move);
    final Move(:from, :to, :count) = move;
    final source = _piles[from];
    final target = _piles[to];
    if (from == stock) {
      for (var i = 0; i < rules.drawCount && source.isNotEmpty; i++) {
        target.add(source.removeAt(0));
      }
      return;
    }
    if (to == stock) {
      target.addAll(source);
      source.clear();
      _recycles++;
      return;
    }
    final start = source.length - count;
    target.addAll(source.getRange(start, source.length));
    source.length = start;
    if (_faceDown[from] > 0 && _faceDown[from] == source.length) {
      _faceDown[from]--;
    }
  }

  /// Takes back the player's last move and any automatic moves after it.
  void undo() {
    while (_moves.isNotEmpty && _moves.removeLast().auto) {}
    final kept = [..._moves];
    _moves.clear();
    _layOut();
    kept.forEach(_apply);
  }

  void restart() {
    _moves.clear();
    _layOut();
  }

  /// Where a tap sends the top [count] cards of [from], or null if nowhere.
  Move? bestMoveFrom(int from, int count) {
    for (var to = firstFoundation; to < firstColumn; to++) {
      final move = Move(from, to, count);
      if (isLegal(move)) return move;
    }
    Move? toEmpty;
    for (var to = firstColumn; to < pileCount; to++) {
      final move = Move(from, to, count);
      if (!isLegal(move)) continue;
      if (_piles[to].isNotEmpty) return move;
      // Shifting a whole column to another empty one changes nothing.
      if (isColumn(from) && count == _piles[from].length) continue;
      toEmpty ??= move;
    }
    return toEmpty;
  }

  /// A move of a card to the foundations. With [safeOnly], only cards that
  /// can't be needed in the columns any more.
  Move? foundationMove({bool safeOnly = false}) {
    for (final from in [
      waste,
      for (var c = firstColumn; c < pileCount; c++) c,
    ]) {
      if (_piles[from].isEmpty) continue;
      if (safeOnly && !_isSafe(_piles[from].last)) continue;
      for (var to = firstFoundation; to < firstColumn; to++) {
        final move = Move(from, to);
        if (isLegal(move)) return move;
      }
    }
    return null;
  }

  bool _isSafe(PlayingCard card) {
    if (card.rank <= 2) return true;
    final opposite = Suit.values.where((s) => s.isRed != card.isRed);
    return opposite.every((s) => _foundationHeight(s) >= card.rank - 1);
  }

  int _foundationHeight(Suit suit) {
    for (var f = firstFoundation; f < firstColumn; f++) {
      if (_piles[f].isNotEmpty && _piles[f].first.suit == suit) {
        return _piles[f].length;
      }
    }
    return 0;
  }

  /// A move that makes progress without touching the stock.
  Move? _progressMove() {
    final safe = foundationMove(safeOnly: true);
    if (safe != null) return safe;

    // Uncover a face-down card, working on the shortest stacks last so the
    // deepest ones open up first.
    final columns = [for (var c = firstColumn; c < pileCount; c++) c]
      ..sort((a, b) => _faceDown[b].compareTo(_faceDown[a]));
    for (final from in columns) {
      if (_piles[from].isEmpty) continue;
      final move = bestMoveFrom(from, _piles[from].length - _faceDown[from]);
      if (move != null && _faceDown[from] > 0) return move;
    }

    if (_piles[waste].isNotEmpty) {
      for (var to = firstColumn; to < pileCount; to++) {
        final move = Move(waste, to);
        if (isLegal(move)) return move;
      }
    }

    final toFoundation = foundationMove();
    if (toFoundation != null) return toFoundation;

    // Clear a column when there is something to put in the space.
    for (final from in columns) {
      if (_piles[from].isEmpty || _faceDown[from] > 0) continue;
      final move = bestMoveFrom(from, _piles[from].length);
      if (move != null && _kingIsWaiting) return move;
    }

    // Shift part of a run when that frees a card for the foundations.
    for (final from in columns) {
      final faceUp = _piles[from].length - _faceDown[from];
      for (var count = 1; count < faceUp; count++) {
        final freed = _piles[from][_piles[from].length - count - 1];
        if (_foundationHeight(freed.suit) != freed.rank - 1) continue;
        for (var to = firstColumn; to < pileCount; to++) {
          final move = Move(from, to, count);
          if (isLegal(move)) return move;
        }
      }
    }
    return null;
  }

  bool get _kingIsWaiting {
    if (rules.anyCardOnEmpty) return true;
    if (_piles[waste].any((c) => c.rank == 13)) return true;
    if (_piles[stock].any((c) => c.rank == 13)) return true;
    for (var c = firstColumn; c < pileCount; c++) {
      if (_faceDown[c] > 0 && _piles[c][_faceDown[c]].rank == 13) return true;
    }
    return false;
  }

  /// The next useful move, or null if this simple search finds none.
  Move? hint() {
    final move = _progressMove();
    if (move != null) return move;
    // Going through the stock only helps if it turns up a card that plays.
    final ahead = copy();
    for (var i = 0; i < 52; i++) {
      if (!ahead.play(Move.draw) && !ahead.play(Move.recycle)) return null;
      if (ahead._progressMove() != null) {
        return _piles[stock].isEmpty ? Move.recycle : Move.draw;
      }
    }
    return null;
  }

  /// Plays by following hints to the end, and says whether that won.
  bool playOut() {
    for (var i = 0; i < 400 && !isWon; i++) {
      final move = hint();
      if (move == null) return false;
      _apply(move);
    }
    return isWon;
  }

  /// The moves that finish the game once every card is face up, or null if it
  /// can't be finished just by sending cards to the foundations.
  List<Move>? finishingMoves() {
    if (isWon || _faceDown.any((n) => n > 0)) return null;
    final ahead = copy();
    var idle = 0;
    while (!ahead.isWon) {
      final move = ahead.foundationMove();
      if (move != null) {
        ahead._apply(move.asAuto);
        idle = 0;
        continue;
      }
      if (++idle > 52) return null;
      if (!ahead.play(Move.draw.asAuto) && !ahead.play(Move.recycle.asAuto)) {
        return null;
      }
    }
    return ahead._moves.sublist(_moves.length);
  }

  Map<String, Object> toJson() => {
    'deal': [for (final card in deal) card.id],
    'rules': rules.toJson(),
    'moves': [for (final move in _moves) move.toJson()],
  };

  /// Throws if the data doesn't describe a game that could have been played.
  factory KlondikeGame.fromJson(Map<String, dynamic> json) {
    final game = KlondikeGame([
      for (final id in json['deal'] as List) PlayingCard(id as int),
    ], KlondikeRules.fromJson(json['rules'] as Map<String, dynamic>));
    for (final move in json['moves'] as List) {
      if (!game.play(Move.fromJson(move as List))) {
        throw const FormatException('Saved game has an illegal move');
      }
    }
    return game;
  }
}
