// Caretaker side of WRS FR5: edits to the user's contacts and preferences
// become suggestions that the user must approve.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../contacts_screen.dart';
import '../settings_screen.dart' show kPatternNames;

class UserUpdatesScreen extends StatefulWidget {
  const UserUpdatesScreen({super.key});

  @override
  State<UserUpdatesScreen> createState() => _UserUpdatesScreenState();
}

class _UserUpdatesScreenState extends State<UserUpdatesScreen> {
  late int _buttonSize;
  late double _speechRate;
  late Map<CueType, String> _vibration;

  @override
  void initState() {
    super.initState();
    _resetDraft();
  }

  void _resetDraft() {
    final s = context.read<AppState>().primaryUser.settings;
    _buttonSize = s.buttonSize;
    _speechRate = s.speechRate;
    _vibration = Map.of(s.vibration);
  }

  void _sendPreferences() {
    final app = context.read<AppState>();
    final s = app.primaryUser.settings;
    var n = 0;
    if (_buttonSize != s.buttonSize) {
      app.proposeChange(
        ChangeKind.buttonSize,
        'Change button size to ${kButtonSizeNames[_buttonSize]}',
        {'value': _buttonSize},
      );
      n++;
    }
    if ((_speechRate - s.speechRate).abs() > 0.001) {
      app.proposeChange(
        ChangeKind.speechRate,
        'Change speech rate to ${_speechRate.toStringAsFixed(1)}',
        {'value': _speechRate},
      );
      n++;
    }
    for (final cue in CueType.values) {
      if (_vibration[cue] != s.vibration[cue]) {
        app.proposeChange(
          ChangeKind.vibration,
          'Change "${cue.label}" vibration to ${_vibration[cue]}',
          {'cue': cue.name, 'pattern': _vibration[cue]},
        );
        n++;
      }
    }
    showSnack(
      context,
      n == 0
          ? 'Nothing changed.'
          : 'Sent $n suggestion${n == 1 ? '' : 's'} for approval.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.primaryUser;
    final pending = app.pendingForPrimary;
    final first = user.displayName.split(' ').first;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          padding: const EdgeInsets.all(12),
          color: TheiaColors.blueSoft,
          child: Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: TheiaColors.blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Changes are sent to ${user.displayName} for approval. '
                  'They apply only after $first approves them.',
                ),
              ),
            ],
          ),
        ),

        SectionLabel('Awaiting approval (${pending.length})'),
        if (pending.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('No pending suggestions.'),
          ),
        for (final p in pending)
          ListTile(
            leading: const Icon(Icons.schedule),
            title: Text(p.description),
            trailing: TextButton(
              onPressed: () => app.declineChange(p.id),
              child: const Text('Withdraw'),
            ),
          ),

        ContactsList(
          embedded: true,
          header: const SectionLabel('Contacts'),
          contacts: user.contacts,
          onAdd: () async {
            final c = await showContactEditor(context, null, app.newId('c-'));
            if (c != null) {
              app.proposeChange(
                ChangeKind.addContact,
                'Add contact: ${c.name}, ${c.phone}',
                {'contact': c.toJson()},
              );
            }
          },
          onEdit: (c) async {
            final e = await showContactEditor(context, c.copy(), c.id);
            if (e != null) {
              app.proposeChange(
                ChangeKind.editContact,
                'Update contact: ${e.name}, ${e.phone}${e.primary ? ' (primary)' : ''}',
                {'contact': e.toJson()},
              );
            }
          },
          onDelete: (c) {
            app.proposeChange(
              ChangeKind.removeContact,
              'Remove contact: ${c.name}',
              {'id': c.id},
            );
          },
        ),

        const SectionLabel('Preferences'),
        ArrowSelector(
          label: 'Button size',
          values: kButtonSizeNames,
          index: _buttonSize,
          onChanged: (i) => setState(() => _buttonSize = i),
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
                  value: _speechRate.clamp(0.2, 0.8),
                  label: _speechRate.toStringAsFixed(1),
                  onChanged: (v) => setState(() => _speechRate = v),
                ),
              ),
            ],
          ),
        ),
        for (final cue in CueType.values)
          ArrowSelector(
            label: cue.label,
            values: kPatternNames,
            index: kPatternNames.indexOf(_vibration[cue] ?? '1 short'),
            onChanged: (i) =>
                setState(() => _vibration[cue] = kPatternNames[i]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(_resetDraft),
                  child: const Text('Reset'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _sendPreferences,
                  child: const Text('Send suggestions'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
