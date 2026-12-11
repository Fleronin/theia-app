// One navigation trip, from picking a destination to arriving.
// Connects routing, feedback (speech + vibration) and simulated location.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'feedback_service.dart';
import 'location_service.dart';
import 'routing_service.dart';

enum NavState { idle, choosing, navigating, arrived }

class NavSession extends ChangeNotifier {
  NavSession(this._app, this._feedback, this._location) {
    _location.addListener(_onLocation);
  }

  final AppState _app;
  final FeedbackService _feedback;
  final LocationService _location;

  static const double proximityMeters = 3;

  NavState state = NavState.idle;
  String? destinationId;
  List<PlannedRoute> options = [];
  int selected = 0;
  String? notice; // e.g. "No accessible route found"
  List<Hazard> avoidedClosures = []; // closures the route detours around

  double progress = 0; // meters travelled along the route
  int _reached = -1; // last node index reached
  String? currentInstruction;
  CueType currentCue = CueType.start;
  String? proximityWarning;
  final Set<int> _warnedHazardNodes = {};
  int? _lastFloor;
  bool _nearAnnounced = false;

  bool autoWalk = false;
  Timer? _timer;

  Building get building => _app.activeBuilding;
  PlannedRoute? get route => options.isEmpty ? null : options[selected];
  MapNode? get destination =>
      destinationId == null ? null : building.node(destinationId!);
  int get reachedIndex => _reached;

  @override
  void dispose() {
    _timer?.cancel();
    _location.removeListener(_onLocation);
    super.dispose();
  }

  String _startNodeId() {
    final detected = _location.detectedNodeId;
    if (detected != null && building.node(detected) != null) return detected;
    return building.rooms.isNotEmpty
        ? building.rooms.first.id
        : building.nodes.first.id;
  }

  // ------------------------------------------------------------ planning

  /// Plans routes to [nodeId]. Returns false when no route exists.
  bool setDestination(String nodeId) {
    _stopTimer();
    final dest = building.node(nodeId);
    if (dest == null) return false;
    final from = _startNodeId();
    notice = null;
    avoidedClosures = [];

    if (from == nodeId) {
      _feedback.say('You are already at ${dest.name}.');
      return false;
    }

    var plans = RoutingService.plan(
      building,
      from,
      nodeId,
      preferAccessible: _app.settings.preferAccessible,
    );
    if (plans.isEmpty) {
      // Retry once without accessibility preference (Vision risk mitigation).
      plans = RoutingService.plan(
        building,
        from,
        nodeId,
        preferAccessible: false,
      );
    }
    if (plans.isEmpty) {
      state = NavState.idle;
      options = [];
      destinationId = null;
      notice =
          'No route could be generated to ${dest.name}. '
          'The area may be closed.';
      _feedback.cue(CueType.hazard);
      _feedback.say(notice!);
      notifyListeners();
      return false;
    }

    destinationId = nodeId;
    options = plans;
    selected = 0;
    state = NavState.choosing;
    _resetProgress();
    if (_app.settings.preferAccessible &&
        !plans.any((p) => p.kind == RouteKind.accessible)) {
      notice = 'No step-free route is available. This route uses stairs or a narrow passage.';
    }
    avoidedClosures = RoutingService.closuresAvoided(building, from, nodeId);
    if (avoidedClosures.isNotEmpty) {
      final closed = _closureText();
      notice = notice == null ? closed : '$closed $notice';
    }
    final r = route!;
    _feedback.say(
      '${plans.length} route${plans.length == 1 ? '' : 's'} found to '
      '${dest.name}. ${r.kind.label}, ${r.length.round()} meters'
      '${r.hazards.isEmpty ? '' : ', ${r.hazards.length} hazard${r.hazards.length == 1 ? '' : 's'}'}.'
      '${notice == null ? '' : ' $notice'}',
    );
    notifyListeners();
    return true;
  }

  String _closureText() {
    final list = avoidedClosures
        .map(
          (h) =>
              '${h.description} at ${building.node(h.nodeId)?.name ?? 'the usual route'}',
        )
        .join('; ');
    return 'Taking an alternate route due to closure: $list.';
  }

  void selectRoute(int i) {
    if (i < 0 || i >= options.length) return;
    selected = i;
    final r = route!;
    _feedback.say('${r.kind.label} selected, ${r.length.round()} meters.');
    notifyListeners();
  }

  // ---------------------------------------------------------- navigating

  void _resetProgress() {
    progress = 0;
    _reached = -1;
    _warnedHazardNodes.clear();
    proximityWarning = null;
    currentInstruction = null;
    _nearAnnounced = false;
    _lastFloor = null;
  }

  void begin() {
    final r = route;
    if (r == null) return;
    _resetProgress();
    state = NavState.navigating;
    final start = building.node(r.nodeIds.first)!;
    _lastFloor = start.floor;
    _location.setTruePosition(start.x, start.y, start.floor);

    // Remind the user why the route detours (closure updates).
    if (avoidedClosures.isNotEmpty) {
      _feedback.cue(CueType.hazard);
      _feedback.say(_closureText());
    }

    // FR3 part 1: announce every hazard on the route before starting.
    if (r.hazards.isNotEmpty) {
      final list = r.hazards
          .map(
            (h) =>
                '${h.description} near ${building.node(h.nodeId)?.name ?? 'the route'}',
          )
          .join('; ');
      _feedback.cue(CueType.hazard);
      _feedback.say(
        'Caution. This route has ${r.hazards.length} known '
        'hazard${r.hazards.length == 1 ? '' : 's'}: $list.',
      );
    }
    _onProgress();
    notifyListeners();
  }

