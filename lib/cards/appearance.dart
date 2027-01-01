import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../store.dart';
import 'playing_card.dart';

enum TableColor {
  green('Green', Color(0xFF1B5E3F)),
  blue('Blue', Color(0xFF23485F)),
  burgundy('Burgundy', Color(0xFF5B2A3C)),
  purple('Purple', Color(0xFF43356B)),
  brown('Brown', Color(0xFF65482C)),
  charcoal('Charcoal', Color(0xFF34383D));

  const TableColor(this.label, this.color);
  final String label;
  final Color color;
}

enum BackColor {
  blue('Blue', Color(0xFF1F4E8C)),
  red('Red', Color(0xFF8A2B36)),
  green('Green', Color(0xFF1D6B55)),
  purple('Purple', Color(0xFF5A3D86)),
  orange('Orange', Color(0xFFA8540F)),
  black('Black', Color(0xFF33373D));

  const BackColor(this.label, this.color);
  final String label;
  final Color color;
}

enum FaceColor {
  white('White', Color(0xFFFFFEFA)),
  cream('Cream', Color(0xFFF7EDD5)),
  paleBlue('Pale blue', Color(0xFFE6EEF6)),
  gray('Gray', Color(0xFFE9E9E9)),
  dark('Dark', Color(0xFF25292E));

  const FaceColor(this.label, this.color);
  final String label;
  final Color color;

  bool get isDark => this == dark;
}

/// A color for a pair of suits. Each has a dark and a light shade, so that it
/// stays readable on every card face.
enum SuitColor {
  black('Black', Color(0xFF1B1F23), Color(0xFFF1F3F5)),
  red('Red', Color(0xFFC62828), Color(0xFFFF8A80)),
  pink('Pink', Color(0xFFA0185E), Color(0xFFFF9BD2)),
  orange('Orange', Color(0xFF9C4300), Color(0xFFFFB054)),
  green('Green', Color(0xFF17633A), Color(0xFF7BDC9A)),
  blue('Blue', Color(0xFF1A49A8), Color(0xFF8AB8FF)),
  purple('Purple', Color(0xFF5E2CA5), Color(0xFFC7A6FF));

  const SuitColor(this._label, this._onLight, this._onDark);
  final String _label;
  final Color _onLight;
  final Color _onDark;

  Color on(FaceColor face) => face.isDark ? _onDark : _onLight;

  String labelOn(FaceColor face) =>
      this == black && face.isDark ? 'White' : _label;

  /// Whether the two would be hard to tell apart on [face].
  bool clashesWith(SuitColor other, FaceColor face) =>
      colorDistance(on(face), other.on(face)) < minSuitDistance;
}

/// The least [colorDistance] allowed between the two pairs of suits.
const minSuitDistance = 56.0;

/// How different two colors look: the distance between them in CIELAB, where
/// black and white are 100 apart.
double colorDistance(Color a, Color b) {
  final (l1, a1, b1) = _lab(a);
  final (l2, a2, b2) = _lab(b);
  return sqrt(pow(l1 - l2, 2) + pow(a1 - a2, 2) + pow(b1 - b2, 2));
}

(double, double, double) _lab(Color color) {
  double linear(double c) =>
      c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4).toDouble();
  double f(double t) =>
      t > 0.008856 ? pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
  final (r, g, b) = (linear(color.r), linear(color.g), linear(color.b));
  final x = f((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047);
  final y = f(0.2126 * r + 0.7152 * g + 0.0722 * b);
  final z = f((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883);
  return (116 * y - 16, 500 * (x - y), 200 * (y - z));
}

/// The colors the player has picked. Hearts and diamonds always share one
/// color, and spades and clubs share another.
@immutable
class Appearance {
  const Appearance({
    this.table = TableColor.green,
    this.back = BackColor.blue,
    this.face = FaceColor.white,
    this.redSuits = SuitColor.red,
    this.blackSuits = SuitColor.black,
  });

  final TableColor table;
  final BackColor back;
  final FaceColor face;
  final SuitColor redSuits;
  final SuitColor blackSuits;

  Color suitColor(Suit suit) => (suit.isRed ? redSuits : blackSuits).on(face);

  bool get suitsClash => redSuits.clashesWith(blackSuits, face);

  Appearance copyWith({
    TableColor? table,
    BackColor? back,
    FaceColor? face,
    SuitColor? redSuits,
    SuitColor? blackSuits,
  }) => Appearance(
    table: table ?? this.table,
    back: back ?? this.back,
    face: face ?? this.face,
    redSuits: redSuits ?? this.redSuits,
    blackSuits: blackSuits ?? this.blackSuits,
  );

  Map<String, Object> toJson() => {
    'table': table.name,
    'back': back.name,
    'face': face.name,
    'redSuits': redSuits.name,
    'blackSuits': blackSuits.name,
  };

  factory Appearance.fromJson(Map<String, dynamic> json) {
    const base = Appearance();
    final loaded = Appearance(
      table: TableColor.values.asNameMap()[json['table']] ?? base.table,
      back: BackColor.values.asNameMap()[json['back']] ?? base.back,
      face: FaceColor.values.asNameMap()[json['face']] ?? base.face,
      redSuits: SuitColor.values.asNameMap()[json['redSuits']] ?? base.redSuits,
      blackSuits:
          SuitColor.values.asNameMap()[json['blackSuits']] ?? base.blackSuits,
    );
    return loaded.suitsClash
        ? loaded.copyWith(redSuits: base.redSuits, blackSuits: base.blackSuits)
        : loaded;
  }

  @override
  bool operator ==(Object other) =>
      other is Appearance &&
      other.table == table &&
      other.back == back &&
      other.face == face &&
      other.redSuits == redSuits &&
      other.blackSuits == blackSuits;

  @override
  int get hashCode => Object.hash(table, back, face, redSuits, blackSuits);
}

/// Loads, saves and announces the player's colors.
class AppearanceController extends ValueNotifier<Appearance> {
  AppearanceController(this._store) : super(const Appearance());

  static const _key = 'appearance';
  final Store _store;

  Future<void> load() async {
    try {
      final saved = await _store.read(_key);
      if (saved != null) value = Appearance.fromJson(saved);
    } catch (error) {
      debugPrint('Ignoring unreadable colors: $error');
    }
  }

  void choose(Appearance appearance) {
    value = appearance;
    _store.write(_key, appearance.toJson());
  }
}

/// Gives every screen the player's colors.
class AppearanceScope extends InheritedNotifier<AppearanceController> {
  const AppearanceScope({
    super.key,
    required AppearanceController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppearanceController controllerOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>()!.notifier!;

  static Appearance of(BuildContext context) => controllerOf(context).value;
}
