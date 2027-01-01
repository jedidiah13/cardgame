import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../cards/card_view.dart';
import '../cards/playing_card.dart';
import 'move.dart';
import 'solitaire.dart';
import 'table_shape.dart';

const _marker = Color(0xFFFFB300);

class _Drag {
  _Drag(this.pile, this.count);
  final int pile;
  final int count;
  Offset offset = Offset.zero;
}

/// The table: shows the cards and turns taps and drags into moves.
class Board extends StatefulWidget {
  const Board({
    super.key,
    required this.game,
    required this.revision,
    required this.onMove,
    required this.leftHanded,
    this.hint,
  });

  final Solitaire game;

  /// Changes whenever the cards do, so that moved cards can be drawn on top.
  final int revision;
  final bool Function(Move move) onMove;
  final bool leftHanded;
  final Move? hint;

  @override
  State<Board> createState() => _BoardState();
}

class _BoardState extends State<Board> {
  _Drag? _drag;

  /// A tapped card waiting for the player to pick which match to use.
  int? _selected;

  Map<PlayingCard, int> _pileOf = {};

  /// Cards on their way somewhere, which go over all the others.
  Set<PlayingCard> _moving = {};
  Timer? _landing;

  Solitaire get _game => widget.game;

  @override
  void initState() {
    super.initState();
    _pileOf = _findPiles();
  }

