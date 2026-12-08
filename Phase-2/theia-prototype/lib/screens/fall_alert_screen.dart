// Full-screen fall alert (FR7): 10-second cancelable countdown, then the
// "help is on the way" summary of who was contacted.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/emergency_service.dart';
import '../theme.dart';
import 'settings_screen.dart' show AlertLogTile;

class FallAlertScreen extends StatelessWidget {
  const FallAlertScreen({super.key});

  void _close(BuildContext context) {
    context.read<EmergencyService>().reset();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final em = context.watch<EmergencyService>();
    final counting = em.state == EmergencyState.countingDown;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (counting) em.cancel();
        _close(context);
      },
      child: Scaffold(
        body: SafeArea(
          child: switch (em.state) {
            EmergencyState.countingDown => _countdown(context, em),
            EmergencyState.dispatched => _dispatched(context, em),
            _ => _cancelled(context),
          },
        ),
      ),
    );
  }

  Widget _countdown(BuildContext context, EmergencyService em) {
    final fraction = em.remaining / EmergencyService.countdownSeconds;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: const Text(
              'FALL DETECTED',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: TheiaColors.closure,
                fontSize: 30,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Emergency services and your primary contact will be contacted in',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17),
          ),
          const Spacer(),
          Center(
            child: Semantics(
              liveRegion: true,
              label: '${em.remaining} seconds',
              excludeSemantics: true,
              child: SizedBox(
                width: 200,
                height: 200,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: fraction,
                      strokeWidth: 12,
                      color: TheiaColors.closure,
                      backgroundColor: TheiaColors.divider,
                    ),
                    Center(
                      child: Text(
                        '${em.remaining}',
                        style: const TextStyle(
                          fontSize: 84,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          SizedBox(
            height: 88,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: TheiaColors.ink,
                textStyle: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onPressed: () {
                em.cancel();
                _close(context);
              },
              child: const Text("I'm OK — Cancel"),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: TheiaColors.closure,
              side: const BorderSide(color: TheiaColors.closure),
            ),
            onPressed: em.callNow,
            icon: const Icon(Icons.call),
            label: const Text('Call now'),
          ),
        ],
      ),
    );
  }

  Widget _dispatched(BuildContext context, EmergencyService em) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Semantics(
            liveRegion: true,
            child: Column(
              children: [
                const Icon(
                  Icons.emergency_share,
                  size: 56,
                  color: TheiaColors.closure,
                ),
                const SizedBox(height: 8),
                const Text(
                  'HELP IS ON THE WAY',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  em.dialerOpened
                      ? 'The dialer was opened with the test emergency number.'
                      : 'Alerts were sent. The dialer could not be opened on this device.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: TheiaColors.muted),
                ),
              ],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text('CONTACTED', style: kLabelStyle),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: em.lastDispatch.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (_, i) => AlertLogTile(entry: em.lastDispatch[i]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: em.reopenDialer,
                  icon: const Icon(Icons.dialpad),
                  label: const Text('Open dialer'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => _close(context),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cancelled(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Alert cancelled', style: TextStyle(fontSize: 22)),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => _close(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
