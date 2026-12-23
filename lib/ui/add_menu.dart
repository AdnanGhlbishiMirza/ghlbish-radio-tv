import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/station_importer.dart';
import '../l10n/app_localizations.dart';
import '../models/station.dart';
import 'labels.dart';
import 'station_lists.dart';

/// The + button: add one station, or import many.
class AddMenu extends StatelessWidget {
  const AddMenu(this.state, {required this.onNew, super.key});
  final AppState state;
  final VoidCallback onNew;

  Future<void> _importFile(BuildContext context) async {
    // Playlists come with many different MIME types, so every file is offered and the content decides.
    final file = await FilePicker.pickFile();
    if (file == null || !context.mounted) return;
    final choice = await showDialog<_ImportChoice>(context: context, builder: (_) => const _ImportDialog(withLink: false));
    if (choice == null) return;
    await state.importFrom(() async {
      if ((await file.length() ?? 0) > maxImportBytes) throw const ImportException(ImportProblem.tooLarge);
      return file.readAsBytes();
    }, choice.kind);
  }

  Future<void> _importLink(BuildContext context) async {
    final choice = await showDialog<_ImportChoice>(context: context, builder: (_) => const _ImportDialog(withLink: true));
    if (choice != null) await state.importFrom(() => state.directory.download(Uri.parse(choice.url)), choice.kind);
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    return PopupMenuButton<VoidCallback>(
      icon: const Icon(Icons.add),
      tooltip: t.addOrImport,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        menuItem(Icons.add, t.addStation, onNew),
        menuItem(Icons.file_open, t.importFile, () => unawaited(_importFile(context))),
        menuItem(Icons.link, t.importLink, () => unawaited(_importLink(context))),
        menuItem(Icons.restore, t.restore, state.restoreBundled),
      ],
    );
  }
}

class _ImportChoice {
  const _ImportChoice(this.url, this.kind);
  final String url;

  /// Null lets the importer decide for each entry.
  final Kind? kind;
}

class _ImportDialog extends StatefulWidget {
  const _ImportDialog({required this.withLink});
  final bool withLink;

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  String _url = '';
  Kind? _kind;

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    return AlertDialog(
      title: Text(t.importTitle),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          if (widget.withLink)
            TextField(
              onChanged: (v) => setState(() => _url = v.trim()),
              keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: t.importUrlLabel, hintText: 'https://'),
            ),
          Text(t.importKind),
          Wrap(
            spacing: 8,
            children: [
              for (final kind in [null, ...Kind.values])
                ChoiceChip(
                  label: Text(kind == null ? t.kindAuto : t.kind(kind)),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() => _kind = kind),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
          onPressed: widget.withLink && !StationImporter.isUrl(_url)
              ? null
              : () => Navigator.pop(context, _ImportChoice(_url, _kind)),
          child: Text(t.importAction),
        ),
      ],
    );
  }
}
