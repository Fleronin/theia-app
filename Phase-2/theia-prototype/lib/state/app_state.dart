// Central app state: session, users, buildings, pending caregiver changes
// and the emergency alert log. Everything is saved through the mock backend.

import 'package:flutter/foundation.dart';

import '../data/mock_backend.dart';
import '../data/mock_data.dart';
import '../models/models.dart';
import '../services/crypto_service.dart';

class AppState extends ChangeNotifier {
  AppState(this._backend);

  final MockBackend _backend;
  late CryptoService _crypto;

  bool loaded = false;
  List<Building> buildings = [];
  Map<String, List<Map<String, dynamic>>> buildingHistory = {};
  List<UserAccount> users = [];
  List<PendingChange> pending = [];
  List<AlertLogEntry> alertLog = [];
  UserAccount? current;

  static const _historyLimit = 5;
  int _idCounter = DateTime.now().millisecondsSinceEpoch;
  String newId(String prefix) => '$prefix${(_idCounter++).toRadixString(36)}';

  // ---------------------------------------------------------------- startup

  Future<void> init() async {
    var key = await _backend.readKey();
    if (key == null) {
      key = CryptoService.newKey();
      await _backend.writeKey(key);
    }
    _crypto = CryptoService(key);

    final db = await _backend.load();
    if (db == null) {
      _seed();
      await _persist();
    } else {
      _fromJson(db);
    }
    loaded = true;
    notifyListeners();
  }

  void _seed() {
    buildings = [scienceHall(), libraryAnnex()];
    buildingHistory = {};
    users = seedUsers();
    for (final u in users.where((u) => u.role == Role.user)) {
      u.medInfoCipher = _crypto.encrypt(kDefaultMedInfo);
    }
    pending = [];
    alertLog = [];
  }

  Map<String, dynamic> _toJson() => {
    'buildings': buildings.map((b) => b.toJson()).toList(),
    'buildingHistory': buildingHistory,
    'users': users.map((u) => u.toJson()).toList(),
    'pending': pending.map((p) => p.toJson()).toList(),
    'alertLog': alertLog.map((a) => a.toJson()).toList(),
  };

  void _fromJson(Map<String, dynamic> j) {
    try {
      buildings = (j['buildings'] as List)
          .map((e) => Building.fromJson(e))
          .toList();
      buildingHistory = (j['buildingHistory'] as Map? ?? {}).map(
        (k, v) => MapEntry(
          k as String,
          (v as List).map((e) => Map<String, dynamic>.from(e)).toList(),
        ),
      );
      users = (j['users'] as List).map((e) => UserAccount.fromJson(e)).toList();
      pending = (j['pending'] as List)
          .map((e) => PendingChange.fromJson(e))
          .toList();
      alertLog = (j['alertLog'] as List)
          .map((e) => AlertLogEntry.fromJson(e))
          .toList();
    } catch (e) {
      debugPrint('Stored data unreadable, reseeding: $e');
      _seed();
    }
  }

  Future<void> _persist() => _backend.save(_toJson());

  void _changed() {
    notifyListeners();
    _persist();
  }

  Future<void> resetDemo() async {
    await _backend.clear();
    final username = current?.username;
    _seed();
    current = username == null ? null : _user(username);
    await _persist();
    notifyListeners();
  }

  // ---------------------------------------------------------------- session

  UserAccount? _user(String username) {
    for (final u in users) {
      if (u.username == username) return u;
    }
    return null;
  }

  /// Simplified login (NFR2). Returns an error message or null on success.
  Future<String?> login(String username, String password, Role role) async {
    await Future.delayed(MockBackend.latency);
    final u = _user(username.trim().toLowerCase());
    if (u == null || u.password != password) {
      return 'Incorrect username or password.';
    }
    if (u.role != role) {
      return role == Role.caretaker
          ? 'This is not a caretaker account.'
          : 'Caretakers sign in with "Sign in as caretaker".';
    }
    current = u;
    notifyListeners();
    return null;
  }

