import 'dart:math';

/// Results for one game. Levels are whatever that game calls its difficulties.
class GameStats {
  GameStats();

  int streak = 0;
  int bestStreak = 0;
  int? fastestSeconds;
  int? fewestMoves;
  final Map<String, int> _played = {};
  final Map<String, int> _won = {};

  int get played => _played.values.fold(0, (a, b) => a + b);
  int get won => _won.values.fold(0, (a, b) => a + b);
  int playedAt(String level) => _played[level] ?? 0;
  int wonAt(String level) => _won[level] ?? 0;

  void addLoss(String level) {
    _played[level] = playedAt(level) + 1;
    streak = 0;
  }

  void addWin(String level, {required int seconds, required int moves}) {
    _played[level] = playedAt(level) + 1;
    _won[level] = wonAt(level) + 1;
    streak++;
    bestStreak = max(bestStreak, streak);
    fastestSeconds = min(fastestSeconds ?? seconds, seconds);
    fewestMoves = min(fewestMoves ?? moves, moves);
  }

  Map<String, Object> toJson() => {
    'played': _played,
    'won': _won,
    'streak': streak,
    'bestStreak': bestStreak,
    'fastestSeconds': ?fastestSeconds,
    'fewestMoves': ?fewestMoves,
  };

  factory GameStats.fromJson(Map<String, dynamic> json) => GameStats()
    .._played.addAll((json['played'] as Map).cast())
    .._won.addAll((json['won'] as Map).cast())
    ..streak = json['streak'] as int
    ..bestStreak = json['bestStreak'] as int
    ..fastestSeconds = json['fastestSeconds'] as int?
    ..fewestMoves = json['fewestMoves'] as int?;
}
