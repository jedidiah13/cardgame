import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../cards/card_view.dart';
import '../cards/playing_card.dart';
import 'game.dart';

/// Where everything sits for a given amount of space.
class BoardLayout {
  BoardLayout(this.game, Size size, {required this.leftHanded}) {
    const aspect = 1.42;
    // Leave room for the top row plus a reasonable run of overlapping cards.
    final widthLimit = (size.width - 8) / (7 + 6 * _gapShare);
    final heightLimit = size.height / (aspect * 3.1);
    cardWidth = min(min(widthLimit, heightLimit), 110);
    cardHeight = cardWidth * aspect;
    _step = cardWidth * (1 + _gapShare);
    _left = (size.width - _step * 6 - cardWidth) / 2;
    _columnTop = 6 + cardHeight + cardWidth * 0.2;
    _bottom = size.height - 6;
  }

  static const _gapShare = 0.08;

  final KlondikeGame game;
  final bool leftHanded;
  late final double cardWidth;
  late final double cardHeight;
  late final double _step;
  late final double _left;
  late final double _columnTop;
  late final double _bottom;

  double _slot(int column) =>
      _left + _step * (leftHanded ? 6 - column : column);

  /// The top-left corner of an empty pile.
  Offset base(int pile) => switch (pile) {
    stock => Offset(_slot(6), 6),
    waste => Offset(_slot(5), 6),
    _ when isFoundation(pile) => Offset(
      leftHanded
          ? _left + _step * (3 + pile - firstFoundation)
          : _left + _step * (pile - firstFoundation),
      6,
    ),
    _ => Offset(_left + _step * (pile - firstColumn), _columnTop),
  };

  Offset cardAt(int pile, int index) {
    final start = base(pile);
    final length = game.pile(pile).length;
    if (pile == waste && game.rules.drawCount == 3) {
      // Fan the last three, with the playable card nearest the stock.
      final fromTop = min(length - 1 - index, min(length, 3) - 1);
      final shift = cardWidth * 0.4 * fromTop;
      return start.translate(leftHanded ? shift : -shift, 0);
    }
    if (!isColumn(pile)) return start;

    final down = game.faceDown(pile);
    var downStep = cardHeight * 0.15;
    var upStep = cardHeight * 0.30;
    final needed = down * downStep + max(0, length - 1 - down) * upStep;
    final room = _bottom - _columnTop - cardHeight;
    if (needed > room) {
      downStep *= room / needed;
      upStep *= room / needed;
    }
    return start.translate(
      0,
      min(index, down) * downStep + max(0, index - down) * upStep,
    );
  }

  /// The area that counts as dropping onto [pile].
  Rect dropArea(int pile) {
    final last = max(0, game.pile(pile).length - 1);
    final start = base(pile);
    final end = cardAt(pile, last);
    return Rect.fromLTRB(
      start.dx,
      start.dy,
      start.dx + cardWidth,
      end.dy + cardHeight,
    );
  }
}

class _Drag {
  _Drag(this.pile, this.count);
  final int pile;
  final int count;
  Offset offset = Offset.zero;
}

/// The table: shows the cards and turns taps and drags into moves.
class KlondikeBoard extends StatefulWidget {
  const KlondikeBoard({
    super.key,
    required this.game,
    required this.revision,
    required this.onMove,
    required this.leftHanded,
    this.hint,
  });

  final KlondikeGame game;

  /// Changes whenever the cards do, so that moved cards can be drawn on top.
  final int revision;
  final bool Function(Move move) onMove;
  final bool leftHanded;
  final Move? hint;

  @override
  State<KlondikeBoard> createState() => _KlondikeBoardState();
}

class _KlondikeBoardState extends State<KlondikeBoard> {
  _Drag? _drag;
  Map<PlayingCard, int> _pileOf = {};
  Set<PlayingCard> _justMoved = {};

  @override
  void initState() {
    super.initState();
    _pileOf = _findPiles();
  }

  @override
  void didUpdateWidget(KlondikeBoard old) {
    super.didUpdateWidget(old);
    if (old.revision == widget.revision && old.game == widget.game) return;
    final now = _findPiles();
    _justMoved = {
      for (final card in now.keys)
        if (now[card] != _pileOf[card]) card,
    };
    _pileOf = now;
    _drag = null;
  }

  Map<PlayingCard, int> _findPiles() => {
    for (var p = 0; p < pileCount; p++)
      for (final card in widget.game.pile(p)) card: p,
  };

  void _tapStock() {
    if (!widget.onMove(Move.draw)) widget.onMove(Move.recycle);
  }

  void _tapCard(int pile, int count) {
    if (pile == stock) return _tapStock();
    if (isFoundation(pile)) return;
    final move = widget.game.bestMoveFrom(pile, count);
    if (move != null) widget.onMove(move);
  }

