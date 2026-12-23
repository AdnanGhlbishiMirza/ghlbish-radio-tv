import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// A chosen option. Wrapped so that choosing "null" differs from closing the dialog.
class Picked<T> {
  const Picked(this.value);
  final T value;
}

Future<Picked<T>?> pick<T>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required String Function(T) label,
  T? selected,
}) => showDialog<Picked<T>>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    contentPadding: const EdgeInsets.symmetric(vertical: 12),
    content: SizedBox(
      width: 320,
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: options.length,
        itemBuilder: (context, i) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(label(options[i])),
          selected: options[i] == selected,
          onTap: () => Navigator.pop(context, Picked(options[i])),
        ),
      ),
    ),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(Strings.of(context).cancel))],
  ),
);
