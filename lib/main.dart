import 'package:material_ui/material_ui.dart';

import 'klondike/screen.dart';
import 'store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(CardGameApp(store: DeviceStore()));
}

class CardGameApp extends StatelessWidget {
  const CardGameApp({super.key, required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness brightness) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1B5E3F),
        brightness: brightness,
      ),
    );
    return MaterialApp(
      title: 'Solitaire',
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: KlondikeScreen(store: store),
    );
  }
}
