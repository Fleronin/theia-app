// Weighted route generation (FR2, NFR3, FS2).
//
// Dijkstra over the building graph. In accessible mode, stairs and narrow
// passages get infinite cost (they are skipped). Closures block a node.
// Ordinary hazards add a small penalty so the route avoids them when an
// alternative of similar length exists.

import 'dart:math' as math;

import '../models/models.dart';

enum RouteKind { accessible, shortest, alternate }

extension RouteKindLabel on RouteKind {
  String get label => switch (this) {
    RouteKind.accessible => 'Accessible route',
    RouteKind.shortest => 'Shortest route',
    RouteKind.alternate => 'Alternate route',
  };
}

class NavStep {
  final int nodeIndex; // index into PlannedRoute.nodeIds where this is spoken
  final String text;
  final CueType cue;
  const NavStep(this.nodeIndex, this.text, this.cue);
}

class PlannedRoute {
  final RouteKind kind;
  final List<String> nodeIds;
  final List<double> cumulative; // distance from start to each node
  final bool usesStairs;
  final bool usesNarrow;
  final List<Hazard> hazards; // hazards located on the route, in order
  final List<NavStep> steps;

  PlannedRoute({
    required this.kind,
    required this.nodeIds,
    required this.cumulative,
    required this.usesStairs,
    required this.usesNarrow,
    required this.hazards,
    required this.steps,
  });

  double get length => cumulative.last;
}

class RoutingService {
  static const double hazardPenalty = 8;

  static String _edgeKey(String a, String b) =>
      a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

  /// Returns the node ids of the cheapest path, or null if unreachable.
  static List<String>? shortestPath(
    Building b,
    String from,
    String to, {
    bool avoidStairs = false,
    bool avoidNarrow = false,
    Set<String> bannedEdges = const {},
    bool ignoreClosures = false,
  }) {
    if (b.node(from) == null || b.node(to) == null) return null;
    final blocked = ignoreClosures
        ? <String>{}
        : (b.hazards
                .where((h) => h.active && h.closure)
                .map((h) => h.nodeId)
                .toSet()
            ..remove(from)
            ..remove(to));
    final penalised = b.hazards
        .where((h) => h.active && !h.closure)
        .map((h) => h.nodeId)
        .toSet();

    final adj = <String, List<MapEdge>>{};
    for (final e in b.edges) {
      adj.putIfAbsent(e.a, () => []).add(e);
      adj.putIfAbsent(e.b, () => []).add(e);
    }

    final dist = <String, double>{from: 0};
    final prev = <String, String>{};
    final done = <String>{};

    while (true) {
      String? u;
      var best = double.infinity;
      dist.forEach((k, v) {
        if (!done.contains(k) && v < best) {
          best = v;
          u = k;
        }
      });
      final cur = u;
      if (cur == null) return null; // nothing left to explore: unreachable
      if (cur == to) break;
      done.add(cur);
      for (final e in adj[cur] ?? const <MapEdge>[]) {
        final v = e.other(cur);
        if (done.contains(v) || blocked.contains(v)) continue;
        if (avoidStairs && e.stairs) continue;
        if (avoidNarrow && e.narrow) continue;
        if (bannedEdges.contains(_edgeKey(e.a, e.b))) continue;
        if (b.node(v) == null) continue;
        var cost = b.edgeLength(e);
        if (penalised.contains(v)) cost += hazardPenalty;
        final nd = best + cost;
        if (nd < (dist[v] ?? double.infinity)) {
          dist[v] = nd;
          prev[v] = cur;
        }
      }
    }

    final path = <String>[to];
    while (path.last != from) {
      path.add(prev[path.last]!);
    }
    return path.reversed.toList();
  }

  /// Up to three distinct routes. When [preferAccessible] is set, the
  /// accessible route is listed first (default per WRS FRI2).
  static List<PlannedRoute> plan(
    Building b,
    String from,
    String to, {
    bool preferAccessible = true,
  }) {
    if (from == to) return [];
    final results = <PlannedRoute>[];
    final seen = <String>{};

    void add(List<String>? path, RouteKind kind) {
      if (path == null || results.length >= 3) return;
      if (!seen.add(path.join('>'))) return;
      results.add(build(b, path, kind));
    }

    final accessible = shortestPath(
      b,
      from,
      to,
      avoidStairs: true,
      avoidNarrow: true,
    );
    final shortest = shortestPath(b, from, to);
    if (preferAccessible) {
      add(accessible, RouteKind.accessible);
      add(shortest, RouteKind.shortest);
    } else {
      add(shortest, RouteKind.shortest);
      add(accessible, RouteKind.accessible);
    }

    // Alternate: ban one edge of the best route at a time and keep the best
    // distinct result.
    if (results.isNotEmpty) {
      final base = results.first.nodeIds;
      final restrict = preferAccessible && accessible != null;
      final candidates = <List<String>>[];
      for (var i = 0; i < base.length - 1; i++) {
        final p = shortestPath(
          b,
          from,
          to,
          avoidStairs: restrict,
          avoidNarrow: restrict,
          bannedEdges: {_edgeKey(base[i], base[i + 1])},
        );
        if (p != null && !seen.contains(p.join('>'))) candidates.add(p);
      }
      candidates.sort((x, y) => _len(b, x).compareTo(_len(b, y)));
      for (final c in candidates) {
        add(c, RouteKind.alternate);
      }
    }
    return results;
  }