  /// Simulated NFC access-card tap (NFR2 OFR1): signs in the demo user.
  Future<void> loginWithAccessCard() async {
    await Future.delayed(const Duration(milliseconds: 600));
    current = primaryUser;
    notifyListeners();
  }

  void logout() {
    current = null;
    notifyListeners();
  }

  /// The visually impaired user the caretaker manages (one in the demo).
  UserAccount get primaryUser => users.firstWhere((u) => u.role == Role.user);

  UserSettings get settings => current?.settings ?? primaryUser.settings;

  // -------------------------------------------------------------- buildings

  Building? buildingById(String id) {
    for (final b in buildings) {
      if (b.id == id) return b;
    }
    return null;
  }

  Building get activeBuilding =>
      buildingById(settings.activeBuildingId) ?? buildings.first;

  void _snapshot(Building b) {
    final list = buildingHistory.putIfAbsent(b.id, () => []);
    list.add(b.toJson());
    if (list.length > _historyLimit) list.removeAt(0);
  }

  bool hasHistory(String buildingId) =>
      (buildingHistory[buildingId] ?? const []).isNotEmpty;

  /// Restore the previous version of a building plan.
  bool restorePrevious(String buildingId) {
    final list = buildingHistory[buildingId];
    if (list == null || list.isEmpty) return false;
    final restored = Building.fromJson(list.removeLast());
    final i = buildings.indexWhere((b) => b.id == buildingId);
    if (i < 0) return false;
    buildings[i] = restored;
    _changed();
    return true;
  }

  /// "Upload" a building plan. [copyFrom] duplicates an existing plan;
  /// otherwise a blank one-floor template is used.
  Building addBuilding(String name, {String? copyFrom}) {
    final id = newId('bld-');
    final source = copyFrom == null ? null : buildingById(copyFrom);
    final b = source == null
        ? blankTemplate(id, name)
        : (source.copy()
            ..id = id
            ..name = name);
    buildings.add(b);
    _changed();
    return b;
  }

  /// Caretaker sets which building the managed user is in.
  void setUserBuilding(String buildingId) {
    primaryUser.settings.activeBuildingId = buildingId;
    _changed();
  }

  void renameBuilding(String id, String name) {
    final b = buildingById(id);
    if (b == null) return;
    _snapshot(b);
    b.name = name;
    _changed();
  }

  /// Returns false when it is the last building (one must remain).
  bool deleteBuilding(String id) {
    if (buildings.length <= 1) return false;
    buildings.removeWhere((b) => b.id == id);
    buildingHistory.remove(id);
    for (final u in users) {
      if (u.settings.activeBuildingId == id) {
        u.settings.activeBuildingId = buildings.first.id;
      }
    }
    _changed();
    return true;
  }

  // ------------------------------------------------------------------ rooms

  /// Adds a room next to [hallId] and connects it. Returns the new node.
  MapNode addRoom(
    String buildingId,
    String name,
    String hallId, {
    List<String> aliases = const [],
  }) {
    final b = buildingById(buildingId)!;
    _snapshot(b);
    final hall = b.node(hallId)!;
    // Try spots above and below the hallway, nudging sideways if occupied.
    bool free(double x, double y) => !b.nodes.any(
      (n) =>
          n.floor == hall.floor && (n.x - x).abs() < 6 && (n.y - y).abs() < 5,
    );
    var x = hall.x, y = hall.y - 11;
    final options = [
      [hall.x, hall.y - 11],
      [hall.x, hall.y + 11],
      [hall.x + 6, hall.y - 11],
      [hall.x + 6, hall.y + 11],
      [hall.x - 6, hall.y - 11],
      [hall.x - 6, hall.y + 11],
    ];
    for (final o in options) {
      if (free(o[0], o[1])) {
        x = o[0];
        y = o[1];
        break;
      }
    }
    final node = MapNode(
      id: newId('rm-'),
      name: name,
      type: NodeType.room,
      floor: hall.floor,
      x: x,
      y: y,
      aliases: aliases,
    );
    b.nodes.add(node);
    b.edges.add(MapEdge(node.id, hallId));
    // New rooms get a virtual beacon so they are locatable right away.
    b.beacons.add(
      Beacon(
        id: 'VBN-${node.id.toUpperCase()}',
        label: name,
        nodeId: node.id,
        virtual: true,
      ),
    );
    _changed();
    return node;
  }

