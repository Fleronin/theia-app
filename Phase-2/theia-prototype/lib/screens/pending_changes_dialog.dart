// User approval of caretaker / admin changes (WRS FR5 / FRI5 option 3).

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/feedback_service.dart';
import '../state/app_state.dart';
import '../theme.dart';

Future<void> showPendingChangesDialog(BuildContext context) async {
  final app = context.read<AppState>();
  final n = app.pendingForCurrent.length;
  if (n == 0) return;
  context.read<FeedbackService>().say(
    'Your caretaker suggested $n change${n == 1 ? '' : 's'} to your settings. '
    'Please approve or decline ${n == 1 ? 'it' : 'each one'}.',
  );
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _PendingDialog(),
  );
}

class _PendingDialog extends StatelessWidget {
  const _PendingDialog();

  IconData _icon(ChangeKind k) => switch (k) {
    ChangeKind.addContact => Icons.person_add_alt,
    ChangeKind.editContact => Icons.edit,
    ChangeKind.removeContact => Icons.person_remove_outlined,
    ChangeKind.buttonSize => Icons.format_size,
    ChangeKind.vibration => Icons.vibration,
    ChangeKind.speechRate => Icons.record_voice_over_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = app.pendingForCurrent;

    void decide(String id, bool approve) {
      approve ? app.approveChange(id) : app.declineChange(id);
      if (app.pendingForCurrent.isEmpty) Navigator.pop(context);
    }

    return AlertDialog(
      title: const Text('Suggested changes'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            const Text(
              'Changes are only applied if you approve them.',
              style: TextStyle(color: TheiaColors.muted),
            ),
            const SizedBox(height: 8),
            for (final p in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: TheiaColors.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 8, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(_icon(p.kind), size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                p.description,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'FROM ${p.fromUser.toUpperCase()}',
                          style: kLabelStyle,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: TheiaColors.closure,
                              ),
                              onPressed: () => decide(p.id, false),
                              child: const Text('Decline'),
                            ),
                            TextButton(
                              onPressed: () => decide(p.id, true),
                              child: const Text('Approve'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Decide later'),
        ),
        FilledButton(
          onPressed: () {
            for (final p in [...items]) {
              app.approveChange(p.id);
            }
            Navigator.pop(context);
          },
          child: const Text('Approve all'),
        ),
      ],
    );
  }
}
