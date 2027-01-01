import 'dart:typed_data';

import 'move.dart';
import 'solitaire.dart';

/// The result of looking for a way to win.
class Solution {
  const Solution(this.moves, {this.isHopeless = false});

  /// What to play next, or null if nothing was found.
  final List<Move>? moves;

  /// Whether the search proved that the game can't be won.
  final bool isHopeless;
}

class _Node {
  _Node(this.game, this.parent, this.move, this.priority, this.order);
  final Solitaire game;
  final _Node? parent;
  final Move? move;
  final double priority;
  final int order;

  // Newer positions go first among equals, which digs deep quickly.
  bool isBefore(_Node other) =>
      priority < other.priority ||
      priority == other.priority && order > other.order;
}

/// Looks for a win from [start], trying the most promising positions first and
/// giving up after [effort] of them.
Solution solve(Solitaire start, int effort) {
  if (start.isWon) return const Solution([]);
  final heap = _Heap()
    ..add(_Node(start.copyPiles(), null, null, start.distance.toDouble(), 0));
  final seen = {_describe(start)};
  var order = 0;
  for (var tried = 0; tried < effort; tried++) {
    if (heap.isEmpty) {
      return Solution(null, isHopeless: start.searchIsComplete);
    }
    final node = heap.removeFirst();
    for (final move in node.game.candidates()) {
      final next = node.game.copyPiles()..perform(move);
      if (!seen.add(_describe(next))) continue;
      final child = _Node(next, node, move, next.distance.toDouble(), ++order);
      if (next.isWon) return Solution(_path(child));
      heap.add(child);
    }
  }
  return const Solution(null);
}

List<Move> _path(_Node end) {
  final moves = <Move>[];
  var node = end;
  while (node.parent != null) {
    moves.add(node.move!);
    node = node.parent!;
  }
  return moves.reversed.toList();
}

/// A text that is the same for positions that play the same.
String _describe(Solitaire game) {
  final piles = <String>[];
  for (var p = 0; p < game.pileCount; p++) {
    final cards = game.piles[p];
    final codes = Uint16List(cards.length + 1);
    codes[0] = 1000 + game.faceDownCounts[p];
    for (var i = 0; i < cards.length; i++) {
      // Copies of the same card are interchangeable.
      codes[i + 1] = cards[i].id % 52 + 1;
    }
    piles.add(String.fromCharCodes(codes));
  }
  for (final (start, end) in game.interchangeable) {
    piles.setRange(start, end, piles.sublist(start, end)..sort());
  }
  piles.add('${game.recycles}');
  return piles.join();
}

class _Heap {
  final List<_Node> _items = [];

  bool get isEmpty => _items.isEmpty;

  void add(_Node node) {
    _items.add(node);
    var i = _items.length - 1;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      if (!node.isBefore(_items[parent])) break;
      _items[i] = _items[parent];
      i = parent;
    }
    _items[i] = node;
  }

  _Node removeFirst() {
    final first = _items.first;
    final last = _items.removeLast();
    if (_items.isEmpty) return first;
    var i = 0;
    while (true) {
      var child = 2 * i + 1;
      if (child >= _items.length) break;
      if (child + 1 < _items.length &&
          _items[child + 1].isBefore(_items[child])) {
        child++;
      }
      if (!_items[child].isBefore(last)) break;
      _items[i] = _items[child];
      i = child;
    }
    _items[i] = last;
    return first;
  }
}
