// User settings: audio, vibration patterns per cue, milestone alerts,
// routing preference, button size, building, emergency number, demo tools.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/feedback_service.dart';
import '../services/location_service.dart';
import '../services/nav_session.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

final List<String> kPatternNames = kVibrationPatterns.keys.toList();

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final feedback = context.read<FeedbackService>();
    final s = app.settings;

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const SectionLabel('Audio'),
        SwitchListTile(
          title: const Text('Spoken directions'),
          value: s.speechOn,
          onChanged: (v) => app.updateSettings((s) => s.speechOn = v),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Text('Speech rate'),
              Expanded(
                child: Slider(
                  min: 0.2,
                  max: 0.8,
                  divisions: 6,
                  value: s.speechRate.clamp(0.2, 0.8),
                  label: s.speechRate.toStringAsFixed(1),
                  onChanged: (v) => app.updateSettings((s) => s.speechRate = v),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: () =>
                feedback.sayNow('Turn left and walk 10 meters to Room 204.'),
            icon: const Icon(Icons.volume_up),
            label: const Text('Hear sample'),
          ),
        ),

        const SectionLabel('Vibration'),
        SwitchListTile(
          title: const Text('Vibration cues'),
          value: s.vibrationOn,
          onChanged: (v) => app.updateSettings((s) => s.vibrationOn = v),
        ),
        for (final cue in CueType.values)
          ArrowSelector(
            label: cue.label,
            values: kPatternNames,
            index: kPatternNames.indexOf(s.vibration[cue] ?? '1 short'),
            onChanged: (i) {
              app.updateSettings((s) => s.vibration[cue] = kPatternNames[i]);
              feedback.playPattern(kPatternNames[i], cue: cue);
            },
            trailing: IconButton(
              tooltip: 'Test ${cue.label} vibration',
              icon: const Icon(Icons.vibration),
              onPressed: () => feedback.cue(cue),
            ),
          ),

        const SectionLabel('Alerts'),
        SwitchListTile(
          title: const Text('Milestone announcements'),
          subtitle: const Text(
            'Floor changes and "within two rooms" of the destination',
          ),
          value: s.milestoneAlerts,
          onChanged: (v) => app.updateSettings((s) => s.milestoneAlerts = v),
        ),

        const SectionLabel('Routing'),
        SwitchListTile(
          title: const Text('Prefer accessible routes'),
          subtitle: const Text('Avoid stairs and narrow passages by default'),
          value: s.preferAccessible,
          onChanged: (v) => app.updateSettings((s) => s.preferAccessible = v),
        ),

        const SectionLabel('Display'),
        ArrowSelector(
          label: 'Button size',
          values: kButtonSizeNames,
          index: s.buttonSize,
          onChanged: (i) => app.updateSettings((s) => s.buttonSize = i),
        ),

        const SectionLabel('Building'),
        ArrowSelector(
          label: 'Current building',
          values: app.buildings.map((b) => b.name).toList(),
          index: app.buildings.indexWhere((b) => b.id == app.activeBuilding.id),
          onChanged: (i) {
            context.read<NavSession>().cancel();
            app.updateSettings((s) => s.activeBuildingId = app.buildings[i].id);
            context.read<LocationService>().resetToEntrance();
          },
        ),

        const SectionLabel('Emergency'),
        ListTile(
          leading: const Icon(Icons.phone_forwarded),
          title: const Text('Test emergency number'),
          subtitle: Text(
            '${s.emergencyTestNumber}  ·  dialed instead of 911 in this prototype',
          ),
          trailing: const Icon(Icons.edit),
          onTap: () async {
            final v = await textPrompt(
              context,
              'Test emergency number',
              initial: s.emergencyTestNumber,
              hint: 'Team member phone number',
            );
            if (v != null && v.isNotEmpty) {
              app.updateSettings((s) => s.emergencyTestNumber = v);
            }
          },
        ),
        ListTile(
          leading: const Icon(Icons.receipt_long),
          title: const Text('Emergency alert log'),
          subtitle: Text('${app.alertLog.length} message(s) sent'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const AlertLogScreen())),
        ),

        const SectionLabel('Demo'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              const Text('Auto-walk speed'),
              Expanded(
                child: Slider(
                  min: 0.5,
                  max: 3,
                  divisions: 5,
                  value: s.walkSpeed.clamp(0.5, 3),
                  label: '${(s.walkSpeed * 4).toStringAsFixed(0)} m/s',
                  onChanged: (v) => app.updateSettings((s) => s.walkSpeed = v),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: TheiaColors.closure,
              side: const BorderSide(color: TheiaColors.closure),
            ),
            onPressed: () async {
              if (await confirmDialog(
                context,
                'Reset demo data',
                'Restore all buildings, users, contacts and settings to the defaults?',
                confirm: 'Reset',
              )) {
                if (!context.mounted) return;
                context.read<NavSession>().cancel();
                await app.resetDemo();
                if (!context.mounted) return;
                context.read<LocationService>().resetToEntrance();
                showSnack(context, 'Demo data reset.');
              }
            },
            icon: const Icon(Icons.restart_alt),
            label: const Text('Reset demo data'),
          ),
        ),
      ],
    );
  }
}

class AlertLogScreen extends StatelessWidget {
  const AlertLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('ALERT LOG'),
        actions: [
          if (app.alertLog.isNotEmpty)
            IconButton(
              tooltip: 'Clear log',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                if (await confirmDialog(
                  context,
                  'Clear log',
                  'Delete all log entries?',
                )) {
                  app.clearAlertLog();
                }
              },
            ),
        ],
      ),
      body: app.alertLog.isEmpty
          ? const Center(child: Text('No emergency alerts have been sent.'))
          : ListView.separated(
              itemCount: app.alertLog.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (_, i) => AlertLogTile(entry: app.alertLog[i]),
            ),
    );
  }
}

class AlertLogTile extends StatelessWidget {
  const AlertLogTile({super.key, required this.entry});
  final AlertLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final t = entry.time;
    final stamp =
        '${t.month}/${t.day} ${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
    final icon = switch (entry.channel) {
      'Phone call' => Icons.phone_in_talk,
      'SMS' => Icons.sms_outlined,
      _ => Icons.notifications_active_outlined,
    };
    return ListTile(
      leading: Icon(icon),
      title: Text(entry.recipient),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${entry.channel.toUpperCase()} · $stamp', style: kLabelStyle),
          const SizedBox(height: 4),
          Text(entry.message),
        ],
      ),
      isThreeLine: true,
    );
  }
}
