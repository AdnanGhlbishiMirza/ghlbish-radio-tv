import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cast/cast_finder.dart';
import '../cast/tv.dart';
import '../l10n/app_localizations.dart';
import '../player/live_player.dart';

/// Opens the list of TVs, and shows by its icon whether one is in use.
class CastButton extends StatelessWidget {
  const CastButton(this.player, {super.key});
  final LivePlayer player;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(player.tv == null ? Icons.cast : Icons.cast_connected),
    color: player.tv == null ? null : Theme.of(context).colorScheme.primary,
    tooltip: Strings.of(context).castTo,
    onPressed: () => showDialog<void>(context: context, builder: (_) => CastDialog(player)),
  );
}

/// Shows what the TV answered when it was given a stream. In English, for whoever looks for the cause.
class CastReportButton extends StatelessWidget {
  const CastReportButton(this.player, {super.key, this.color});
  final LivePlayer player;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    return TextButton.icon(
      icon: const Icon(Icons.info_outline),
      label: Text(t.castDetails),
      style: TextButton.styleFrom(foregroundColor: color),
      onPressed: () {
        final report = player.tv?.report ?? '';
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t.castDetails),
            content: SingleChildScrollView(
              child: SelectableText(report, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11)),
            ),
            actions: [
              TextButton(
                onPressed: () => Clipboard.setData(ClipboardData(text: report)),
                child: Text(MaterialLocalizations.of(context).copyButtonLabel),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: Text(t.close)),
            ],
          ),
        );
      },
    );
  }
}

class CastDialog extends StatefulWidget {
  const CastDialog(this.player, {super.key});
  final LivePlayer player;

  @override
  State<CastDialog> createState() => _CastDialogState();
}

class _CastDialogState extends State<CastDialog> {
  static const _usualWait = Duration(seconds: 8);

  final _finder = CastFinder.instance;
  bool _waited = false;
  String? _failed;
  late final Timer _wait;

  /// The slider's own position while it is dragged; the TV answers late.
  double? _dragged;

  LivePlayer get player => widget.player;

  @override
  void initState() {
    super.initState();
    unawaited(_finder.start());
    _wait = Timer(_usualWait, () => setState(() => _waited = true));
  }

  @override
  void dispose() {
    _wait.cancel();
    unawaited(_finder.stop());
    super.dispose();
  }

  Future<void> _connect(TvDevice device) async {
    setState(() => _failed = null);
    final connected = await player.connectTv(device);
    if (!mounted) return;
    connected ? Navigator.pop(context) : setState(() => _failed = device.name);
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([player, _finder]),
      builder: (context, _) {
        final tv = player.tv;
        return AlertDialog(
          title: Text(tv == null ? t.castTo : t.castingOn(tv.device.name)),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(child: tv == null ? _devices(t) : _controls(t, tv)),
          ),
          actions: [
            if (tv != null)
              TextButton(
                onPressed: () {
                  unawaited(player.disconnectTv());
                  Navigator.pop(context);
                },
                child: Text(t.castStop),
              ),
            TextButton(onPressed: () => Navigator.pop(context), child: Text(t.close)),
          ],
        );
      },
    );
  }

  Widget _devices(Strings t) {
    final devices = _finder.devices;
    final failed = _failed;
    Widget note(String text, {Color? color}) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Text(text, style: TextStyle(color: color)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final device in devices)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const Icon(Icons.tv),
            title: Text(device.name),
            subtitle: switch ([if (device.model != device.name) device.model, device.method].where((s) => s.isNotEmpty)) {
              final line when line.isNotEmpty => Text(line.join(' · ')),
              _ => null,
            },
            trailing: player.connecting?.id == device.id
                ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
                : null,
            enabled: player.connecting == null,
            onTap: () => _connect(device),
          ),
        if (failed != null) note(t.castConnectFailed(failed), color: Theme.of(context).colorScheme.error),
        if (devices.isEmpty) ...[
          const Padding(padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8), child: LinearProgressIndicator()),
          note(!_waited ? t.castSearching : [t.castNone, if (_finder.searchesDlna) t.castNoneDlna].join('\n\n')),
        ],
      ],
    );
  }

  Widget _controls(Strings t, TvSession tv) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _volume(t, tv),
        if (tv.device.viaPhone)
          Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: Text(t.castViaPhone)),
        if (tv.report != null) CastReportButton(player),
      ],
    ),
  );

  Widget _volume(Strings t, TvSession tv) => Row(
    children: [
      const Icon(Icons.volume_up),
      Expanded(
        child: Slider(
          value: _dragged ?? tv.volume ?? 0.5,
          divisions: 20,
          semanticFormatterCallback: (value) => '${t.castVolume} ${(value * 100).round()}%',
          onChanged: (value) => setState(() => _dragged = value),
          // Only where it comes to rest: a drag would flood the TV.
          onChangeEnd: (value) {
            _dragged = null;
            player.setTvVolume(value);
          },
        ),
      ),
    ],
  );
}
