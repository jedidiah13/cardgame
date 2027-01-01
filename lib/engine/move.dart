/// Moves [count] cards from one pile to another. What that means exactly is up
/// to the game. An [auto] move was made by the app, and is undone together with
/// the player's move before it.
class Move {
  const Move(this.from, this.to, [this.count = 1, this.auto = false]);

  final int from;
  final int to;
  final int count;
  final bool auto;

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
