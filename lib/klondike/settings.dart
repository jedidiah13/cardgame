import 'game.dart';

enum Difficulty {
  easy('Easy'),
  normal('Normal'),
  hard('Hard'),
  custom('Custom');

  const Difficulty(this.label);
  final String label;
}

class KlondikeSettings {
  const KlondikeSettings({
    this.drawCount = 1,
    this.maxPasses = 0,
    this.anyCardOnEmpty = false,
    this.winnableDeals = false,
    this.undoLimit,
    this.hints = true,
    this.autoFoundation = false,
    this.showTime = true,
    this.showMoves = true,
    this.leftHanded = false,
  });

  // How hard the game is.
  final int drawCount;
  final int maxPasses;
  final bool anyCardOnEmpty;
  final bool winnableDeals;

  /// Undos allowed per game, or null for no limit.
  final int? undoLimit;
  final bool hints;

  // Comfort. These don't affect the difficulty.
  final bool autoFoundation;
  final bool showTime;
  final bool showMoves;
  final bool leftHanded;

  KlondikeRules get rules => KlondikeRules(
    drawCount: drawCount,
    maxPasses: maxPasses,
    anyCardOnEmpty: anyCardOnEmpty,
  );

  List<Object?> get _challenge => [
    drawCount,
    maxPasses,
    anyCardOnEmpty,
    winnableDeals,
    undoLimit,
    hints,
  ];

  /// Whether [other] is the same apart from comfort settings. If not, a new deal
  /// is needed for the change to take effect.
  bool playsLike(KlondikeSettings other) =>
      '$_challenge' == '${other._challenge}';

  Difficulty get difficulty => Difficulty.values.firstWhere(
    (d) =>
        d == Difficulty.custom ||
        '${withDifficulty(d)._challenge}' == '$_challenge',
  );

  KlondikeSettings withDifficulty(Difficulty difficulty) =>
      switch (difficulty) {
        Difficulty.easy => copyWith(
          drawCount: 1,
          maxPasses: 0,
          anyCardOnEmpty: false,
          winnableDeals: true,
          undoLimit: () => null,
          hints: true,
        ),
        Difficulty.normal => copyWith(
          drawCount: 1,
          maxPasses: 0,
          anyCardOnEmpty: false,
          winnableDeals: false,
          undoLimit: () => null,
          hints: true,
        ),
        Difficulty.hard => copyWith(
          drawCount: 3,
          maxPasses: 3,
          anyCardOnEmpty: false,
          winnableDeals: false,
          undoLimit: () => 0,
          hints: false,
        ),
        Difficulty.custom => this,
      };

  KlondikeSettings copyWith({
    int? drawCount,
    int? maxPasses,
    bool? anyCardOnEmpty,
    bool? winnableDeals,
    int? Function()? undoLimit,
    bool? hints,
    bool? autoFoundation,
    bool? showTime,
    bool? showMoves,
    bool? leftHanded,
  }) => KlondikeSettings(
    drawCount: drawCount ?? this.drawCount,
    maxPasses: maxPasses ?? this.maxPasses,
    anyCardOnEmpty: anyCardOnEmpty ?? this.anyCardOnEmpty,
    winnableDeals: winnableDeals ?? this.winnableDeals,
    undoLimit: undoLimit == null ? this.undoLimit : undoLimit(),
    hints: hints ?? this.hints,
    autoFoundation: autoFoundation ?? this.autoFoundation,
    showTime: showTime ?? this.showTime,
    showMoves: showMoves ?? this.showMoves,
    leftHanded: leftHanded ?? this.leftHanded,
  );

  Map<String, Object> toJson() => {
    'draw': drawCount,
    'passes': maxPasses,
    'anyEmpty': anyCardOnEmpty,
    'winnable': winnableDeals,
    'undoLimit': undoLimit ?? -1,
    'hints': hints,
    'autoFoundation': autoFoundation,
    'showTime': showTime,
    'showMoves': showMoves,
    'leftHanded': leftHanded,
  };

  /// Anything missing falls back to its default, so older saves keep working.
  factory KlondikeSettings.fromJson(Map<String, dynamic> json) {
    const base = KlondikeSettings();
    final undoLimit = json['undoLimit'] as int? ?? -1;
    return KlondikeSettings(
      drawCount: json['draw'] as int? ?? base.drawCount,
      maxPasses: json['passes'] as int? ?? base.maxPasses,
      anyCardOnEmpty: json['anyEmpty'] as bool? ?? base.anyCardOnEmpty,
      winnableDeals: json['winnable'] as bool? ?? base.winnableDeals,
      undoLimit: undoLimit < 0 ? null : undoLimit,
      hints: json['hints'] as bool? ?? base.hints,
      autoFoundation: json['autoFoundation'] as bool? ?? base.autoFoundation,
      showTime: json['showTime'] as bool? ?? base.showTime,
      showMoves: json['showMoves'] as bool? ?? base.showMoves,
      leftHanded: json['leftHanded'] as bool? ?? base.leftHanded,
    );
  }
}
