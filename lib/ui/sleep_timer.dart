import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../player/live_player.dart';

/// Opens the sleep timer, and shows by its colour whether it is running.
class SleepButton extends StatelessWidget {
  const SleepButton(this.state, {super.key});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final on = state.player.sleepLeft != null;
    return IconButton(
      icon: Icon(on ? Icons.bedtime : Icons.bedtime_outlined),
      color: on ? Theme.of(context).colorScheme.primary : null,
      tooltip: Strings.of(context).sleepTimer,
      onPressed: () => showDialog<void>(context: context, builder: (_) => SleepDialog(state)),
    );
  }
}

/// The time left, counting down by itself.
class SleepCountdown extends StatefulWidget {
  const SleepCountdown(this.player, {super.key});
  final LivePlayer player;

  @override
  State<SleepCountdown> createState() => _SleepCountdownState();
}

class _SleepCountdownState extends State<SleepCountdown> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  static String _clock(Duration left) {
    String two(int n) => '$n'.padLeft(2, '0');
    final seconds = (left.inMilliseconds / 1000).ceil();
    final rest = '${two(seconds ~/ 60 % 60)}:${two(seconds % 60)}';
    return seconds < 3600 ? rest : '${seconds ~/ 3600}:$rest';
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.player.sleepLeft;
    if (left == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(Icons.bedtime, size: 14, color: theme.colorScheme.secondary, semanticLabel: Strings.of(context).sleepTimer),
        Text(
          _clock(left),
          textDirection: TextDirection.ltr,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.secondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class SleepDialog extends StatefulWidget {
  const SleepDialog(this.state, {super.key});
  final AppState state;

  @override
  State<SleepDialog> createState() => _SleepDialogState();
}

class _SleepDialogState extends State<SleepDialog> {
  static const _usual = [15, 30, 45, 60, 90, 120];
  static const _step = 5, _longest = 240;

  late int _minutes = widget.state.sleepMinutes;

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final player = widget.state.player;
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) => AlertDialog(
        title: Text(t.sleepTimer),
        content: SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(t.sleepNote, textAlign: TextAlign.center),
                if (player.sleepLeft != null) ...[const SizedBox(height: 8), SleepCountdown(player)],
                const SizedBox(height: 16),
                Text(t.sleepMinutes(_minutes), style: text.headlineSmall),
                Slider(
                  value: _minutes.toDouble(),
                  min: _step.toDouble(),
                  max: _longest.toDouble(),
                  divisions: _longest ~/ _step - 1,
                  semanticFormatterCallback: (value) => t.sleepMinutes(value.round()),
                  onChanged: (value) => setState(() => _minutes = value.round()),
                ),
                Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final minutes in _usual)
                      ChoiceChip(
                        label: Text('$minutes'),
                        tooltip: t.sleepMinutes(minutes),
                        showCheckmark: false,
                        selected: minutes == _minutes,
                        onSelected: (_) => setState(() => _minutes = minutes),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (player.sleepLeft != null)
            TextButton(
              onPressed: () {
                player.setSleepTimer(null);
                Navigator.pop(context);
              },
              child: Text(t.sleepOff),
            )
          else
            TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
          FilledButton(
            // The station may have been stopped from the notification meanwhile.
            onPressed: player.current == null
                ? null
                : () {
                    widget.state.startSleepTimer(_minutes);
                    Navigator.pop(context);
                  },
            child: Text(t.sleepStart),
          ),
        ],
      ),
    );
  }
}
