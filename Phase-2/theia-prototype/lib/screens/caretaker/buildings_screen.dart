// BUILDINGS screen from the WRS mock-up: list with trash / gear and + Add.
// "Add" simulates uploading a building plan; the gear can roll back to the
// previous saved version.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class BuildingsScreen extends StatelessWidget {
  const BuildingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return ListView(
      children: [
        const SizedBox(height: 8),
        for (final b in app.buildings) ...[
          ListTile(
            leading: const Icon(Icons.apartment_outlined),
            title: Text(b.name),
            subtitle: Text(
              '${b.floors.length} floor${b.floors.length == 1 ? '' : 's'} · '
              '${b.rooms.length} rooms'
              '${app.primaryUser.settings.activeBuildingId == b.id ? ' · Dana is here' : ''}',
              style: const TextStyle(color: TheiaColors.muted, fontSize: 13),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Delete ${b.name}',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(context, b),
                ),
                IconButton(
                  tooltip: '${b.name} settings',
                  icon: const Icon(Icons.settings),
                  onPressed: () => _options(context, b),
                ),
              ],
            ),
          ),
          const Divider(indent: 16, endIndent: 16),
        ],
        AddButton(onPressed: () => _add(context)),
      ],
    );
  }

  Future<void> _delete(BuildContext context, Building b) async {
    final app = context.read<AppState>();
    if (!await confirmDialog(
      context,
      'Delete building',
      'Delete ${b.name} and all of its rooms, beacons and hazards?',
    )) {
      return;
    }
    if (!app.deleteBuilding(b.id) && context.mounted) {
      showSnack(context, 'At least one building must remain.');
    }
  }

  Future<void> _add(BuildContext context) async {
    final app = context.read<AppState>();
    final name = TextEditingController();
    String? source; // null = blank template
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Upload building plan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Building name'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: source,
                decoration: const InputDecoration(labelText: 'Plan source'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Blank one-floor template'),
                  ),
                  for (final b in app.buildings)
                    DropdownMenuItem(
                      value: b.id,
                      child: Text('Copy of ${b.name}'),
                    ),
                ],
                onChanged: (v) => setState(() => source = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (name.text.trim().isNotEmpty) Navigator.pop(ctx, true);
              },
              child: const Text('Upload'),
            ),
          ],
        ),
      ),
    );
    if (created == true) {
      app.addBuilding(name.text.trim(), copyFrom: source);
      if (context.mounted) showSnack(context, 'Building plan uploaded.');
    }
  }

  Future<void> _options(BuildContext context, Building b) async {
    final app = context.read<AppState>();
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SectionLabel(b.name),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Rename'),
              onTap: () => Navigator.pop(ctx, 'rename'),
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Restore previous version'),
              subtitle: Text(
                app.hasHistory(b.id)
                    ? 'Undo the most recent plan change'
                    : 'No earlier version saved',
              ),
              enabled: app.hasHistory(b.id),
              onTap: () => Navigator.pop(ctx, 'restore'),
            ),
            ListTile(
              leading: const Icon(Icons.person_pin_circle_outlined),
              title: Text(
                'Set as ${app.primaryUser.displayName.split(' ').first}\'s current building',
              ),
              onTap: () => Navigator.pop(ctx, 'active'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'rename':
        final name = await textPrompt(
          context,
          'Rename building',
          initial: b.name,
        );
        if (name != null && name.isNotEmpty) app.renameBuilding(b.id, name);
      case 'restore':
        if (await confirmDialog(
          context,
          'Restore previous version',
          'Replace the current plan of ${b.name} with the previous saved version?',
          confirm: 'Restore',
        )) {
          app.restorePrevious(b.id);
          if (context.mounted) showSnack(context, 'Previous version restored.');
        }
      case 'active':
        app.setUserBuilding(b.id);
        showSnack(context, 'Current building updated.');
    }
  }
}
