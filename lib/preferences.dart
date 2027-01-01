import 'package:material_ui/material_ui.dart';

import 'store.dart';

/// What the app shows when it opens.
enum OpenWith {
  unfinished('A game you were playing, or else the list'),
  lastGame('The last game you played'),
  list('The list of games');

  const OpenWith(this.label);
  final String label;
}

/// Choices that apply to every game and don't change how hard it is.
@immutable
class Preferences {
  const Preferences({
    this.autoFoundation = false,
    this.leftHanded = false,
    this.showTime = true,
    this.showMoves = true,
    this.sounds = true,
    this.winAnimation = true,
    this.openWith = OpenWith.unfinished,
  });

  final bool autoFoundation;
  final bool leftHanded;
  final bool showTime;
  final bool showMoves;
  final bool sounds;
  final bool winAnimation;
  final OpenWith openWith;

  Preferences copyWith({
    bool? autoFoundation,
    bool? leftHanded,
    bool? showTime,
    bool? showMoves,
    bool? sounds,
    bool? winAnimation,
    OpenWith? openWith,
  }) => Preferences(
    autoFoundation: autoFoundation ?? this.autoFoundation,
    leftHanded: leftHanded ?? this.leftHanded,
    showTime: showTime ?? this.showTime,
    showMoves: showMoves ?? this.showMoves,
    sounds: sounds ?? this.sounds,
    winAnimation: winAnimation ?? this.winAnimation,
    openWith: openWith ?? this.openWith,
  );

  Map<String, Object> toJson() => {
    'autoFoundation': autoFoundation,
    'leftHanded': leftHanded,
    'showTime': showTime,
    'showMoves': showMoves,
    'sounds': sounds,
    'winAnimation': winAnimation,
    'openWith': openWith.name,
  };

  factory Preferences.fromJson(Map<String, dynamic> json) => Preferences(
    autoFoundation: json['autoFoundation'] as bool? ?? false,
    leftHanded: json['leftHanded'] as bool? ?? false,
    showTime: json['showTime'] as bool? ?? true,
    showMoves: json['showMoves'] as bool? ?? true,
    sounds: json['sounds'] as bool? ?? true,
    winAnimation: json['winAnimation'] as bool? ?? true,
    openWith:
        OpenWith.values.asNameMap()[json['openWith']] ?? OpenWith.unfinished,
  );
}

/// Loads, saves and announces the player's preferences.
class PreferencesController extends ValueNotifier<Preferences> {
  PreferencesController(this._store) : super(const Preferences());

  static const _key = 'preferences';
  final Store _store;

  Future<void> load() async {
    try {
      // Up to version 1.1.0 these were saved with the Klondike settings.
      final saved =
          await _store.read(_key) ?? await _store.read('klondike.settings');
      if (saved != null) value = Preferences.fromJson(saved);
    } catch (error) {
      debugPrint('Ignoring unreadable preferences: $error');
    }
  }

  void choose(Preferences preferences) {
    value = preferences;
    _store.write(_key, preferences.toJson());
  }
}

class PreferencesScope extends InheritedNotifier<PreferencesController> {
  const PreferencesScope({
    super.key,
    required PreferencesController controller,
    required super.child,
  }) : super(notifier: controller);

  static PreferencesController controllerOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PreferencesScope>()!.notifier!;

  static Preferences of(BuildContext context) => controllerOf(context).value;
}
