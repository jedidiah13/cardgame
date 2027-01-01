import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cards/appearance.dart';
import '../cards/appearance_screen.dart';
import '../rules_screen.dart';
import '../stats.dart';
import '../stats_screen.dart';
import '../store.dart';
import '../widgets.dart';
import 'board.dart';
import 'game.dart';
import 'how_to_play.dart';
import 'settings.dart';
import 'settings_screen.dart';
import 'tutorial_screen.dart';

const _settingsKey = 'klondike.settings';
const _gameKey = 'klondike.game';
const _statsKey = 'klondike.stats';

class KlondikeScreen extends StatefulWidget {
  const KlondikeScreen({super.key, required this.store});

  final Store store;

  @override
  State<KlondikeScreen> createState() => _KlondikeScreenState();
}

class _KlondikeScreenState extends State<KlondikeScreen>
    with WidgetsBindingObserver {
  KlondikeSettings _settings = const KlondikeSettings();

  /// The settings this game was dealt with. Rules and help stay fixed for the
  /// whole game, so stats for each difficulty mean the same thing.
  KlondikeSettings _dealt = const KlondikeSettings();
  GameStats _stats = GameStats();
  KlondikeGame? _game;
  int _undosUsed = 0;
  int _revision = 0;
  final _seconds = ValueNotifier(0);

  Move? _hint;
  Timer? _hintTimer;
  Timer? _autoTimer;
  Timer? _clock;
  List<Move>? _finish;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startClock();
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hintTimer?.cancel();
    _autoTimer?.cancel();
    _clock?.cancel();
    _seconds.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startClock();
    } else {
      _clock?.cancel();
      _save();
    }
  }

  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final game = _game;
      // Opening settings or a dialog pauses the clock.
      final inFront = ModalRoute.of(context)?.isCurrent ?? true;
      if (game != null && game.canUndo && !game.isWon && inFront) {
        _seconds.value++;
      }
    });
  }

  Future<void> _load() async {
    KlondikeGame? game;
    try {
      final settings = await widget.store.read(_settingsKey);
      if (settings != null) _settings = KlondikeSettings.fromJson(settings);
    } catch (error) {
      debugPrint('Ignoring unreadable settings: $error');
    }
    try {
      final stats = await widget.store.read(_statsKey);
      if (stats != null) _stats = GameStats.fromJson(stats);
    } catch (error) {
      debugPrint('Ignoring unreadable stats: $error');
    }
    try {
      final saved = await widget.store.read(_gameKey);
      if (saved != null) {
        game = KlondikeGame.fromJson(saved['game'] as Map<String, dynamic>);
        final dealt = saved['dealt'] as Map<String, dynamic>?;
        // Version 1.0.0 didn't save these with the game.
        _dealt = dealt == null ? _settings : KlondikeSettings.fromJson(dealt);
        _undosUsed = saved['undosUsed'] as int;
        _seconds.value = saved['seconds'] as int;
      }
    } catch (error) {
      debugPrint('Ignoring unreadable saved game: $error');
      game = null;
    }
    if (!mounted) return;
    if (game == null || game.isWon) {
      _deal();
    } else {
      _show(game);
    }
  }

  Future<void> _save() async {
    final game = _game;
    if (game == null) return;
    await widget.store.write(_gameKey, {
      'game': game.toJson(),
      'dealt': _dealt.toJson(),
      'undosUsed': _undosUsed,
      'seconds': _seconds.value,
    });
  }

  void _show(KlondikeGame game) => setState(() {
    _game = game;
    _changed();
  });

  /// Call inside setState after the cards change.
  void _changed() {
    _revision++;
    _hint = null;
    _finish = _game!.finishingMoves();
  }

  /// Counts the game being left as a loss if it was started and not won.
  void _giveUp() {
    _autoTimer?.cancel();
    final game = _game;
    if (game == null || game.isWon) return;
    if (!game.canUndo && _undosUsed == 0) return;
    _stats.addLoss(_dealt.difficulty.name);
    _saveStats();
  }

  void _saveStats() => widget.store.write(_statsKey, _stats.toJson());

  void _deal() {
    _giveUp();
    _dealt = _settings;
    final rules = _settings.rules;
    final solved = _settings.winnableDeals
        ? KlondikeGame.winnable(rules)
        : null;
    _undosUsed = 0;
    _seconds.value = 0;
    _show(solved ?? KlondikeGame.shuffled(rules));
    _save();
    if (_settings.winnableDeals && solved == null) {
      _say(
        "Couldn't find a solved deal with rules this strict, "
        'so this one may not be winnable.',
      );
    }
  }

  void _restart() {
    _giveUp();
    setState(() {
      _game!.restart();
      _undosUsed = 0;
      _seconds.value = 0;
      _changed();
    });
    _save();
  }

  bool _play(Move move) {
    _autoTimer?.cancel();
    if (!_game!.play(move)) return false;
    setState(_changed);
    _save();
    if (_game!.isWon) {
      _celebrate();
    } else if (_settings.autoFoundation && !isFoundation(move.from)) {
      _tidyUp();
    }
    return true;
  }

  /// Sends cards that are no longer needed to the foundations, one at a time.
  void _tidyUp() {
    final move = _game!.foundationMove(safeOnly: true);
    if (move == null) return;
    _autoTimer = Timer(const Duration(milliseconds: 220), () {
      _play(move.asAuto);
    });
  }

  void _finishGame() {
    final moves = [...?_finish];
    _autoTimer?.cancel();
    void step() {
      _game!.play(moves.removeAt(0));
      setState(_changed);
      if (moves.isNotEmpty) {
        _autoTimer = Timer(const Duration(milliseconds: 90), step);
      } else {
        _save();
        _celebrate();
      }
    }

    if (moves.isNotEmpty) step();
  }

  int? get _undosLeft {
    final limit = _dealt.undoLimit;
    return limit == null ? null : (limit - _undosUsed).clamp(0, limit);
  }

  void _undo() {
    _autoTimer?.cancel();
    setState(() {
      _game!.undo();
      _undosUsed++;
      _changed();
    });
    _save();
  }

  void _showHint() {
    _hintTimer?.cancel();
    final hint = _game!.hint();
    setState(() => _hint = hint);
    if (hint == null) {
      _say('No helpful move found. Try undoing, or start a new game.');
      return;
    }
    _hintTimer = Timer(const Duration(seconds: 2), () {
      setState(() => _hint = null);
    });
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          // Keep clear of the buttons along the bottom.
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 76),
        ),
      );
  }

  void _setSettings(KlondikeSettings settings) {
    setState(() => _settings = settings);
    widget.store.write(_settingsKey, settings.toJson());
  }

  Future<void> _openSettings() async {
    final before = _settings;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            KlondikeSettingsScreen(initial: _settings, onChanged: _setSettings),
      ),
    );
    if (!mounted || _settings.playsLike(before)) return;
    if (!_game!.canUndo && _undosUsed == 0) {
      _deal();
    } else {
      _say('Your changes start with the next deal.');
    }
  }

  Future<void> _openMenu() async {
    final choice = await showModalBottomSheet<VoidCallback>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (icon, label, open) in [
                (Icons.help_outline, 'How to play', _openRules),
                (Icons.bar_chart, 'Stats', _openStats),
                (Icons.palette_outlined, 'Colors', _openColors),
                (Icons.settings_outlined, 'Settings', _openSettings),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  onTap: () => Navigator.pop<VoidCallback>(context, open),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted) choice?.call();
  }

  void _push(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  void _openRules() => _push(
    RulesScreen(
      gameName: 'Klondike',
      sections: klondikeRules(_dealt),
      onGuidedGame: () =>
          _push(KlondikeTutorialScreen(leftHanded: _settings.leftHanded)),
    ),
  );

  void _openColors() => _push(const AppearanceScreen());

  void _openStats() => _push(
    StatsScreen(
      gameName: 'Klondike',
      stats: _stats,
      levels: {
        for (final d in Difficulty.values)
          if (d != Difficulty.custom || _stats.playedAt(d.name) > 0)
            d.name: d.label,
      },
      onReset: () {
        _stats = GameStats();
        _saveStats();
      },
    ),
  );

  Future<void> _newGame() async {
    final choice = await showModalBottomSheet<VoidCallback>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text('New game', style: Theme.of(context).textTheme.titleLarge),
                DifficultyPicker(
                  value: _settings.difficulty,
                  onChanged: (d) {
                    _setSettings(_settings.withDifficulty(d));
                    update(() {});
                  },
                ),
                Text(
                  _describe(_settings),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _deal),
                  child: const Text('Deal new cards'),
                ),
                if (_game!.canUndo)
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, _restart),
                    child: const Text('Restart this deal'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) choice?.call();
  }

  String _describe(KlondikeSettings s) {
    final parts = [
      'Draw ${s.drawCount}',
      switch (s.maxPasses) {
        0 => 'no limit on the stock',
        1 => 'once through the stock',
        final n => '$n times through the stock',
      },
      if (s.winnableDeals) 'winnable deals',
      if (s.anyCardOnEmpty) 'any card in an empty column',
      switch (s.undoLimit) {
        null => 'unlimited undo',
        0 => 'no undo',
        final n => '$n undos',
      },
      s.hints ? 'hints' : 'no hints',
    ];
    return '${parts.join(', ')}.';
  }

  Future<void> _celebrate() async {
    _stats.addWin(
      _dealt.difficulty.name,
      seconds: _seconds.value,
      moves: _game!.moveCount,
    );
    _saveStats();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    final again = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.emoji_events, size: 48),
        title: const Text('You won!'),
        content: Text(
          '${_game!.moveCount} moves in ${formatTime(_seconds.value)}',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Deal again'),
          ),
        ],
      ),
    );
    if (mounted && again == true) _deal();
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    return Scaffold(
      backgroundColor: AppearanceScope.of(context).table.color,
      body: SafeArea(
        child: game == null
            ? const Center(child: CircularProgressIndicator())
            : OrientationBuilder(
                builder: (context, orientation) {
                  final portrait = orientation == Orientation.portrait;
                  final board = Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        KlondikeBoard(
                          game: game,
                          revision: _revision,
                          onMove: _play,
                          leftHanded: _settings.leftHanded,
                          hint: _hint,
                        ),
                        if (_finish != null)
                          Align(
                            alignment: const Alignment(0, 0.92),
                            child: FilledButton.icon(
                              onPressed: _finishGame,
                              icon: const Icon(Icons.done_all),
                              label: const Text('Finish'),
                            ),
                          ),
                      ],
                    ),
                  );
                  final controls = _controls(game, portrait);
                  return portrait
                      ? Column(children: [_status(game), board, controls])
                      : Row(
                          children: [
                            board,
                            Column(
                              children: [
                                _status(game, stacked: true),
                                Expanded(child: controls),
                              ],
                            ),
                          ],
                        );
                },
              ),
      ),
    );
  }

  Widget _status(KlondikeGame game, {bool stacked = false}) {
    final passes = game.passesLeft;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white, fontSize: 15),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Flex(
            direction: stacked ? Axis.vertical : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            spacing: stacked ? 2 : 24,
            children: [
              if (_settings.showTime)
                ValueListenableBuilder(
                  valueListenable: _seconds,
                  builder: (_, seconds, _) => Text(formatTime(seconds)),
                ),
              if (_settings.showMoves) Text('Moves ${game.moveCount}'),
              if (passes != null) Text('Passes left $passes'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(KlondikeGame game, bool portrait) {
    final left = _undosLeft;
    return Flex(
      direction: portrait ? Axis.horizontal : Axis.vertical,
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _Control(Icons.add_box_outlined, 'New', _newGame),
        if (left != 0 || _dealt.undoLimit != 0)
          _Control(
            Icons.undo,
            left == null ? 'Undo' : 'Undo ($left)',
            game.canUndo && !game.isWon && left != 0 ? _undo : null,
          ),
        if (_dealt.hints)
          _Control(
            Icons.lightbulb_outline,
            'Hint',
            game.isWon ? null : _showHint,
          ),
        _Control(Icons.menu, 'Menu', _openMenu),
      ],
    );
  }
}

class _Control extends StatelessWidget {
  const _Control(this.icon, this.label, this.onPressed);

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Expanded(
    child: FittedBox(fit: BoxFit.scaleDown, child: _button()),
  );

  Widget _button() => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: Colors.white,
      disabledForegroundColor: Colors.white38,
      minimumSize: const Size(72, 56),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [Icon(icon), Text(label)],
    ),
  );
}
