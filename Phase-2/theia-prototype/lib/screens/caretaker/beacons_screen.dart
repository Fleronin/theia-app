// Beacon registration (Vision feature 5, success metrics 7-8, business
// objective 5): simulated BLE scan, assign / rename / remove beacons, and
// add "virtual" (non-physical) beacons.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/location_service.dart';
import '../../services/nav_session.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Chooses which building the caretaker is managing (also moves the
/// simulated scanner to that building's entrance).
class CaretakerBuildingPicker extends StatelessWidget {
  const CaretakerBuildingPicker({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: DropdownButtonFormField<String>(
        key: ValueKey('${app.activeBuilding.id}-${app.buildings.length}'),
        initialValue: app.activeBuilding.id,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Building',
          prefixIcon: Icon(Icons.apartment_outlined),
        ),
        items: [
          for (final b in app.buildings)
            DropdownMenuItem(value: b.id, child: Text(b.name)),
        ],
        onChanged: (id) {
          if (id == null) return;
          context.read<NavSession>().cancel();
          app.updateSettings((s) => s.activeBuildingId = id);
          context.read<LocationService>().resetToEntrance();
        },
      ),
    );
  }
}

Future<String?> pickNode(
  BuildContext context,
  Building b,
  String title, {
  bool roomsOnly = false,
  String? initial,
}) {
  final nodes = b.nodes.where((n) => !roomsOnly || n.isDestination).toList()
    ..sort(
      (x, y) => x.floor != y.floor
          ? x.floor.compareTo(y.floor)
          : x.name.compareTo(y.name),
    );
  return showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(title),
      children: [
        SizedBox(
          width: double.maxFinite,
          height: 360,
          child: ListView(
            children: [
              for (final n in nodes)
                ListTile(
                  selected: n.id == initial,
                  title: Text(n.name),
                  subtitle: Text('Floor ${n.floor}'),
                  onTap: () => Navigator.pop(ctx, n.id),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class BeaconsScreen extends StatefulWidget {
  const BeaconsScreen({super.key});

  @override
  State<BeaconsScreen> createState() => _BeaconsScreenState();
}

class _BeaconsScreenState extends State<BeaconsScreen> {
  List<BeaconReading>? _results;
  bool _scanning = false;

  Future<void> _scan() async {
    setState(() => _scanning = true);
    final r = await context.read<LocationService>().scanNearby();
    if (!mounted) return;
    setState(() {
      _results = r;
      _scanning = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final loc = context.watch<LocationService>();
    final b = app.activeBuilding;
    final here = loc.detectedNode;

    // Drop results for beacons that were removed or that belong elsewhere.
    final results = _results
        ?.where((r) => b.beacons.contains(r.beacon))
        .toList();
    final near = results?.where((r) => r.within10Feet).toList() ?? const [];
    final far = results?.where((r) => !r.within10Feet).toList() ?? const [];

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const CaretakerBuildingPicker(),
        ListTile(
          leading: const Icon(Icons.my_location),
          title: const Text('Scan from'),
          subtitle: Text(
            here == null ? 'Unknown' : '${here.name} · floor ${here.floor}',
          ),
          trailing: const Icon(Icons.edit_location_alt_outlined),
          onTap: () async {
            final id = await pickNode(
              context,
              b,
              'Scan from',
              initial: here?.id,
            );
            if (id == null || !context.mounted) return;
            loc.teleportTo(b.node(id)!);
            setState(() => _results = null);
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton.icon(
            onPressed: _scanning ? null : _scan,
            icon: _scanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.bluetooth_searching),
            label: Text(_scanning ? 'Scanning…' : 'Scan for beacons'),
          ),
        ),
        if (results == null) ...[
          SectionLabel('All beacons in ${b.name} (${b.beacons.length})'),
          for (final beacon in b.beacons) _tile(context, b, beacon, null),
        ] else ...[
          SectionLabel('Within 10 ft (${near.length})'),
          if (near.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('No beacons within 10 feet.'),
            ),
          for (final r in near) _tile(context, b, r.beacon, r),
          SectionLabel('Farther away (${far.length})'),
          for (final r in far) _tile(context, b, r.beacon, r),
        ],
        AddButton(
          label: 'Add virtual beacon',
          onPressed: () async {
            final id = await pickNode(
              context,
              b,
              'Place virtual beacon at',
              roomsOnly: true,
            );
            if (id != null) app.addVirtualBeacon(b.id, id);
          },
        ),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    Building b,
    Beacon beacon,
    BeaconReading? r,
  ) {
    final node = beacon.nodeId == null ? null : b.node(beacon.nodeId!);
    final registered = node != null;
    return ListTile(
      leading: Icon(
        beacon.virtual ? Icons.cloud_outlined : Icons.bluetooth,
        color: registered ? TheiaColors.blue : TheiaColors.hazard,
      ),
      title: Text(
        beacon.id,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
      ),
      subtitle: Text(
        '${registered ? '${node.name} · floor ${node.floor}' : 'Unregistered'}'
        '${beacon.virtual ? ' · virtual' : ''}'
        '${r == null ? '' : '\n${r.rssi.round()} dBm · ~${r.estimatedMeters.toStringAsFixed(1)} m'}',
      ),
      isThreeLine: r != null,
      trailing: const Icon(Icons.more_vert),
      onTap: () => _options(context, b, beacon),
    );
  }

  Future<void> _options(BuildContext context, Building b, Beacon beacon) async {
    final app = context.read<AppState>();
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SectionLabel(beacon.id),
            ListTile(
              leading: const Icon(Icons.link),
              title: Text(
                beacon.nodeId == null
                    ? 'Register to a room'
                    : 'Assign to another room',
              ),
              onTap: () => Navigator.pop(ctx, 'assign'),
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Rename'),
              onTap: () => Navigator.pop(ctx, 'rename'),
            ),
            if (beacon.nodeId != null)
              ListTile(
                leading: const Icon(Icons.link_off),
                title: const Text('Unregister'),
                onTap: () => Navigator.pop(ctx, 'unregister'),
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remove'),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'assign':
        final id = await pickNode(
          context,
          b,
          'Assign ${beacon.id} to',
          initial: beacon.nodeId,
        );
        if (id != null) app.assignBeacon(b.id, beacon.id, id);
      case 'rename':
        final label = await textPrompt(
          context,
          'Beacon label',
          initial: beacon.label,
        );
        if (label != null && label.isNotEmpty) {
          app.renameBeacon(b.id, beacon.id, label);
        }
      case 'unregister':
        app.assignBeacon(b.id, beacon.id, null);
      case 'remove':
        if (await confirmDialog(
          context,
          'Remove beacon',
          'Remove ${beacon.id}?',
        )) {
          app.removeBeacon(b.id, beacon.id);
        }
    }
  }
}
