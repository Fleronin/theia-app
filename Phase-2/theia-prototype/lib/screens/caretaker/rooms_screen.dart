// ROOMS screen from the WRS mock-up: rooms grouped per building
// (expandable), each with trash / gear, and "+ Add" per building.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class RoomsScreen extends StatelessWidget {
  const RoomsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return ListView(
      children: [
        for (final b in app.buildings)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              key: PageStorageKey(b.id),
              initiallyExpanded: b == app.buildings.first,
              title: Text(
                b.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              shape: const Border(
                bottom: BorderSide(color: TheiaColors.divider),
              ),
              collapsedShape: const Border(
                bottom: BorderSide(color: TheiaColors.divider),
              ),
              children: [
                for (final r in b.rooms) ...[
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 32, right: 8),
                    title: Text(r.name),
                    subtitle: Text(
                      'Floor ${r.floor} · off ${_hallOf(b, r)?.name ?? 'no hallway'}'
                      '${r.aliases.isEmpty ? '' : '\n“${r.aliases.join('”, “')}”'}',
                      style: const TextStyle(
                        color: TheiaColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    isThreeLine: r.aliases.isNotEmpty,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Delete ${r.name}',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirmDialog(
                              context,
                              'Delete room',
                              'Delete ${r.name} from ${b.name}?',
                            )) {
                              app.deleteRoom(b.id, r.id);
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'Edit ${r.name}',
                          icon: const Icon(Icons.settings),
                          onPressed: () => _edit(context, b, r),
                        ),
                      ],
                    ),
                  ),
                  const Divider(indent: 32, endIndent: 16),
                ],
                AddButton(onPressed: () => _edit(context, b, null)),
              ],
            ),
          ),
      ],
    );
  }

  static MapNode? _hallOf(Building b, MapNode room) {
    for (final e in b.edges) {
      if (!e.connects(room.id)) continue;
      final other = b.node(e.other(room.id));
      if (other?.type == NodeType.hall) return other;
    }
    return null;
  }

  Future<void> _edit(BuildContext context, Building b, MapNode? room) async {
    final app = context.read<AppState>();
    final halls = b.nodes.where((n) => n.type == NodeType.hall).toList()
      ..sort(
        (x, y) => x.floor != y.floor
            ? x.floor.compareTo(y.floor)
            : x.name.compareTo(y.name),
      );
    if (halls.isEmpty) {
      showSnack(context, 'This building has no hallways to connect a room to.');
      return;
    }
    final name = TextEditingController(text: room?.name ?? '');
    final aliases = TextEditingController(text: room?.aliases.join(', ') ?? '');
    var hallId = (room == null ? null : _hallOf(b, room)?.id) ?? halls.first.id;
    String? error;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            room == null ? 'Add room to ${b.name}' : 'Edit ${room.name}',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: room == null,
                  decoration: const InputDecoration(labelText: 'Room name'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: hallId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Opens onto hallway',
                  ),
                  items: [
                    for (final h in halls)
                      DropdownMenuItem(
                        value: h.id,
                        child: Text('${h.name} (floor ${h.floor})'),
                      ),
                  ],
                  onChanged: (v) => setState(() => hallId = v ?? hallId),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: aliases,
                  decoration: const InputDecoration(
                    labelText: 'Spoken aliases',
                    helperText: 'Comma separated, e.g. computer lab, comp lab',
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      error!,
                      style: const TextStyle(color: TheiaColors.closure),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (name.text.trim().isEmpty) {
                  setState(() => error = 'Enter a room name.');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;

    final aliasList = aliases.text
        .split(',')
        .map((a) => a.trim().toLowerCase())
        .where((a) => a.isNotEmpty)
        .toList();
    if (room == null) {
      app.addRoom(b.id, name.text.trim(), hallId, aliases: aliasList);
    } else {
      final currentHall = _hallOf(b, room)?.id;
      app.updateRoom(
        b.id,
        room.id,
        name: name.text.trim(),
        aliases: aliasList,
        hallId: hallId == currentHall ? null : hallId,
      );
    }
  }
}
