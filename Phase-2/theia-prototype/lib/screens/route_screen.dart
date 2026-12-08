// ROUTE screen from the WRS mock-up: CURRENT INSTRUCTIONS card, MAP panel,
// Begin Route button and mic button, plus demo controls for the emulator.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/emergency_service.dart';
import '../services/location_service.dart';
import '../services/nav_session.dart';
import '../services/routing_service.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/floor_map.dart';
import 'route_sheets.dart';

class RouteScreen extends StatefulWidget {
  const RouteScreen({super.key});

  @override
  State<RouteScreen> createState() => _RouteScreenState();
}

class _RouteScreenState extends State<RouteScreen> {
  int? _manualFloor; // null = follow the user

  NavSession get _nav => context.read<NavSession>();

  IconData _cueIcon(CueType c) => switch (c) {
    CueType.left => Icons.turn_left,
    CueType.right => Icons.turn_right,
    CueType.floorChange => Icons.elevator_outlined,
    CueType.hazard => Icons.warning_amber_rounded,
    CueType.arrived => Icons.flag,
    CueType.alert => Icons.emergency,
    CueType.start => Icons.directions_walk,
    CueType.straight => Icons.straight,
  };

  // ------------------------------------------------------------- actions

  Future<void> _planAndStart(String destId) async {
    setState(() => _manualFloor = null);
    if (!_nav.setDestination(destId)) {
      if (mounted && _nav.notice != null) showSnack(context, _nav.notice!);
      return;
    }
    await _showOptions();
  }

  Future<void> _showOptions() async {
    final go = await showRouteOptionsSheet(context);
    if (go == true) {
      setState(() => _manualFloor = null);
      _nav.begin();
    }
  }

  Future<void> _onBeginPressed() async {
    switch (_nav.state) {
      case NavState.navigating:
        _nav.cancel();
      case NavState.choosing:
        await _showOptions();
      case NavState.idle:
      case NavState.arrived:
        final loc = context.read<LocationService>();
        final id = await showDestinationSheet(
          context,
          context.read<AppState>().activeBuilding,
          loc.detectedNodeId,
        );
        if (id != null && mounted) await _planAndStart(id);
    }
  }

  Future<void> _onMic() async {
    if (_nav.state == NavState.navigating) _nav.cancel();
    final id = await showVoiceSheet(
      context,
      context.read<AppState>().activeBuilding,
    );
    if (id != null && mounted) await _planAndStart(id);
  }

  Future<void> _teleport() async {
    final b = context.read<AppState>().activeBuilding;
    final id = await showDestinationSheet(context, b, null);
    if (id == null || !mounted) return;
    context.read<LocationService>().teleportTo(b.node(id)!);
    setState(() => _manualFloor = null);
  }

