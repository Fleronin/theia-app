// Hazard and closure updates (Vision features 4 and 8). Closures block a
// location for routing; hazards are announced before and during routes.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import 'beacons_screen.dart' show CaretakerBuildingPicker, pickNode;

class HazardsScreen extends StatelessWidget {
  const HazardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final b = app.activeBuilding;
    final closures = b.hazards.where((h) => h.closure).toList();
    final hazards = b.hazards.where((h) => !h.closure).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const CaretakerBuildingPicker(),
        SectionLabel('Closures (${closures.length})'),
        if (closures.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text('No closures. Routes can use every hallway.'),
          ),
        for (final h in closures) _HazardTile(building: b, hazard: h),
        SectionLabel('Hazards (${hazards.length})'),
        if (hazards.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text('No hazards reported.'),
          ),
        for (final h in hazards) _HazardTile(building: b, hazard: h),
        AddButton(onPressed: () => editHazard(context, b, null)),
      ],
    );
  }
}

class _HazardTile extends StatelessWidget {
  const _HazardTile({required this.building, required this.hazard});
  final Building building;
  final Hazard hazard;

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final n = building.node(hazard.nodeId);
    final color = !hazard.active
        ? TheiaColors.muted
        : hazard.closure
        ? TheiaColors.closure
        : TheiaColors.hazard;
    return Column(
      children: [
        ListTile(
          leading: Icon(
            hazard.closure ? Icons.block : Icons.warning_amber_rounded,
            color: color,
          ),
          title: Text(
            hazard.description,
            style: TextStyle(
              decoration: hazard.active ? null : TextDecoration.lineThrough,
            ),
          ),
          subtitle: Text(
            'Near ${n?.name ?? 'unknown'} · floor ${n?.floor ?? '?'}'
            '${hazard.active ? '' : ' · inactive'}',
            style: const TextStyle(fontSize: 12, color: TheiaColors.muted),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(
                value: hazard.active,
                onChanged: (v) =>
                    app.updateHazard(building.id, hazard.id, active: v),
              ),
              IconButton(
                tooltip: 'Delete ${hazard.description}',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await confirmDialog(
                    context,
                    'Delete',
                    'Remove "${hazard.description}"?',
                  )) {
                    app.removeHazard(building.id, hazard.id);
                  }
                },
              ),
              IconButton(
                tooltip: 'Edit ${hazard.description}',
                icon: const Icon(Icons.settings),
                onPressed: () => editHazard(context, building, hazard),
              ),
            ],
          ),
        ),
        const Divider(indent: 16, endIndent: 16),
      ],
    );
  }
}

Future<void> editHazard(
  BuildContext context,
  Building b,
  Hazard? existing,
) async {
  final app = context.read<AppState>();
  final desc = TextEditingController(text: existing?.description ?? '');
  var nodeId = existing?.nodeId;
  var closure = existing?.closure ?? false;
  String? error;

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(existing == null ? 'Report hazard or closure' : 'Edit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.warning_amber_rounded),
                    label: Text('Hazard'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.block),
                    label: Text('Closure'),
                  ),
                ],
                selected: {closure},
                onSelectionChanged: (s) => setState(() => closure = s.first),
              ),
              const SizedBox(height: 6),
              Text(
                closure
                    ? 'Routes will avoid this location entirely.'
                    : 'Users are warned before the route and within 3 m.',
                style: const TextStyle(fontSize: 12, color: TheiaColors.muted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: desc,
                autofocus: existing == null,
                decoration: InputDecoration(
                  labelText: 'Description',
                  hintText: closure
                      ? 'e.g. Hallway closed for construction'
                      : 'e.g. Wet floor',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final id = await pickNode(
                    ctx,
                    b,
                    'Location',
                    initial: nodeId,
                  );
                  if (id != null) setState(() => nodeId = id);
                },
                icon: const Icon(Icons.place_outlined),
                label: Text(
                  nodeId == null
                      ? 'Choose location'
                      : '${b.node(nodeId!)?.name} (floor ${b.node(nodeId!)?.floor})',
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
              if (desc.text.trim().isEmpty || nodeId == null) {
                setState(
                  () => error = 'Enter a description and choose a location.',
                );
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
  if (existing == null) {
    app.addHazard(b.id, desc.text.trim(), nodeId!, closure: closure);
  } else {
    app.updateHazard(
      b.id,
      existing.id,
      description: desc.text.trim(),
      nodeId: nodeId,
      closure: closure,
    );
  }
}
