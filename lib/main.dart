import 'package:material_ui/material_ui.dart';

import 'cards/appearance.dart';
import 'engine/game_info.dart';
import 'home_screen.dart';
import 'preferences.dart';
import 'store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(CardGameApp(store: DeviceStore()));
}

class CardGameApp extends StatefulWidget {
  const CardGameApp({super.key, required this.store});

  final Store store;

  @override
  State<CardGameApp> createState() => _CardGameAppState();
}

class _CardGameAppState extends State<CardGameApp> {
  late final _appearance = AppearanceController(widget.store);
  late final _preferences = PreferencesController(widget.store);

  /// The game to open straight away, if any.
  GameInfo? _start;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _appearance.load();
    await _preferences.load();
    try {
      final last = await lastGame(widget.store);
      final open = switch (_preferences.value.openWith) {
        OpenWith.list => false,
        OpenWith.lastGame => true,
        OpenWith.unfinished =>
          last != null && await isUnfinished(last, widget.store),
      };
      if (open) _start = last;
    } catch (error) {
      debugPrint('Opening the list instead of the last game: $error');
    }
    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _appearance.dispose();
    _preferences.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox();
    ThemeData theme(Brightness brightness) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1B5E3F),
        brightness: brightness,
      ),
    );
    return PreferencesScope(
      controller: _preferences,
      child: AppearanceScope(
        controller: _appearance,
        child: MaterialApp(
          title: 'Solitaire',
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          onGenerateRoute: (_) => null,
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(
              builder: (_) => HomeScreen(store: widget.store),
            ),
            if (_start case final game?) gameRoute(game, widget.store),
          ],
        ),
      ),
    );
  }
}
