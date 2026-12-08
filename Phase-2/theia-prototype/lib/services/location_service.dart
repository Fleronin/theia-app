// Simulated beacon positioning (Vision feature 6, WRS FR4 / NFR5 / FS4).
//
// The service knows the simulated user's true position and turns it into
// noisy RSSI readings for each registered beacon. The filtered readings,
// not the true position, decide the detected room, the same way a real
// BLE scan would.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/models.dart';

class BeaconReading {
  final Beacon beacon;
  final double rssi;
  const BeaconReading(this.beacon, this.rssi);

  /// Log-distance path-loss estimate (1 m reference = -45 dBm).
  double get estimatedMeters => math.pow(10, (-45 - rssi) / 20).toDouble();
  bool get within10Feet => estimatedMeters <= 3.05;
}

class LocationService extends ChangeNotifier {
  LocationService(this._building);

  final Building Function() _building;
  final _rand = math.Random();
  final Map<String, List<double>> _history = {}; // beaconId -> last readings
  Timer? _timer;

  static const double _minUsableRssi = -90;
  static const double _floorPenaltyDb = 25;

  // True simulated position (what the user is actually doing).
  double trueX = 0, trueY = 0;
  int trueFloor = 1;

  // What the app believes, derived only from beacon readings.
  String? detectedNodeId;
  bool signalLost = false;
  List<BeaconReading> lastReadings = [];

  void start() {
    resetToEntrance();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _scan());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Start at the entrance (or the first room) of the active building.
  void resetToEntrance() {
    final b = _building();
    MapNode? start;
    for (final n in b.rooms) {
      if (n.aliases.contains('entrance') || n.name == 'Entrance') {
        start = n;
        break;
      }
    }
    start ??= b.rooms.isNotEmpty
        ? b.rooms.first
        : (b.nodes.isEmpty ? null : b.nodes.first);
    _history.clear();
    detectedNodeId = null;
    if (start != null) setTruePosition(start.x, start.y, start.floor);
  }

  void teleportTo(MapNode n) => setTruePosition(n.x, n.y, n.floor);

  void setTruePosition(double x, double y, int floor) {
    trueX = x;
    trueY = y;
    trueFloor = floor;
    _scan();
  }

  double _rssiAt(MapNode n, double x, double y, int floor) {
    final d = math.max(
      0.5,
      math.sqrt(math.pow(n.x - x, 2) + math.pow(n.y - y, 2)),
    );
    var rssi = -45 - 20 * math.log(d) / math.ln10;
    if (n.floor != floor) rssi -= _floorPenaltyDb * (n.floor - floor).abs();
    return rssi + (_rand.nextDouble() * 4 - 2); // +-2 dB noise
  }

  void _scan() {
    final b = _building();
    final readings = <BeaconReading>[];
    for (final beacon in b.beacons) {
      if (beacon.nodeId == null) continue;
      final n = b.node(beacon.nodeId!);
      if (n == null) continue;
      final raw = _rssiAt(n, trueX, trueY, trueFloor);
      final h = _history.putIfAbsent(beacon.id, () => [])..add(raw);
      if (h.length > 3) h.removeAt(0);
      final avg = h.reduce((a, c) => a + c) / h.length;
      if (avg >= _minUsableRssi) readings.add(BeaconReading(beacon, avg));
    }
    readings.sort((a, c) => c.rssi.compareTo(a.rssi));
    lastReadings = readings;
    if (readings.isEmpty) {
      signalLost = true; // keep last known checkpoint
    } else {
      signalLost = false;
      detectedNodeId = readings.first.beacon.nodeId;
    }
    notifyListeners();
  }

  MapNode? get detectedNode =>
      detectedNodeId == null ? null : _building().node(detectedNodeId!);

  /// Admin scan: every beacon (registered or not) as seen from the
  /// simulated position. Unregistered beacons have no known location, so
  /// they get a plausible random reading.
  Future<List<BeaconReading>> scanNearby() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    final b = _building();
    final out = <BeaconReading>[];
    for (final beacon in b.beacons) {
      final n = beacon.nodeId == null ? null : b.node(beacon.nodeId!);
      final rssi = n == null
          ? -55 - _rand.nextDouble() * 30
          : _rssiAt(n, trueX, trueY, trueFloor);
      out.add(BeaconReading(beacon, rssi));
    }
    out.sort((a, c) => c.rssi.compareTo(a.rssi));
    return out;
  }
}