  /// Jump to the next node on the route.
  void next() {
    final r = route;
    if (r == null || state != NavState.navigating) return;
    final target = (_reached + 1).clamp(0, r.nodeIds.length - 1);
    progress = r.cumulative[target];
    _onProgress();
  }

  void toggleAuto() {
    if (state != NavState.navigating) return;
    autoWalk = !autoWalk;
    if (autoWalk) {
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
        final r = route;
        if (r == null) return _stopTimer();
        progress = (progress + _app.settings.walkSpeed).clamp(0, r.length);
        _onProgress();
      });
    } else {
      _timer?.cancel();
    }
    notifyListeners();
  }

  void pauseAuto() {
    if (autoWalk) toggleAuto();
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    autoWalk = false;
  }

  void repeat() {
    if (currentInstruction != null) {
      _feedback.instruct(currentInstruction!, currentCue);
    }
  }

  void cancel() {
    _stopTimer();
    state = NavState.idle;
    options = [];
    destinationId = null;
    notice = null;
    avoidedClosures = [];
    _resetProgress();
    _feedback.stopSpeech();
    notifyListeners();
  }

  /// Current simulated position along the route.
  ({double x, double y, int floor}) _positionAt(double p) {
    final r = route!;
    final ids = r.nodeIds;
    for (var i = 0; i < ids.length - 1; i++) {
      if (p < r.cumulative[i + 1] - 1e-6) {
        final a = building.node(ids[i])!, b = building.node(ids[i + 1])!;
        final seg = r.cumulative[i + 1] - r.cumulative[i];
        final t = seg <= 0 ? 1.0 : (p - r.cumulative[i]) / seg;
        if (building.edgeBetween(a.id, b.id)!.vertical) {
          return (x: a.x, y: a.y, floor: a.floor);
        }
        return (
          x: a.x + (b.x - a.x) * t,
          y: a.y + (b.y - a.y) * t,
          floor: a.floor,
        );
      }
    }
    final last = building.node(ids.last)!;
    return (x: last.x, y: last.y, floor: last.floor);
  }

  void _onProgress() {
    final r = route;
    if (r == null) return;

    final pos = _positionAt(progress);
    _location.setTruePosition(pos.x, pos.y, pos.floor);

    // FR3 part 2: proximity warning within ~3 m of a hazard ahead.
    for (var i = 0; i < r.nodeIds.length; i++) {
      final hz = building
          .hazardsAt(r.nodeIds[i])
          .where((h) => !h.closure)
          .toList();
      if (hz.isEmpty || _warnedHazardNodes.contains(i)) continue;
      final ahead = r.cumulative[i] - progress;
      if (ahead >= -0.5 && ahead <= proximityMeters) {
        _warnedHazardNodes.add(i);
        final desc = hz.map((h) => h.description).join(' and ');
        proximityWarning =
            '$desc ${ahead <= 0.5 ? 'here' : '${ahead.round()} m ahead'}';
        _feedback.cue(CueType.hazard);
        _feedback.say(
          'Caution: $desc, ${ahead <= 0.5 ? 'right here' : '${ahead.round()} meters ahead'}.',
        );
      }
    }
    // Clear the banner once past the hazard.
    if (proximityWarning != null &&
        _warnedHazardNodes.every((i) => progress > r.cumulative[i] + 2)) {
      proximityWarning = null;
    }

    // Speak the instruction for each node reached.
    var reached = _reached;
    for (var i = _reached + 1; i < r.nodeIds.length; i++) {
      if (r.cumulative[i] <= progress + 1e-6) reached = i;
    }
    if (reached > _reached) {
      _reached = reached;
      final step = r.steps.firstWhere(
        (s) => s.nodeIndex == reached,
        orElse: () => r.steps.last,
      );
      currentInstruction = step.text;
      currentCue = step.cue;
      _feedback.instruct(step.text, step.cue);
      if (reached == r.nodeIds.length - 1) {
        _stopTimer();
        state = NavState.arrived;
      }
    }
    notifyListeners();
  }

  /// FR4: milestones are driven by the beacon-detected location.
  void _onLocation() {
    if (state != NavState.navigating) return;
    final r = route;
    final node = _location.detectedNode;
    if (r == null || node == null) return;
    final announce = _app.settings.milestoneAlerts;

    if (_lastFloor != null && node.floor != _lastFloor) {
      _lastFloor = node.floor;
      if (announce) {
        _feedback.cue(CueType.floorChange);
        _feedback.say('Location update: you are now on floor ${node.floor}.');
      }
    }

    final idx = r.nodeIds.indexOf(node.id);
    final last = r.nodeIds.length - 1;
    if (!_nearAnnounced && idx >= 0 && idx < last && last - idx <= 2) {
      _nearAnnounced = true;
      if (announce) {
        _feedback.say(
          'You are within two rooms of ${destination?.name ?? 'your destination'}.',
        );
      }
    }
  }
}