  // ------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final nav = context.watch<NavSession>();
    final loc = context.watch<LocationService>();
    final b = app.activeBuilding;
    final route = nav.route;
    final floors = b.floors;
    final floor = _manualFloor ?? loc.trueFloor;
    final here = loc.detectedNode;
    final navigating = nav.state == NavState.navigating;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _instructionCard(nav),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  Icon(
                    loc.signalLost
                        ? Icons.bluetooth_disabled
                        : Icons.bluetooth_searching,
                    size: 16,
                    color: TheiaColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      here == null
                          ? 'Searching for room signals…'
                          : loc.signalLost
                          ? 'Signal lost · last known: ${here.name}, floor ${here.floor}'
                          : 'Near ${here.name} · Floor ${here.floor} · ${b.name}',
                      style: const TextStyle(
                        color: TheiaColors.muted,
                        fontSize: 13,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            if (nav.proximityWarning != null) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  color: TheiaColors.hazard,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'CAUTION: ${nav.proximityWarning}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: TheiaColors.border),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FloorMap(
                        building: b,
                        floor: floors.contains(floor) ? floor : floors.first,
                        routeNodeIds: route?.nodeIds ?? const [],
                        user: (
                          x: loc.trueX,
                          y: loc.trueY,
                          floor: loc.trueFloor,
                        ),
                        destinationId: nav.destinationId,
                        highlightNodeId: loc.detectedNodeId,
                        onTapRoom: navigating
                            ? null
                            : (n) {
                                if (n.id != loc.detectedNodeId) {
                                  _planAndStart(n.id);
                                }
                              },
                        semanticLabel:
                            'Map of floor $floor. '
                            '${here == null ? '' : 'You are near ${here.name}. '}'
                            '${nav.destination == null ? 'Tap a room to choose a destination.' : 'Destination ${nav.destination!.name}.'}',
                      ),
                    ),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: TheiaColors.border),
                        ),
                        child: const Text('MAP', style: kLabelStyle),
                      ),
                    ),
                    if (floors.length > 1)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Row(
                          children: [
                            for (final f in floors)
                              Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: ChoiceChip(
                                  label: Text('F$f'),
                                  selected: f == floor,
                                  showCheckmark: false,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) => setState(
                                    () => _manualFloor = f == loc.trueFloor
                                        ? null
                                        : f,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            _demoRow(nav),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _onBeginPressed,
                    style: navigating
                        ? FilledButton.styleFrom(
                            backgroundColor: TheiaColors.ink,
                          )
                        : null,
                    child: Text(navigating ? 'End Route' : 'Begin Route'),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 56,
                  height: 56,
                  child: OutlinedButton(
                    onPressed: _onMic,
                    style: OutlinedButton.styleFrom(
                      shape: const CircleBorder(),
                      padding: EdgeInsets.zero,
                      side: const BorderSide(color: TheiaColors.ink),
                      foregroundColor: TheiaColors.ink,
                      minimumSize: const Size(56, 56),
                    ),
                    child: const Icon(
                      Icons.mic,
                      semanticLabel: 'Speak a destination',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _instructionCard(NavSession nav) {
    final route = nav.route;
    IconData icon;
    String title;
    String subtitle;

    switch (nav.state) {
      case NavState.idle:
        icon = Icons.hourglass_bottom;
        title = 'Route not started';
        subtitle = nav.notice ?? 'Press Begin Route to receive directions';
      case NavState.choosing:
        icon = Icons.flag_outlined;
        title = 'Route to ${nav.destination?.name} ready';
        subtitle =
            '${route!.kind.label} · ${route.length.round()} m'
            '${route.hazards.isEmpty ? '' : ' · ${route.hazards.length} hazard(s)'}'
            ' · Press Begin Route';
      case NavState.navigating:
        icon = _cueIcon(nav.currentCue);
        title = nav.currentInstruction ?? 'Starting…';
        final remaining = (route!.length - nav.progress)
            .clamp(0, double.infinity)
            .round();
        subtitle =
            'Step ${nav.reachedIndex + 1} of ${route.nodeIds.length} · '
            '$remaining m remaining';
      case NavState.arrived:
        icon = Icons.flag;
        title = 'You have arrived at ${nav.destination?.name}';
        subtitle = 'Press Begin Route to choose a new destination';
    }

    return BoxedCard(
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('CURRENT INSTRUCTIONS', style: kLabelStyle),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: TheiaColors.blue, size: 26),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (nav.state == NavState.navigating)
                  IconButton(
                    tooltip: 'Repeat instruction',
                    icon: const Icon(Icons.replay),
                    onPressed: nav.repeat,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: TheiaColors.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _demoRow(NavSession nav) {
    final navigating = nav.state == NavState.navigating;
    final small = OutlinedButton.styleFrom(
      minimumSize: const Size(48, 40),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );
    return Row(
      children: [
        const Text('DEMO', style: kLabelStyle),
        const SizedBox(width: 8),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (navigating) ...[
                  OutlinedButton.icon(
                    style: small,
                    onPressed: nav.autoWalk ? null : nav.next,
                    icon: const Icon(Icons.skip_next, size: 18),
                    label: const Text('Next step'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    style: small,
                    onPressed: nav.toggleAuto,
                    icon: Icon(
                      nav.autoWalk ? Icons.pause : Icons.directions_walk,
                      size: 18,
                    ),
                    label: Text(nav.autoWalk ? 'Pause' : 'Auto-walk'),
                  ),
                ] else
                  OutlinedButton.icon(
                    style: small,
                    onPressed: _teleport,
                    icon: const Icon(Icons.my_location, size: 18),
                    label: const Text('Teleport'),
                  ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  style: small.copyWith(
                    foregroundColor: const WidgetStatePropertyAll(
                      TheiaColors.closure,
                    ),
                    side: const WidgetStatePropertyAll(
                      BorderSide(color: TheiaColors.closure),
                    ),
                  ),
                  onPressed: () =>
                      context.read<EmergencyService>().triggerFall(),
                  icon: const Icon(Icons.personal_injury_outlined, size: 18),
                  label: const Text('Simulate fall'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
