import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../cards/appearance.dart';
import '../preferences.dart';
import 'board.dart';
import 'game_info.dart';
import 'move.dart';

/// A guided game. It isn't saved and doesn't count in the stats.
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key, required this.info});

  final GameInfo info;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  late final _game = widget.info.tutorialGame();
  late final _steps = widget.info.tutorialSteps;
  int _index = 0;
  int _revision = 0;
  bool _wrongMove = false;

  /// Runs while "Show me" points out a move before making it.
  Timer? _showing;

  TutorialStep get _step => _steps[_index];

  @override
  void dispose() {
    _showing?.cancel();
    super.dispose();
  }

  bool _play(Move move) {
    if (_showing != null) return false;
    if (move != _step.move) {
      setState(() => _wrongMove = true);
      return false;
    }
    _advance();
    return true;
  }

  void _advance() => setState(() {
    final move = _step.move;
    if (move != null) _game.play(move);
    _index++;
    _revision++;
    _wrongMove = false;
  });

  void _showMe() => setState(() {
    _wrongMove = false;
    _showing = Timer(const Duration(milliseconds: 1200), () {
      _showing = null;
      _advance();
    });
  });

  void _back() => setState(() {
    _index--;
    if (_step.move != null) _game.undo();
    _revision++;
    _wrongMove = false;
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppearanceScope.of(context).table.color,
    appBar: AppBar(title: const Text('Guided game')),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth > constraints.maxHeight;
          final board = Expanded(
            child: Board(
              game: _game,
              revision: _revision,
              onMove: _play,
              leftHanded: PreferencesScope.of(context).leftHanded,
              hint: _showing == null ? null : _step.move,
            ),
          );
          final panel = ConstrainedBox(
            constraints: wide
                ? BoxConstraints(maxWidth: constraints.maxWidth * 0.4)
                : BoxConstraints(maxHeight: constraints.maxHeight * 0.5),
            child: _panel(context),
          );
          return wide
              ? Row(children: [board, panel])
              : Column(children: [board, panel]);
        },
      ),
    ),
  );

  Widget _panel(BuildContext context) {
    final theme = Theme.of(context);
    final busy = _showing != null;
    final isLast = _index == _steps.length - 1;
    return Card(
      margin: const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            // Long text scrolls, and the buttons always stay in reach.
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Text(
                      'Step ${_index + 1} of ${_steps.length}',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(_step.text, style: theme.textTheme.bodyLarge),
                    ),
                    if (_wrongMove)
                      Text(
                        "You could do that in a real game, but it isn't this step. "
                        'Try again, or tap Show me.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                if (_index > 0)
                  TextButton(
                    onPressed: busy ? null : _back,
                    child: const Text('Back'),
                  ),
                if (_step.move != null)
                  FilledButton.tonal(
                    onPressed: busy ? null : _showMe,
                    child: const Text('Show me'),
                  )
                else
                  FilledButton(
                    onPressed: isLast
                        ? () => Navigator.of(context).pop()
                        : _advance,
                    child: Text(isLast ? 'Done' : 'Next'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
