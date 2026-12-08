// Schematic floor map for the Route screen (MAP panel in the mock-up).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';

const double _roomW = 8, _roomH = 6; // meters

class FloorMap extends StatelessWidget {
  const FloorMap({
    super.key,
    required this.building,
    required this.floor,
    this.routeNodeIds = const [],
    this.user,
    this.destinationId,
    this.highlightNodeId,
    this.onTapRoom,
    this.semanticLabel = 'Floor map',
  });

  final Building building;
  final int floor;
  final List<String> routeNodeIds;
  final ({double x, double y, int floor})? user;
  final String? destinationId;
  final String? highlightNodeId;
  final ValueChanged<MapNode>? onTapRoom;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        final tf = _Transform.fit(building, floor, size);
        return Semantics(
          label: semanticLabel,
          image: true,
          child: GestureDetector(
            onTapUp: onTapRoom == null
                ? null
                : (d) {
                    final p = tf.toMap(d.localPosition);
                    for (final n in building.nodes) {
                      if (n.floor != floor || n.type == NodeType.hall) continue;
                      if ((p.dx - n.x).abs() <= _roomW / 2 &&
                          (p.dy - n.y).abs() <= _roomH / 2) {
                        if (n.isDestination) onTapRoom!(n);
                        return;
                      }
                    }
                  },
            child: CustomPaint(
              size: size,
              painter: _FloorPainter(
                building: building,
                floor: floor,
                tf: tf,
                route: routeNodeIds,
                user: user,
                destinationId: destinationId,
                highlightNodeId: highlightNodeId,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Maps building meters to canvas pixels for one floor.
class _Transform {
  final double scale, ox, oy, minX, minY;
  const _Transform(this.scale, this.ox, this.oy, this.minX, this.minY);

  factory _Transform.fit(Building b, int floor, Size size) {
    final nodes = b.nodes.where((n) => n.floor == floor);
    var minX = 0.0, minY = 0.0, maxX = 50.0, maxY = 45.0;
    if (nodes.isNotEmpty) {
      minX = nodes.map((n) => n.x).reduce(math.min) - _roomW;
      maxX = nodes.map((n) => n.x).reduce(math.max) + _roomW;
      minY = nodes.map((n) => n.y).reduce(math.min) - _roomH;
      maxY = nodes.map((n) => n.y).reduce(math.max) + _roomH;
    }
    final w = maxX - minX, h = maxY - minY;
    final scale = math.min(size.width / w, size.height / h);
    final ox = (size.width - w * scale) / 2;
    final oy = (size.height - h * scale) / 2;
    return _Transform(scale, ox, oy, minX, minY);
  }

  Offset toPx(double x, double y) =>
      Offset(ox + (x - minX) * scale, oy + (y - minY) * scale);

  Offset toMap(Offset px) =>
      Offset((px.dx - ox) / scale + minX, (px.dy - oy) / scale + minY);
}

class _FloorPainter extends CustomPainter {
  _FloorPainter({
    required this.building,
    required this.floor,
    required this.tf,
    required this.route,
    required this.user,
    required this.destinationId,
    required this.highlightNodeId,
  });

  final Building building;
  final int floor;
  final _Transform tf;
  final List<String> route;
  final ({double x, double y, int floor})? user;
  final String? destinationId;
  final String? highlightNodeId;

  @override
  void paint(Canvas canvas, Size size) {
    final s = tf.scale;
    canvas.drawRect(Offset.zero & size, Paint()..color = TheiaColors.mapFloor);

    // Grid every 5 m.
    final grid = Paint()
      ..color = TheiaColors.mapGrid
      ..strokeWidth = 1;
    final step = 5 * s;
    if (step > 4) {
      for (var x = tf.ox % step; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      }
      for (var y = tf.oy % step; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
      }
    }

    final onFloor = {
      for (final n in building.nodes)
        if (n.floor == floor) n.id: n,
    };

    // Corridors and doorways.
    final hall = Paint()
      ..color = TheiaColors.mapHall
      ..strokeCap = StrokeCap.round;
    for (final e in building.edges) {
      final a = onFloor[e.a], b = onFloor[e.b];
      if (a == null || b == null || e.vertical) continue;
      final bothHalls = a.type == NodeType.hall && b.type == NodeType.hall;
      hall.strokeWidth = (bothHalls ? 4.0 : (e.narrow ? 1.0 : 1.8)) * s;
      canvas.drawLine(tf.toPx(a.x, a.y), tf.toPx(b.x, b.y), hall);
    }

    // Rooms, elevators, stairs.
    final roomFill = Paint()..color = TheiaColors.mapRoom;
    final roomEdge = Paint()
      ..color = TheiaColors.mapRoomEdge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final n in onFloor.values) {
      if (n.type == NodeType.hall) continue;
      final rect = Rect.fromCenter(
        center: tf.toPx(n.x, n.y),
        width: _roomW * s,
        height: _roomH * s,
      );
      canvas.drawRect(rect, roomFill);
      canvas.drawRect(rect, roomEdge);
      if (n.id == highlightNodeId) {
        canvas.drawRect(
          rect.deflate(1.5),
          Paint()
            ..color = TheiaColors.blue.withValues(alpha: 0.6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
      final label = switch (n.type) {
        NodeType.elevator => 'Elevator',
        NodeType.stairs => 'Stairs',
        _ => n.name.replaceFirst('Room ', ''),
      };
      if (n.type == NodeType.elevator || n.type == NodeType.stairs) {
        _icon(
          canvas,
          n.type == NodeType.elevator
              ? Icons.elevator_outlined
              : Icons.stairs_outlined,
          rect.center.translate(0, -rect.height * 0.12),
          math.min(rect.height * 0.45, 18),
        );
        _text(
          canvas,
          label,
          rect.center.translate(0, rect.height * 0.26),
          rect.width - 4,
          0.75,
        );
      } else {
        _text(canvas, label, rect.center, rect.width - 4, 1);
      }
    }

    // Route: dashed blue line over the segments on this floor.
    if (route.length > 1) {
      final path = Path();
      for (var i = 0; i < route.length - 1; i++) {
        final a = onFloor[route[i]], b = onFloor[route[i + 1]];
        if (a == null || b == null) continue;
        final pa = tf.toPx(a.x, a.y), pb = tf.toPx(b.x, b.y);
        path
          ..moveTo(pa.dx, pa.dy)
          ..lineTo(pb.dx, pb.dy);
      }
      _dashed(
        canvas,
        path,
        Paint()
          ..color = TheiaColors.route
          ..strokeWidth = math.max(3, 0.6 * s)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.butt,
      );
    }

    // Hazards and closures.
    for (final h in building.hazards.where((h) => h.active)) {
      final n = onFloor[h.nodeId];
      if (n == null) continue;
      final c = tf.toPx(n.x, n.y).translate(1.6 * s, -1.6 * s);
      final r = math.max(8.0, 1.3 * s);
      if (h.closure) {
        canvas.drawCircle(c, r, Paint()..color = TheiaColors.closure);
        final x = Paint()
          ..color = Colors.white
          ..strokeWidth = 2.2;
        canvas.drawLine(
          c.translate(-r * .45, -r * .45),
          c.translate(r * .45, r * .45),
          x,
        );
        canvas.drawLine(
          c.translate(r * .45, -r * .45),
          c.translate(-r * .45, r * .45),
          x,
        );
      } else {
        final tri = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + r, c.dy + r * .8)
          ..lineTo(c.dx - r, c.dy + r * .8)
          ..close();
        canvas.drawPath(tri, Paint()..color = TheiaColors.hazard);
        _text(
          canvas,
          '!',
          c.translate(0, r * .15),
          r,
          1.1,
          color: Colors.white,
          bold: true,
        );
      }
    }

    // Destination: black square.
    final dest = destinationId == null ? null : onFloor[destinationId!];
    if (dest != null) {
      final side = math.max(12.0, 1.8 * s);
      canvas.drawRect(
        Rect.fromCenter(
          center: tf.toPx(dest.x, dest.y),
          width: side,
          height: side,
        ),
        Paint()..color = TheiaColors.ink,
      );
    }

    // User: blue dot with white ring.
    final u = user;
    if (u != null && u.floor == floor) {
      final c = tf.toPx(u.x, u.y);
      final r = math.max(7.0, 1.1 * s);
      canvas.drawCircle(
        c,
        r * 2.1,
        Paint()..color = TheiaColors.blue.withValues(alpha: 0.15),
      );
      canvas.drawCircle(c, r + 2.5, Paint()..color = Colors.white);
      canvas.drawCircle(c, r, Paint()..color = TheiaColors.blue);
    }
  }

  void _dashed(Canvas canvas, Path path, Paint paint) {
    const dash = 9.0, gap = 6.0;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        final end = math.min(d + dash, m.length);
        canvas.drawPath(m.extractPath(d, end), paint);
        d = end + gap;
      }
    }
  }

  void _text(
    Canvas canvas,
    String text,
    Offset center,
    double maxWidth,
    double scale, {
    Color color = TheiaColors.ink,
    bool bold = false,
  }) {
    final fontSize = (tf.scale * 1.35 * scale).clamp(7.0, 12.0);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: ui.TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: math.max(10, maxWidth));
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  void _icon(Canvas canvas, IconData icon, Offset center, double size) {
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontSize: size,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          color: TheiaColors.ink,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _FloorPainter old) => true;
}