  void updateRoom(
    String buildingId,
    String nodeId, {
    String? name,
    List<String>? aliases,
    String? hallId,
  }) {
    final b = buildingById(buildingId)!;
    final n = b.node(nodeId);
    if (n == null) return;
    _snapshot(b);
    if (name != null) n.name = name;
    if (aliases != null) n.aliases = aliases;
    if (hallId != null) {
      final hall = b.node(hallId);
      if (hall != null) {
        b.edges.removeWhere(
          (e) =>
              e.connects(nodeId) &&
              b.node(e.other(nodeId))?.type == NodeType.hall,
        );
        b.edges.add(MapEdge(nodeId, hallId));
        n.floor = hall.floor;
      }
    }
    _changed();
  }

  void deleteRoom(String buildingId, String nodeId) {
    final b = buildingById(buildingId)!;
    _snapshot(b);
    b.nodes.removeWhere((n) => n.id == nodeId);
    b.edges.removeWhere((e) => e.connects(nodeId));
    b.hazards.removeWhere((h) => h.nodeId == nodeId);
    for (final beacon in b.beacons) {
      if (beacon.nodeId == nodeId) beacon.nodeId = null;
    }
    _changed();
  }

  // ---------------------------------------------------------------- beacons

  void assignBeacon(String buildingId, String beaconId, String? nodeId) {
    final b = buildingById(buildingId)!;
    _snapshot(b);
    final beacon = b.beacons.firstWhere((x) => x.id == beaconId);
    beacon.nodeId = nodeId;
    beacon.label = nodeId == null
        ? 'Unregistered beacon'
        : b.node(nodeId)!.name;
    _changed();
  }

  void renameBeacon(String buildingId, String beaconId, String label) {
    final b = buildingById(buildingId)!;
    b.beacons.firstWhere((x) => x.id == beaconId).label = label;
    _changed();
  }

  void removeBeacon(String buildingId, String beaconId) {
    final b = buildingById(buildingId)!;
    _snapshot(b);
    b.beacons.removeWhere((x) => x.id == beaconId);
    _changed();
  }

  /// Non-physical beacon method (business objective 5).
  void addVirtualBeacon(String buildingId, String nodeId) {
    final b = buildingById(buildingId)!;
    _snapshot(b);
    final n = b.node(nodeId)!;
    b.beacons.add(
      Beacon(
        id: newId('VBN-').toUpperCase(),
        label: n.name,
        nodeId: nodeId,
        virtual: true,
      ),
    );
    _changed();
  }

  // ---------------------------------------------------------------- hazards

  void addHazard(
    String buildingId,
    String description,
    String nodeId, {
    bool closure = false,
  }) {
    final b = buildingById(buildingId)!;
    _snapshot(b);
    b.hazards.add(
      Hazard(
        id: newId('hz-'),
        description: description,
        nodeId: nodeId,
        closure: closure,
      ),
    );
    _changed();
  }

  void updateHazard(
    String buildingId,
    String hazardId, {
    String? description,
    String? nodeId,
    bool? closure,
    bool? active,
  }) {
    final b = buildingById(buildingId)!;
    final h = b.hazards.firstWhere((x) => x.id == hazardId);
    _snapshot(b);
    if (description != null) h.description = description;
    if (nodeId != null) h.nodeId = nodeId;
    if (closure != null) h.closure = closure;
    if (active != null) h.active = active;
    _changed();
  }

  void removeHazard(String buildingId, String hazardId) {
    final b = buildingById(buildingId)!;
    _snapshot(b);
    b.hazards.removeWhere((x) => x.id == hazardId);
    _changed();
  }

