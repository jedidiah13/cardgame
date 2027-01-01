import 'package:material_ui/material_ui.dart';

import '../widgets.dart';
import 'appearance.dart';
import 'card_view.dart';
import 'playing_card.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppearanceScope.controllerOf(context);
    final look = controller.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Colors')),
      body: Column(
        children: [
          // Stays in view so every change shows right away.
          _Preview(look),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const SectionHeading('Table'),
                _Swatches([
                  for (final c in TableColor.values)
                    _Swatch(
                      name: 'table ${c.name}',
                      label: c.label,
                      color: c.color,
                      selected: c == look.table,
                      onTap: () => controller.choose(look.copyWith(table: c)),
                    ),
                ]),
                const SectionHeading('Card back'),
                _Swatches([
                  for (final c in BackColor.values)
                    _Swatch(
                      name: 'back ${c.name}',
                      label: c.label,
                      color: c.color,
                      selected: c == look.back,
                      onTap: () => controller.choose(look.copyWith(back: c)),
                    ),
                ]),
                const SectionHeading('Card face'),
                _Swatches([
                  for (final c in FaceColor.values)
                    _Swatch(
                      name: 'face ${c.name}',
                      label: c.label,
                      color: c.color,
                      selected: c == look.face,
                      onTap: look.redSuits.clashesWith(look.blackSuits, c)
                          ? null
                          : () => controller.choose(look.copyWith(face: c)),
                    ),
                ]),
                const SectionHeading('Hearts and diamonds'),
                _Swatches([
                  for (final c in SuitColor.values)
                    _Swatch(
                      name: 'red ${c.name}',
                      label: c.labelOn(look.face),
                      color: c.on(look.face),
                      selected: c == look.redSuits,
                      onTap: c.clashesWith(look.blackSuits, look.face)
                          ? null
                          : () => controller.choose(look.copyWith(redSuits: c)),
                    ),
                ]),
                const SectionHeading('Spades and clubs'),
                _Swatches([
                  for (final c in SuitColor.values)
                    _Swatch(
                      name: 'black ${c.name}',
                      label: c.labelOn(look.face),
                      color: c.on(look.face),
                      selected: c == look.blackSuits,
                      onTap: c.clashesWith(look.redSuits, look.face)
                          ? null
                          : () =>
                                controller.choose(look.copyWith(blackSuits: c)),
                    ),
                ]),
                const Note(
                  'Crossed-out colors would make your two suit colors look too alike. '
                  'Suit colors get lighter on a dark card face so they stay '
                  'easy to read.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: OutlinedButton(
                    onPressed: look == const Appearance()
                        ? null
                        : () => controller.choose(const Appearance()),
                    child: const Text('Use the original colors'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.look);
  final Appearance look;

  @override
  Widget build(BuildContext context) {
    final cards = [
      (PlayingCard.of(Suit.spades, 1), false),
      (PlayingCard.of(Suit.spades, 1), true),
      (PlayingCard.of(Suit.hearts, 12), true),
      (PlayingCard.of(Suit.clubs, 11), true),
      (PlayingCard.of(Suit.diamonds, 10), true),
    ];
    return ExcludeSemantics(
      child: Container(
        width: double.infinity,
        color: look.table.color,
        padding: const EdgeInsets.all(14),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              for (final (card, faceUp) in cards)
                SizedBox(
                  width: 54,
                  height: 77,
                  child: CardView(card: card, faceUp: faceUp),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatches extends StatelessWidget {
  const _Swatches(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Wrap(children: children),
  );
}

class _Swatch extends StatelessWidget {
  _Swatch({
    required String name,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  }) : super(key: ValueKey(name));

  final String label;
  final Color color;
  final bool selected;

  /// Null when this color can't be picked.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final blocked = onTap == null;
    return Semantics(
      label: blocked
          ? '$label, would make your suit colors look too alike'
          : label,
      button: true,
      enabled: !blocked,
      selected: selected,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: 28,
          child: Container(
            width: 48,
            height: 48,
            margin: const EdgeInsets.all(1),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                width: 3,
                color: selected ? scheme.primary : Colors.transparent,
              ),
            ),
            child: CustomPaint(
              foregroundPainter: blocked ? _Cross(scheme.onSurface) : null,
              child: Opacity(
                opacity: blocked ? 0.35 : 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: scheme.outline),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Cross extends CustomPainter {
  _Cross(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawLine(
    size.bottomLeft(Offset.zero),
    size.topRight(Offset.zero),
    Paint()
      ..color = color
      ..strokeWidth = 2.5,
  );

  @override
  bool shouldRepaint(_Cross old) => old.color != color;
}
