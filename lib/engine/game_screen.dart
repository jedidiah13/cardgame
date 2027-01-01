import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../background.dart';
import '../cards/appearance.dart';
import '../cards/appearance_screen.dart';
import '../preferences.dart';
import '../rules_screen.dart';
import '../sounds.dart';
import '../stats.dart';
import '../stats_screen.dart';
import '../store.dart';
import '../widgets.dart';
import 'board.dart';
import 'celebration.dart';
import 'game_info.dart';
import 'move.dart';
import 'options.dart';
import 'settings_screen.dart';
import 'solitaire.dart';
import 'table_shape.dart';
import 'tutorial_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.info,
    required this.store,
    this.sounds = const SoundPlayer(),
  });

  final GameInfo info;
  final Store store;
  final SoundPlayer sounds;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  GameInfo get _info => widget.info;
  late OptionValues _settings = _info.optionsFrom();

  /// The settings this game was dealt with. Rules and help stay fixed for the
  /// whole game, so stats for each difficulty mean the same thing.
  late OptionValues _dealt = _settings;
  GameStats _stats = GameStats();
  Solitaire? _game;
  int _undosUsed = 0;
  int _revision = 0;
  final _seconds = ValueNotifier(0);

  Move? _hint;

  /// Moves that follow the last hint, so that asking again is instant.
  List<Move> _plan = const [];

  /// Set while the app looks for a deal or a hint.
  String? _busy;
  bool _celebrating = false;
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
    Solitaire? game;
    try {
      final settings = await widget.store.read('${_info.id}.settings');
      if (settings != null) _settings = _info.optionsFrom(settings);
    } catch (error) {
      debugPrint('Ignoring unreadable settings: $error');
    }
    try {
      final stats = await widget.store.read('${_info.id}.stats');
      if (stats != null) _stats = GameStats.fromJson(stats);
    } catch (error) {
      debugPrint('Ignoring unreadable stats: $error');
    }
    try {
      final saved = await widget.store.read('${_info.id}.game');
      if (saved != null) {
        game = _info.fromJson(saved['game'] as Map<String, dynamic>);
        final dealt = saved['dealt'] as Map<String, dynamic>?;
        // Version 1.0.0 didn't save these with the game.
        _dealt = dealt == null ? _settings : _info.optionsFrom(dealt);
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
    await widget.store.write('${_info.id}.game', {
      'game': game.toJson(),
      'dealt': _dealt.toJson(),
      'undosUsed': _undosUsed,
      'seconds': _seconds.value,
    });
  }

  void _show(Solitaire game) => setState(() {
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
    _stats.addLoss(_info.difficultyOf(_dealt).name);
    _saveStats();
  }

  void _saveStats() => widget.store.write('${_info.id}.stats', _stats.toJson());

  Future<void> _deal() async {
    if (_busy != null) return;
    _giveUp();
    final wanted = _settings;
    Solitaire? solved;
    if (wanted.winnable) {
      setState(() => _busy = 'Finding a deal you can win');
      solved = await findWinnable(_info, wanted);
      if (!mounted) return;
    }
    _busy = null;
    _dealt = wanted;
    _undosUsed = 0;
    _seconds.value = 0;
    _plan = const [];
    _show(solved ?? _info.shuffled(wanted));
    _sound(Sound.deal);
    _save();
    if (wanted.winnable && solved == null) {
      _say(
        "Couldn't find a solved deal with these rules, so this one may not be "
        'winnable.',
      );
    }
  }

  void _restart() {
    _giveUp();
    _plan = const [];
    setState(() {
      _game!.restart();
      _undosUsed = 0;
      _seconds.value = 0;
      _changed();
    });
    _save();
  }

  bool _play(Move move) {
    final game = _game!;
    if (_busy != null || game.isWon) return false;
    _autoTimer?.cancel();
    if (!game.play(move)) return false;
    _plan = _plan.isNotEmpty && _plan.first == move
        ? _plan.sublist(1)
        : const [];
    setState(_changed);
    _save();
    if (game.isWon) {
      _celebrate();
      return true;
    }
    _sound(_soundOf(move));
    if (game.isStuck) {
      _say(
        _undosLeft == 0
            ? 'There are no moves left.'
            : 'There are no moves left. Undo, or start a new game.',
      );
    } else if (_prefs.autoFoundation && !_isHome(move.from)) {
      _tidyUp();
    }
    return true;
  }

  Preferences get _prefs => PreferencesScope.controllerOf(context).value;

  void _sound(Sound sound) {
    if (_prefs.sounds) widget.sounds.play(sound);
  }

  bool _isHome(int pile) => _game!.shape.spots[pile].slot == Slot.ace;

  Sound _soundOf(Move move) => _isHome(move.to)
      ? Sound.home
      : _game!.shape.spots[move.from].slot == Slot.stock
      ? Sound.draw
      : Sound.place;

  /// Sends cards that are no longer needed to the foundations, one at a time.
  void _tidyUp() {
    final move = _game!.safeMove();
    if (move == null) return;
    _autoTimer = Timer(const Duration(milliseconds: 220), () {
      _play(move.asAuto);
    });
  }

  void _finishGame() {
    final moves = [...?_finish];
    _autoTimer?.cancel();
    void step() {
      final move = moves.removeAt(0);
      _game!.play(move);
      setState(_changed);
      _sound(_soundOf(move));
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
    _plan = const [];
    _sound(Sound.place);
    setState(() {
      _game!.undo();
      _undosUsed++;
      _changed();
    });
    _save();
  }

  Future<void> _showHint() async {
    _hintTimer?.cancel();
    _autoTimer?.cancel();
    if (_plan.isEmpty) {
      setState(() => _busy = 'Looking for a move');
      final solution = await findHint(_game!);
      if (!mounted) return;
      setState(() => _busy = null);
      _plan = solution.moves ?? const [];
      if (_plan.isEmpty) {
        _say(
          solution.isHopeless
              ? "This game can't be won from here. Try undoing, or start a new "
                    'game.'
              : 'No helpful move found. Try undoing, or start a new game.',
        );
        return;
      }
    }
    setState(() => _hint = _plan.first);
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

  void _setSettings(OptionValues settings) {
    setState(() => _settings = settings);
    widget.store.write('${_info.id}.settings', settings.toJson());
  }

  Future<void> _openSettings() async {
    final before = _settings;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameSettingsScreen(
          info: _info,
          initial: _settings,
          onChanged: _setSettings,
        ),
      ),
    );
    if (!mounted || _settings == before) return;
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
                (Icons.apps, 'All games', _leave),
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

  void _leave() => Navigator.of(context).pop();

  void _push(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  void _openRules() => _push(
    RulesScreen(
      gameName: _info.name,
      sections: _info.howToPlay(_dealt),
      onGuidedGame: () => _push(TutorialScreen(info: _info)),
    ),
  );

  void _openColors() => _push(const AppearanceScreen());

  void _openStats() => _push(
    StatsScreen(
      gameName: _info.name,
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
                  value: _info.difficultyOf(_settings),
                  onChanged: (d) {
                    _setSettings(_info.withDifficulty(_settings, d));
                    update(() {});
                  },
                ),
                Text(
                  _info.describe(_settings),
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

  Future<void> _celebrate() async {
    _stats.addWin(
      _info.difficultyOf(_dealt).name,
      seconds: _seconds.value,
      moves: _game!.moveCount,
    );
    _saveStats();
    _sound(Sound.win);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    if (_prefs.winAnimation && !MediaQuery.disableAnimationsOf(context)) {
      setState(() => _celebrating = true);
    } else {
      _announceWin();
    }
  }

  Future<void> _announceWin() async {
    setState(() => _celebrating = false);
    final next = await showDialog<VoidCallback>(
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
            onPressed: () => Navigator.pop<VoidCallback>(context, _leave),
            child: const Text('All games'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop<VoidCallback>(context, _deal),
            child: const Text('Deal again'),
          ),
        ],
      ),
    );
    if (mounted) next?.call();
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final prefs = PreferencesScope.of(context);
    return PopScope(
      onPopInvokedWithResult: (_, _) => _save(),
      child: Scaffold(
        backgroundColor: AppearanceScope.of(context).table.color,
        body: SafeArea(
          child: game == null
              ? Center(child: _BusyNote(_busy ?? 'Loading'))
              : OrientationBuilder(
                  builder: (context, orientation) {
                    final portrait = orientation == Orientation.portrait;
                    final board = Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Board(
                            game: game,
                            revision: _revision,
                            onMove: _play,
                            leftHanded: prefs.leftHanded,
                            hint: _hint,
                          ),
                          if (_busy != null)
                            Center(child: _BusyNote(_busy!))
                          else if (_celebrating)
                            Celebration(onDone: _announceWin)
                          else if (_finish != null)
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
      ),
    );
  }

  Widget _status(Solitaire game, {bool stacked = false}) {
    final prefs = PreferencesScope.of(context);
    final passes = game.passesLeft;
    final stock = game.shape.spots.indexWhere((s) => s.slot == Slot.stock);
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
              if (prefs.showTime)
                ValueListenableBuilder(
                  valueListenable: _seconds,
                  builder: (_, seconds, _) => Text(formatTime(seconds)),
                ),
              if (prefs.showMoves) Text('Moves ${game.moveCount}'),
              if (stock >= 0) Text('Stock ${game.piles[stock].length}'),
              if (passes != null) Text('Passes left $passes'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(Solitaire game, bool portrait) {
    final left = _undosLeft;
    final ready = _busy == null && !game.isWon;
    return Flex(
      direction: portrait ? Axis.horizontal : Axis.vertical,
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _Control(
          Icons.add_box_outlined,
          'New',
          _busy == null && !_celebrating ? _newGame : null,
        ),
        if (left != 0 || _dealt.undoLimit != 0)
          _Control(
            Icons.undo,
            left == null ? 'Undo' : 'Undo ($left)',
            ready && game.canUndo && left != 0 ? _undo : null,
          ),
        if (_dealt.hints)
          _Control(Icons.lightbulb_outline, 'Hint', ready ? _showHint : null),
        _Control(Icons.menu, 'Menu', _celebrating ? null : _openMenu),
      ],
    );
  }
}

class _BusyNote extends StatelessWidget {
  const _BusyNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          Flexible(child: Text(text)),
        ],
      ),
    ),
  );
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