  void _drop(BoardLayout layout) {
    final drag = _drag;
    if (drag == null) return;
    final index = widget.game.pile(drag.pile).length - drag.count;
    final held =
        layout.cardAt(drag.pile, index) + drag.offset &
        Size(layout.cardWidth, layout.cardHeight);
    Move? best;
    var bestArea = 0.0;
    for (var to = firstFoundation; to < pileCount; to++) {
      final move = Move(drag.pile, to, drag.count);
      if (!widget.game.isLegal(move)) continue;
      final overlap = held.intersect(layout.dropArea(to));
      if (overlap.width <= 0 || overlap.height <= 0) continue;
      final area = overlap.width * overlap.height;
      if (area > bestArea) {
        best = move;
        bestArea = area;
      }
    }
    setState(() {
      // Keep the cards on top while they slide back.
      _justMoved = widget.game.pile(drag.pile).skip(index).toSet();
      _drag = null;
    });
    if (best != null) widget.onMove(best);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = BoardLayout(
        widget.game,
        constraints.biggest,
        leftHanded: widget.leftHanded,
      );
      final resting = <Widget>[];
      final moving = <Widget>[];
      final dragged = <Widget>[];
      for (var pile = 0; pile < pileCount; pile++) {
        final cards = widget.game.pile(pile);
        for (var i = 0; i < cards.length; i++) {
          final held = _drag?.pile == pile && i >= cards.length - _drag!.count;
          final list = held
              ? dragged
              : _justMoved.contains(cards[i])
              ? moving
              : resting;
          list.add(_card(layout, pile, i, cards, held));
        }
      }
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (var pile = 0; pile < pileCount; pile++) _slot(layout, pile),
          ...resting,
          ...moving,
          ...dragged,
        ],
      );
    },
  );

  Widget _slot(BoardLayout layout, int pile) {
    final at = layout.base(pile);
    final game = widget.game;
    final canRecycle = game.isLegal(Move.recycle);
    final hinted = widget.hint?.to == pile && pile != waste;
    return Positioned(
      key: ValueKey('slot$pile'),
      left: at.dx,
      top: at.dy,
      width: layout.cardWidth,
      height: layout.cardHeight,
      child: GestureDetector(
        onTap: pile == stock ? _tapStock : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(layout.cardWidth * 0.09),
            border: Border.all(
              color: hinted ? const Color(0xFFFFB300) : Colors.white24,
              width: hinted ? 3 : 1,
            ),
          ),
          child: pile == stock
              ? Icon(
                  canRecycle || game.pile(waste).isEmpty
                      ? Icons.refresh
                      : Icons.block,
                  semanticLabel: canRecycle
                      ? 'Turn the waste over'
                      : 'Stock is empty',
                  color: canRecycle ? Colors.white70 : Colors.white24,
                  size: layout.cardWidth * 0.55,
                )
              : isFoundation(pile)
              ? Center(
                  child: Text(
                    'A',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: Colors.white30,
                      fontSize: layout.cardWidth * 0.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }

  Widget _card(
    BoardLayout layout,
    int pile,
    int index,
    List<PlayingCard> cards,
    bool held,
  ) {
    final card = cards[index];
    final count = cards.length - index;
    final isTop = index == cards.length - 1;
    final faceUp = pile != stock && index >= widget.game.faceDown(pile);
    final playable = faceUp && (isColumn(pile) || isTop);
    final at =
        layout.cardAt(pile, index) + (held ? _drag!.offset : Offset.zero);

    final hint = widget.hint;
    final highlighted =
        hint != null &&
        (hint.from == pile && (pile == stock || count <= hint.count) ||
            hint.to == pile && isTop && pile != waste && pile != stock);

    return AnimatedPositioned(
      key: ValueKey(card),
      duration: held ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      left: at.dx,
      top: at.dy,
      width: layout.cardWidth,
      height: layout.cardHeight,
      child: Semantics(
        label: pile == stock
            ? 'Stock, ${cards.length} cards'
            : faceUp
            ? card.name
            : 'Face-down card',
        button: playable || pile == stock,
        excludeSemantics: !playable && !(pile == stock && index == 0),
        child: GestureDetector(
          onTap: playable || pile == stock ? () => _tapCard(pile, count) : null,
          onPanStart: playable
              ? (_) {
                  if (_drag == null) {
                    setState(() => _drag = _Drag(pile, count));
                  }
                }
              : null,
          onPanUpdate: playable
              ? (details) {
                  if (_drag?.pile == pile && _drag?.count == count) {
                    setState(() => _drag!.offset += details.delta);
                  }
                }
              : null,
          onPanEnd: playable ? (_) => _drop(layout) : null,
          onPanCancel: playable && held
              ? () => setState(() => _drag = null)
              : null,
          child: CardView(
            card: card,
            faceUp: faceUp,
            highlighted: highlighted,
            raised: held,
            shadow: index == 0 || pile == waste || isColumn(pile),
          ),
        ),
      ),
    );
  }
}
