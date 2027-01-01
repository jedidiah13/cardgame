import 'package:material_ui/material_ui.dart';

/// The heading above a group of settings.
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    ),
  );
}

/// Small print under a group of settings.
class Note extends StatelessWidget {
  const Note(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

String formatTime(int seconds) {
  final minutes = seconds ~/ 60 % 60;
  final rest = (seconds % 60).toString().padLeft(2, '0');
  final hours = seconds ~/ 3600;
  return hours == 0
      ? '$minutes:$rest'
      : '$hours:${minutes.toString().padLeft(2, '0')}:$rest';
}