  /// Active closures the route would have gone through if they were open,
  /// so the user can be told why the route takes a detour.
  static List<Hazard> closuresAvoided(Building b, String from, String to) {
    final closures = b.hazards.where((h) => h.active && h.closure).toList();
    if (closures.isEmpty) return const [];
    final open = {
      ...?shortestPath(b, from, to, ignoreClosures: true),
      ...?shortestPath(
        b,
        from,
        to,
        avoidStairs: true,
        avoidNarrow: true,
        ignoreClosures: true,
      ),
    };
    return closures
        .where((h) => h.nodeId != from && h.nodeId != to)
        .where((h) => open.contains(h.nodeId))
        .toList();
  }

  static double _len(Building b, List<String> p) {
    var d = 0.0;
    for (var i = 0; i < p.length - 1; i++) {
      d += b.edgeLength(b.edgeBetween(p[i], p[i + 1])!);
    }
    return d;
  }

  static PlannedRoute build(Building b, List<String> path, RouteKind kind) {
    final cum = <double>[0];
    var stairs = false, narrow = false;
    for (var i = 0; i < path.length - 1; i++) {
      final e = b.edgeBetween(path[i], path[i + 1])!;
      stairs |= e.stairs;
      narrow |= e.narrow;
      cum.add(cum.last + b.edgeLength(e));
    }
    return PlannedRoute(
      kind: kind,
      nodeIds: path,
      cumulative: cum,
      usesStairs: stairs,
      usesNarrow: narrow,
      hazards: [
        for (final id in path) ...b.hazardsAt(id).where((h) => !h.closure),
      ],
      steps: instructions(b, path),
    );
  }

  /// Turn-by-turn instructions, one per node on the route.
  static List<NavStep> instructions(Building b, List<String> path) {
    final nodes = path.map((id) => b.node(id)!).toList();
    final steps = <NavStep>[];
    String meters(int i) =>
        '${b.edgeLength(b.edgeBetween(path[i], path[i + 1])!).round()} meters';

    for (var i = 0; i < nodes.length; i++) {
      final n = nodes[i];
      if (i == nodes.length - 1) {
        steps.add(
          NavStep(i, 'You have arrived at ${n.name}.', CueType.arrived),
        );
        break;
      }
      final next = nodes[i + 1];
      final outEdge = b.edgeBetween(n.id, next.id)!;
      if (outEdge.vertical) {
        final how = outEdge.elevator ? 'Take the elevator' : 'Take the stairs';
        final dir = next.floor > n.floor ? 'up' : 'down';
        steps.add(
          NavStep(i, '$how $dir to floor ${next.floor}.', CueType.floorChange),
        );
        continue;
      }
      if (i == 0) {
        steps.add(
          NavStep(
            i,
            'Starting at ${n.name}. Walk ${meters(i)} toward ${next.name}.',
            CueType.start,
          ),
        );
        continue;
      }
      final prev = nodes[i - 1];
      if (b.edgeBetween(prev.id, n.id)!.vertical) {
        steps.add(
          NavStep(
            i,
            'You are on floor ${n.floor}. Exit and walk ${meters(i)} toward ${next.name}.',
            CueType.straight,
          ),
        );
        continue;
      }
      final target = next.type == NodeType.hall
          ? 'toward ${next.name}'
          : 'to ${next.name}';
      switch (_turn(prev, n, next)) {
        case CueType.left:
          steps.add(
            NavStep(
              i,
              'Turn left and walk ${meters(i)} $target.',
              CueType.left,
            ),
          );
        case CueType.right:
          steps.add(
            NavStep(
              i,
              'Turn right and walk ${meters(i)} $target.',
              CueType.right,
            ),
          );
        default:
          steps.add(
            NavStep(
              i,
              'Continue straight ${meters(i)} $target.',
              CueType.straight,
            ),
          );
      }
    }
    return steps;
  }

  /// Cross product of the incoming and outgoing directions. The map uses
  /// screen coordinates (y grows downward), so a positive angle is a right
  /// turn.
  static CueType _turn(MapNode a, MapNode b, MapNode c) {
    final d1x = b.x - a.x, d1y = b.y - a.y;
    final d2x = c.x - b.x, d2y = c.y - b.y;
    final cross = d1x * d2y - d1y * d2x;
    final dot = d1x * d2x + d1y * d2y;
    final angle = math.atan2(cross, dot) * 180 / math.pi;
    if (angle.abs() < 30) return CueType.straight;
    return angle > 0 ? CueType.right : CueType.left;
  }
}
