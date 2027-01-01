import 'package:material_ui/material_ui.dart';

import 'cards/appearance.dart';
import 'klondike/screen.dart';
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
  late final _appearance = AppearanceController(widget.store)..load();

  @override
  void dispose() {
    _appearance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness brightness) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1B5E3F),
        brightness: brightness,
      ),
    );
    return AppearanceScope(
      controller: _appearance,
      child: MaterialApp(
        title: 'Solitaire',
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        home: KlondikeScreen(store: widget.store),
      ),
    );
  }
}
