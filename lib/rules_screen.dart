import 'package:material_ui/material_ui.dart';

import 'widgets.dart';

/// Explains how to play a game: headings, each with its paragraphs.
class RulesScreen extends StatelessWidget {
  const RulesScreen({
    super.key,
    required this.gameName,
    required this.sections,
    required this.onGuidedGame,
  });

  final String gameName;
  final Map<String, List<String>> sections;
  final VoidCallback onGuidedGame;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('How to play $gameName')),
    body: ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: FilledButton.icon(
            onPressed: onGuidedGame,
            icon: const Icon(Icons.school_outlined),
            label: const Text('Play a guided game'),
          ),
        ),
        for (final MapEntry(key: heading, value: paragraphs)
            in sections.entries) ...[
          SectionHeading(heading),
          for (final paragraph in paragraphs)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(
                paragraph,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
        ],
      ],
    ),
  );
}
