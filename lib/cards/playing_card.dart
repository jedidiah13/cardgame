enum Suit {
  spades,
  hearts,
  clubs,
  diamonds;

  bool get isRed => this == hearts || this == diamonds;
}

/// One card. Ids 0 to 51 are a standard deck. Games that need several copies of
/// a card add multiples of 52, so that every card still has its own id.
extension type const PlayingCard(int id) {
  PlayingCard.of(Suit suit, int rank) : this(suit.index * 13 + rank - 1);

  Suit get suit => Suit.values[id % 52 ~/ 13];

  /// 1 (ace) to 13 (king).
  int get rank => id % 13 + 1;

  bool get isRed => suit.isRed;

  String get rankLabel => switch (rank) {
    1 => 'A',
    11 => 'J',
    12 => 'Q',
    13 => 'K',
    _ => '$rank',
  };

  /// Spoken name, used by screen readers.
  String get name {
    final rankName = switch (rank) {
      1 => 'Ace',
      11 => 'Jack',
      12 => 'Queen',
      13 => 'King',
      _ => '$rank',
    };
    return '$rankName of ${suit.name}';
  }
}

List<PlayingCard> fullDeck() => [for (var i = 0; i < 52; i++) PlayingCard(i)];