  @override
  void dispose() {
    _landing?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(Board old) {
    super.didUpdateWidget(old);
    if (old.revision == widget.revision && old.game == _game) return;
    final now = _findPiles();
    _raise({
      for (final card in now.keys)
        if (now[card] != _pileOf[card]) card,
    });
    _pileOf = now;
    _drag = null;
    _selected = null;
  }

  Map<PlayingCard, int> _findPiles() => {
    for (var p = 0; p < _game.pileCount; p++)
      for (final card in _game.piles[p]) card: p,
  };

  void _raise(Set<PlayingCard> cards) {
    _moving = cards;
    _landing?.cancel();
    _landing = Timer(const Duration(milliseconds: 250), () {
      setState(() => _moving = {});
    });
  }

  void _tap(int pile, int count) {
    final selected = _selected;
    if (selected != null) {
      final pair = _game.canonical(Move(selected, pile));
      if (selected != pile && _game.isLegal(pair)) {
        widget.onMove(pair);
        return;
      }
    }
    final moves = _game.tapMoves(pile, count);
    setState(() {
      _selected = moves.length > 1 && selected != pile ? pile : null;
    });
    if (moves.length == 1) widget.onMove(_game.canonical(moves.single));
  }

  Offset _cardAt(BoardLayout layout, int pile, int index) => layout.cardAt(
    pile,
    index,
    length: _game.piles[pile].length,
    faceDown: _game.faceDown(pile),
  );

  void _drop(BoardLayout layout) {
    final drag = _drag;
    if (drag == null) return;
    final cards = _game.piles[drag.pile];
    final index = cards.length - drag.count;
    final held =
        _cardAt(layout, drag.pile, index) + drag.offset & layout.cardSize;
    Move? best;
    var bestArea = 0.0;
    for (var to = 0; to < _game.pileCount; to++) {
      if (to == drag.pile) continue;
      final move = _game.canonical(Move(drag.pile, to, drag.count));
      if (!_game.isLegal(move)) continue;
      final top = _cardAt(layout, to, max(0, _game.piles[to].length - 1));
      final overlap = held.intersect(
        (layout.base(to) & layout.cardSize).expandToInclude(
          top & layout.cardSize,
        ),
      );
      if (overlap.width <= 0 || overlap.height <= 0) continue;
      final area = overlap.width * overlap.height;
      if (area > bestArea) {
        best = move;
        bestArea = area;
      }
    }
    setState(() {
      // Keep the cards on top while they slide back.
      _raise(cards.skip(index).toSet());
      _drag = null;
    });
    if (best != null) widget.onMove(best);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = BoardLayout(
        _game.shape,
        constraints.biggest,
        leftHanded: widget.leftHanded,
      );
      final resting = <Widget>[];
      final moving = <Widget>[];
      final dragged = <Widget>[];
      for (var pile = 0; pile < _game.pileCount; pile++) {
        final cards = _game.piles[pile];
        for (var i = 0; i < cards.length; i++) {
          final held = _drag?.pile == pile && i >= cards.length - _drag!.count;
          final list = held
              ? dragged
              : _moving.contains(cards[i])
              ? moving
              : resting;
          list.add(_card(layout, pile, i, held));
        }
      }
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (var pile = 0; pile < _game.pileCount; pile++)
            if (layout.shape.spots[pile].slot != Slot.hidden)
              _slot(layout, pile),
          ...resting,
          ...moving,
          ...dragged,
        ],
      );
    },
  );

  Widget _slot(BoardLayout layout, int pile) {
    final at = layout.base(pile);
    final slot = layout.shape.spots[pile].slot;
    final canRefill =
        slot == Slot.stock &&
        _game.piles[pile].isEmpty &&
        _game.tapMoves(pile, 0).isNotEmpty;
    final hinted = widget.hint?.to == pile && _game.piles[pile].isEmpty;
    final size = layout.cardWidth * 0.5;
    return Positioned(
      key: ValueKey('slot$pile'),
      left: at.dx,
      top: at.dy,
      width: layout.cardWidth,
      height: layout.cardHeight,
      child: GestureDetector(
        onTap: slot == Slot.stock ? () => _tap(pile, 0) : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(layout.cardWidth * 0.09),
            border: Border.all(
              color: hinted ? _marker : Colors.white24,
              width: hinted ? 3 : 1,
            ),
          ),
          child: switch (slot) {
            Slot.stock => Icon(
              canRefill ? Icons.refresh : Icons.block,
              semanticLabel: canRefill
                  ? 'Turn the waste over'
                  : 'Stock is empty',
              color: canRefill ? Colors.white70 : Colors.white24,
              size: size,
            ),
            Slot.ace => Center(
              child: Text(
                'A',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: Colors.white30,
                  fontSize: size,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _ => null,
          },
        ),
      ),
    );
  }

  Widget _card(BoardLayout layout, int pile, int index, bool held) {
    final cards = _game.piles[pile];
    final card = cards[index];
    final count = cards.length - index;
    final isTop = count == 1;
    final spot = layout.shape.spots[pile];
    final isStock = spot.slot == Slot.stock;
    final faceUp = !isStock && index >= _game.faceDown(pile);
    final canPick = faceUp && _game.canPick(pile, count);
    final canTap = canPick || isStock;
    final at =
        _cardAt(layout, pile, index) + (held ? _drag!.offset : Offset.zero);

    final hint = widget.hint;
    final hinted =
        hint != null &&
        (hint.from == pile && (isStock || count <= hint.count) ||
            hint.to == pile &&
                isTop &&
                layout.shape.spots[hint.from].slot != Slot.stock);

    return AnimatedPositioned(
      key: ValueKey(card),
      duration: held ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      left: at.dx,
      top: at.dy,
      width: layout.cardWidth,
      height: layout.cardHeight,
      child: Semantics(
        label: isStock
            ? 'Stock, ${cards.length} cards'
            : faceUp
            ? card.name
            : 'Face-down card',
        button: canTap,
        selected: _selected == pile,
        excludeSemantics: !canTap || isStock && !isTop,
        child: GestureDetector(
          onTap: canTap ? () => _tap(pile, count) : null,
          onPanStart: canPick
              ? (_) {
                  if (_drag == null) {
                    setState(() => _drag = _Drag(pile, count));
                  }
                }
              : null,
          onPanUpdate: canPick
              ? (details) {
                  if (_drag?.pile == pile && _drag?.count == count) {
                    setState(() => _drag!.offset += details.delta);
                  }
                }
              : null,
          onPanEnd: canPick ? (_) => _drop(layout) : null,
          onPanCancel: held ? () => setState(() => _drag = null) : null,
          child: CardView(
            card: card,
            faceUp: faceUp,
            highlighted: hinted || _selected == pile && isTop,
            raised: held,
            // Cards squarely on top of others don't each need a shadow.
            shadow: index == 0 || spot.fan != Fan.none,
          ),
        ),
      ),
    );
  }
}
