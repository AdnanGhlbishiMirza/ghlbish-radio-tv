import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/names.dart';
import '../data/station_filter.dart';
import '../data/station_importer.dart';
import '../l10n/app_localizations.dart';
import '../models/station.dart';
import 'labels.dart';
import 'pick_dialog.dart';

/// Adds a station when [station] has no id yet, otherwise edits it. Returns the result.
class EditDialog extends StatefulWidget {
  const EditDialog(this.state, this.station, {super.key});
  final AppState state;
  final Station station;

  @override
  State<EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<EditDialog> {
  late Kind _kind = widget.station.kind;
  late final _name = TextEditingController(text: widget.station.name);
  late final _links = TextEditingController(text: widget.station.urls.join('\n'));
  late final _logo = TextEditingController(text: _shippedLogo ? '' : widget.station.logo);
  final _fields = <Field, TextEditingController>{};

  /// Its path means nothing to the user, so the field stays empty until they enter their own.
  bool get _shippedLogo => widget.station.logo.startsWith('assets/');

  Names get names => widget.state.names;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fields.isNotEmpty) return;
    for (final f in Field.values) {
      final value = f.of(widget.station);
      _fields[f] = TextEditingController(text: value.isEmpty ? '' : _label(f, value));
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _links, _logo, ..._fields.values]) {
      c.dispose();
    }
    super.dispose();
  }

  String _label(Field f, String value) => widget.state.label(Strings.of(context), f, value);

  /// Turns what was typed or picked back into the stored value.
  String _stored(Field f) {
    final text = _fields[f]!.text.trim();
    if (text.isEmpty) return '';
    for (final option in _options(f)) {
      if (normalize(_label(f, option)) == normalize(text)) return option;
    }
    return switch (f) {
      Field.country => names.parseCountry(text),
      Field.city => names.parseCity(text),
      Field.language => names.parseLanguage(text),
      Field.category => text,
    };
  }

  /// Values already in use, so the same city isn't typed two ways.
  List<String> _options(Field f) {
    final values = {
      if (f == Field.category) ...categoryKeys,
      if (f == Field.country) ...['IQ', 'SY', 'TR', 'IR'],
      for (final s in widget.state.library) f.of(s),
    }..remove('');
    return values.toList()..sort((a, b) => normalize(_label(f, a)).compareTo(normalize(_label(f, b))));
  }

  List<String> get _urls => _links.text.split(RegExp(r'\s+')).where((u) => u.isNotEmpty).toList();
  bool get _linksValid => _urls.isNotEmpty && _urls.every(StationImporter.isUrl);

  String get _logoText => _logo.text.trim();
  bool get _logoValid => _logoText.isEmpty || StationImporter.isUrl(_logoText);

  void _save() {
    final old = widget.station;
    final urls = _urls;
    final name = _name.text.trim();
    Navigator.pop(
      context,
      Station(
        id: old.id.isEmpty ? StationImporter.idFor(urls.first) : old.id,
        name: name,
        // A renamed station goes by its new name in every language.
        latin: name == old.name ? old.latin : '',
        kind: _kind,
        urls: urls,
        country: _stored(Field.country),
        city: _stored(Field.city),
        language: _stored(Field.language),
        category: _stored(Field.category),
        logo: _logoText.isEmpty && _shippedLogo ? old.logo : _logoText,
        hls: old.hls && urls.firstOrNull == old.urls.firstOrNull,
        headers: old.headers,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    return AlertDialog(
      title: Text(widget.station.id.isEmpty ? t.addStation : t.editStation),
      scrollable: true,
      content: SizedBox(
        width: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final kind in Kind.values)
                  ChoiceChip(label: Text(t.kind(kind)), selected: _kind == kind, onSelected: (_) => setState(() => _kind = kind)),
              ],
            ),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: t.fieldName),
            ),
            TextField(
              controller: _links,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.multiline,
              textDirection: TextDirection.ltr,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: t.streamLinks,
                helperText: t.streamLinksHelp,
                helperMaxLines: 2,
                hintText: 'https://',
                error: _links.text.trim().isEmpty || _linksValid ? null : const SizedBox.shrink(),
              ),
            ),
            TextField(
              controller: _logo,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: t.logoLink,
                hintText: 'https://',
                error: _logoValid ? null : const SizedBox.shrink(),
              ),
            ),
            for (final f in Field.values)
              TextField(
                controller: _fields[f],
                decoration: InputDecoration(
                  labelText: t.field(f),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.arrow_drop_down),
                    tooltip: t.chooseField(t.field(f)),
                    onPressed: () async {
                      final picked = await pick(context, title: t.field(f), options: _options(f), label: (v) => _label(f, v));
                      if (picked != null && mounted) _fields[f]!.text = _label(f, picked.value);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(onPressed: _name.text.trim().isNotEmpty && _linksValid && _logoValid ? _save : null, child: Text(t.save)),
      ],
    );
  }
}
