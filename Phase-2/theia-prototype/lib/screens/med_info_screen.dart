// MED INFO screen from the WRS mock-up. Stored AES-256 encrypted (NFR1),
// with a HIPAA disclaimer before the first save (Vision 1.7 assumption).

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class MedInfoScreen extends StatefulWidget {
  const MedInfoScreen({super.key});

  @override
  State<MedInfoScreen> createState() => _MedInfoScreenState();
}

class _MedInfoScreenState extends State<MedInfoScreen> {
  bool _editing = false;
  bool _showCipher = false;
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<bool> _disclaimer() async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.privacy_tip_outlined, size: 36),
        title: const Text('Medical information notice'),
        content: const Text(
          'THEIA is a prototype and is NOT certified as a HIPAA compliant medical '
          'service.\n\n'
          'Your medical information is encrypted on this device with AES-256 and is '
          'only shared with emergency services and your emergency contacts when a '
          'fall alert is sent.\n\n'
          'Do not enter information you are not comfortable storing in a prototype.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('I understand'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _save() async {
    final app = context.read<AppState>();
    final user = app.current!;
    if (!user.medDisclaimerAccepted) {
      if (!await _disclaimer()) return;
      app.acceptMedDisclaimer(user);
    }
    app.setMedInfo(user, _ctrl.text.trim());
    if (!mounted) return;
    setState(() => _editing = false);
    showSnack(context, 'Medical information saved (encrypted).');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.current!;
    final text = app.medInfoOf(user);

    return ListView(
      children: [
        SectionLabel(
          'Description',
          trailing: _editing
              ? null
              : IconButton(
                  tooltip: 'Edit medical information',
                  icon: const Icon(Icons.edit),
                  onPressed: () {
                    _ctrl.text = text;
                    setState(() => _editing = true);
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _editing
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _ctrl,
                      autofocus: true,
                      minLines: 6,
                      maxLines: 12,
                      decoration: const InputDecoration(
                        hintText: 'Conditions, medications, allergies, notes for responders',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _editing = false),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: _save,
                            child: const Text('Save'),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 140),
                  child: BoxedCard(
                    child: Text(
                      text.isEmpty ? 'No medical information recorded.' : text,
                      style: const TextStyle(fontSize: 15, height: 1.4),
                    ),
                  ),
                ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            'This record can be edited but not deleted.',
            style: TextStyle(color: TheiaColors.muted, fontSize: 12),
          ),
        ),
        const SizedBox(height: 20),
        const Divider(indent: 16, endIndent: 16),
        ListTile(
          leading: const Icon(Icons.lock_outline),
          title: const Text('Encrypted on this device (AES-256)'),
          subtitle: const Text(
            'Shared only with responders and your contacts during a fall alert.',
          ),
        ),
        SwitchListTile(
          title: const Text('Show stored value'),
          subtitle: const Text('What is actually saved on the device'),
          value: _showCipher,
          onChanged: (v) => setState(() => _showCipher = v),
        ),
        if (_showCipher)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: SelectableText(
              app.medInfoCipherOf(user),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: TheiaColors.muted,
              ),
            ),
          ),
      ],
    );
  }
}