  // --------------------------------------------------- contacts (user edits)

  void saveContact(UserAccount u, Contact c) {
    final i = u.contacts.indexWhere((x) => x.id == c.id);
    if (c.primary) {
      for (final x in u.contacts) {
        x.primary = false;
      }
    }
    if (i >= 0) {
      u.contacts[i] = c;
    } else {
      u.contacts.add(c);
    }
    if (!u.contacts.any((x) => x.primary) && u.contacts.isNotEmpty) {
      u.contacts.first.primary = true;
    }
    _changed();
  }

  void removeContact(UserAccount u, String contactId) {
    u.contacts.removeWhere((x) => x.id == contactId);
    if (!u.contacts.any((x) => x.primary) && u.contacts.isNotEmpty) {
      u.contacts.first.primary = true;
    }
    _changed();
  }

  // ------------------------------------------------------- medical info

  String medInfoOf(UserAccount u) => _crypto.decrypt(u.medInfoCipher);

  /// Raw stored value, to show that the data at rest is encrypted.
  String medInfoCipherOf(UserAccount u) => u.medInfoCipher;

  void setMedInfo(UserAccount u, String text) {
    u.medInfoCipher = _crypto.encrypt(text);
    _changed();
  }

  void acceptMedDisclaimer(UserAccount u) {
    u.medDisclaimerAccepted = true;
    _changed();
  }

  // ------------------------------------------------------------- settings

  void updateSettings(void Function(UserSettings s) edit) {
    final u = current;
    if (u == null) return;
    edit(u.settings);
    _changed();
  }

  // ----------------------------------------- caregiver changes (FR5 / FRI5)

  void proposeChange(
    ChangeKind kind,
    String description,
    Map<String, dynamic> payload,
  ) {
    pending.add(
      PendingChange(
        id: newId('chg-'),
        forUser: primaryUser.username,
        fromUser: current?.displayName ?? 'Caretaker',
        kind: kind,
        description: description,
        payload: payload,
      ),
    );
    _changed();
  }

  List<PendingChange> get pendingForCurrent => current == null
      ? const []
      : pending.where((p) => p.forUser == current!.username).toList();

  List<PendingChange> get pendingForPrimary =>
      pending.where((p) => p.forUser == primaryUser.username).toList();

  void approveChange(String id) {
    final p = pending.firstWhere((x) => x.id == id);
    final u = _user(p.forUser);
    if (u != null) _apply(u, p);
    pending.remove(p);
    _changed();
  }

  void declineChange(String id) {
    pending.removeWhere((x) => x.id == id);
    _changed();
  }

  void _apply(UserAccount u, PendingChange p) {
    switch (p.kind) {
      case ChangeKind.addContact:
      case ChangeKind.editContact:
        final c = Contact.fromJson(
          Map<String, dynamic>.from(p.payload['contact']),
        );
        if (c.primary) {
          for (final x in u.contacts) {
            x.primary = false;
          }
        }
        final i = u.contacts.indexWhere((x) => x.id == c.id);
        if (i >= 0) {
          u.contacts[i] = c;
        } else {
          u.contacts.add(c);
        }
      case ChangeKind.removeContact:
        u.contacts.removeWhere((x) => x.id == p.payload['id']);
        if (!u.contacts.any((x) => x.primary) && u.contacts.isNotEmpty) {
          u.contacts.first.primary = true;
        }
      case ChangeKind.buttonSize:
        u.settings.buttonSize = p.payload['value'] as int;
      case ChangeKind.vibration:
        final cue = CueType.values.byName(p.payload['cue'] as String);
        u.settings.vibration[cue] = p.payload['pattern'] as String;
      case ChangeKind.speechRate:
        u.settings.speechRate = (p.payload['value'] as num).toDouble();
    }
  }

  // -------------------------------------------------------- alert log

  void addAlerts(List<AlertLogEntry> entries) {
    alertLog.insertAll(0, entries);
    _changed();
  }

  void clearAlertLog() {
    alertLog.clear();
    _changed();
  }
}
