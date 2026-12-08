// Data models for the THEIA prototype. Everything is plain Dart with JSON
// (de)serialization so the mock backend can persist it in shared_preferences.

import 'dart:math' as math;

enum NodeType { room, hall, elevator, stairs }

class MapNode {
  String id;
  String name;
  NodeType type;
  int floor;
  double x; // meters
  double y; // meters (screen-style: grows downward)
  List<String> aliases;

  MapNode({
    required this.id,
    required this.name,
    required this.type,
    required this.floor,
    required this.x,
    required this.y,
    List<String>? aliases,
  }) : aliases = aliases ?? [];

  bool get isDestination => type == NodeType.room;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'floor': floor,
        'x': x,
        'y': y,
        'aliases': aliases,
      };

  factory MapNode.fromJson(Map<String, dynamic> j) => MapNode(
        id: j['id'],
        name: j['name'],
        type: NodeType.values.byName(j['type']),
        floor: j['floor'],
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
        aliases: List<String>.from(j['aliases'] ?? const []),
      );
}

class MapEdge {
  String a;
  String b;
  bool stairs;
  bool elevator;
  bool narrow;
  double? fixedLength; // used for vertical connections

  MapEdge(this.a, this.b,
      {this.stairs = false,
      this.elevator = false,
      this.narrow = false,
      this.fixedLength});

  bool get vertical => stairs || elevator;
  bool connects(String n) => a == n || b == n;
  String other(String n) => a == n ? b : a;

  Map<String, dynamic> toJson() => {
        'a': a,
        'b': b,
        'stairs': stairs,
        'elevator': elevator,
        'narrow': narrow,
        'fixedLength': fixedLength,
      };

  factory MapEdge.fromJson(Map<String, dynamic> j) => MapEdge(
        j['a'],
        j['b'],
        stairs: j['stairs'] ?? false,
        elevator: j['elevator'] ?? false,
        narrow: j['narrow'] ?? false,
        fixedLength: (j['fixedLength'] as num?)?.toDouble(),
      );
}

class Beacon {
  String id;
  String label;
  String? nodeId; // null = detected but not registered to a room
  bool virtual; // "non-physical" beacon registered by an admin

  Beacon({required this.id, required this.label, this.nodeId, this.virtual = false});

  Map<String, dynamic> toJson() =>
      {'id': id, 'label': label, 'nodeId': nodeId, 'virtual': virtual};

  factory Beacon.fromJson(Map<String, dynamic> j) => Beacon(
        id: j['id'],
        label: j['label'],
        nodeId: j['nodeId'],
        virtual: j['virtual'] ?? false,
      );
}

class Hazard {
  String id;
  String description;
  String nodeId;
  bool closure; // closures block the location entirely
  bool active;

  Hazard({
    required this.id,
    required this.description,
    required this.nodeId,
    this.closure = false,
    this.active = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'description': description,
        'nodeId': nodeId,
        'closure': closure,
        'active': active,
      };

  factory Hazard.fromJson(Map<String, dynamic> j) => Hazard(
        id: j['id'],
        description: j['description'],
        nodeId: j['nodeId'],
        closure: j['closure'] ?? false,
        active: j['active'] ?? true,
      );
}

class Building {
  String id;
  String name;
  List<MapNode> nodes;
  List<MapEdge> edges;
  List<Beacon> beacons;
  List<Hazard> hazards;

  Building({
    required this.id,
    required this.name,
    required this.nodes,
    required this.edges,
    required this.beacons,
    required this.hazards,
  });

  MapNode? node(String id) {
    for (final n in nodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  List<int> get floors {
    final f = nodes.map((n) => n.floor).toSet().toList()..sort();
    return f.isEmpty ? [1] : f;
  }

  List<MapNode> get rooms => nodes.where((n) => n.isDestination).toList()
    ..sort((a, b) => a.floor != b.floor
        ? a.floor.compareTo(b.floor)
        : a.name.compareTo(b.name));

  double edgeLength(MapEdge e) {
    if (e.fixedLength != null) return e.fixedLength!;
    final a = node(e.a)!, b = node(e.b)!;
    return math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));
  }

  MapEdge? edgeBetween(String a, String b) {
    for (final e in edges) {
      if ((e.a == a && e.b == b) || (e.a == b && e.b == a)) return e;
    }
    return null;
  }

  List<Hazard> hazardsAt(String nodeId) =>
      hazards.where((h) => h.active && h.nodeId == nodeId).toList();

  Building copy() => Building.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'nodes': nodes.map((n) => n.toJson()).toList(),
        'edges': edges.map((e) => e.toJson()).toList(),
        'beacons': beacons.map((b) => b.toJson()).toList(),
        'hazards': hazards.map((h) => h.toJson()).toList(),
      };

  factory Building.fromJson(Map<String, dynamic> j) => Building(
        id: j['id'],
        name: j['name'],
        nodes: (j['nodes'] as List).map((e) => MapNode.fromJson(e)).toList(),
        edges: (j['edges'] as List).map((e) => MapEdge.fromJson(e)).toList(),
        beacons: (j['beacons'] as List).map((e) => Beacon.fromJson(e)).toList(),
        hazards: (j['hazards'] as List).map((e) => Hazard.fromJson(e)).toList(),
      );
}

class Contact {
  String id;
  String name;
  String phone;
  String email;
  bool primary;

  Contact({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    this.primary = false,
  });

  Contact copy() => Contact.fromJson(toJson());

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'phone': phone, 'email': email, 'primary': primary};

  factory Contact.fromJson(Map<String, dynamic> j) => Contact(
        id: j['id'],
        name: j['name'],
        phone: j['phone'],
        email: j['email'],
        primary: j['primary'] ?? false,
      );
}

/// The kinds of navigation cue, each with its own vibration pattern.
enum CueType { start, straight, left, right, floorChange, hazard, arrived, alert }

extension CueTypeLabel on CueType {
  String get label => switch (this) {
        CueType.start => 'Route start',
        CueType.straight => 'Continue straight',
        CueType.left => 'Turn left',
        CueType.right => 'Turn right',
        CueType.floorChange => 'Floor change',
        CueType.hazard => 'Hazard warning',
        CueType.arrived => 'Arrived',
        CueType.alert => 'Emergency alert',
      };
}

/// Named vibration patterns, in the Android format [wait, buzz, wait, buzz...].
const Map<String, List<int>> kVibrationPatterns = {
  '1 short': [0, 150],
  '2 short': [0, 150, 120, 150],
  '3 short': [0, 150, 120, 150, 120, 150],
  '1 long': [0, 800],
  '2 long': [0, 600, 200, 600],
  'Short-long': [0, 150, 150, 600],
  'Long-short-long': [0, 500, 150, 150, 150, 500],
  'Rapid pulse': [0, 100, 80, 100, 80, 100, 80, 100, 80, 100],
};

/// Defaults follow the WRS user manual: left = 2 short, right = 3 short,
/// floor change = 1 long.
Map<CueType, String> defaultVibrationMap() => {
      CueType.start: 'Short-long',
      CueType.straight: '1 short',
      CueType.left: '2 short',
      CueType.right: '3 short',
      CueType.floorChange: '1 long',
      CueType.hazard: 'Rapid pulse',
      CueType.arrived: 'Long-short-long',
      CueType.alert: '2 long',
    };

class UserSettings {
  bool speechOn;
  double speechRate; // 0.2 .. 0.8 for flutter_tts on Android
  bool vibrationOn;
  bool milestoneAlerts; // FR4: floor change / near destination (mutable)
  bool preferAccessible;
  int buttonSize; // 0 small, 1 medium, 2 large
  Map<CueType, String> vibration;
  String emergencyTestNumber;
  String activeBuildingId;
  double walkSpeed; // demo meters per tick

  UserSettings({
    this.speechOn = true,
    this.speechRate = 0.45,
    this.vibrationOn = true,
    this.milestoneAlerts = true,
    this.preferAccessible = true,
    this.buttonSize = 1,
    Map<CueType, String>? vibration,
    this.emergencyTestNumber = '5550100',
    this.activeBuildingId = 'science-hall',
    this.walkSpeed = 1.0,
  }) : vibration = vibration ?? defaultVibrationMap();

  UserSettings copy() => UserSettings.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'speechOn': speechOn,
        'speechRate': speechRate,
        'vibrationOn': vibrationOn,
        'milestoneAlerts': milestoneAlerts,
        'preferAccessible': preferAccessible,
        'buttonSize': buttonSize,
        'vibration': vibration.map((k, v) => MapEntry(k.name, v)),
        'emergencyTestNumber': emergencyTestNumber,
        'activeBuildingId': activeBuildingId,
        'walkSpeed': walkSpeed,
      };

  factory UserSettings.fromJson(Map<String, dynamic> j) {
    final vib = defaultVibrationMap();
    (j['vibration'] as Map?)?.forEach((k, v) {
      final cue = CueType.values.where((c) => c.name == k);
      if (cue.isNotEmpty && kVibrationPatterns.containsKey(v)) vib[cue.first] = v;
    });
    return UserSettings(
      speechOn: j['speechOn'] ?? true,
      speechRate: (j['speechRate'] as num?)?.toDouble() ?? 0.45,
      vibrationOn: j['vibrationOn'] ?? true,
      milestoneAlerts: j['milestoneAlerts'] ?? true,
      preferAccessible: j['preferAccessible'] ?? true,
      buttonSize: j['buttonSize'] ?? 1,
      vibration: vib,
      emergencyTestNumber: j['emergencyTestNumber'] ?? '5550100',
      activeBuildingId: j['activeBuildingId'] ?? 'science-hall',
      walkSpeed: (j['walkSpeed'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

enum Role { user, caretaker }

class UserAccount {
  String username;
  String password; // prototype only — never store plaintext passwords for real
  String displayName;
  Role role;
  List<Contact> contacts;
  String medInfoCipher; // AES-256 encrypted medical description
  bool medDisclaimerAccepted;
  UserSettings settings;

  UserAccount({
    required this.username,
    required this.password,
    required this.displayName,
    required this.role,
    List<Contact>? contacts,
    this.medInfoCipher = '',
    this.medDisclaimerAccepted = false,
    UserSettings? settings,
  })  : contacts = contacts ?? [],
        settings = settings ?? UserSettings();

  Contact? get primaryContact {
    for (final c in contacts) {
      if (c.primary) return c;
    }
    return contacts.isEmpty ? null : contacts.first;
  }

  Map<String, dynamic> toJson() => {
        'username': username,
        'password': password,
        'displayName': displayName,
        'role': role.name,
        'contacts': contacts.map((c) => c.toJson()).toList(),
        'medInfoCipher': medInfoCipher,
        'medDisclaimerAccepted': medDisclaimerAccepted,
        'settings': settings.toJson(),
      };

  factory UserAccount.fromJson(Map<String, dynamic> j) => UserAccount(
        username: j['username'],
        password: j['password'],
        displayName: j['displayName'],
        role: Role.values.byName(j['role']),
        contacts: (j['contacts'] as List).map((e) => Contact.fromJson(e)).toList(),
        medInfoCipher: j['medInfoCipher'] ?? '',
        medDisclaimerAccepted: j['medDisclaimerAccepted'] ?? false,
        settings: UserSettings.fromJson(Map<String, dynamic>.from(j['settings'])),
      );
}

/// A caregiver/admin edit that waits for the user's approval (FR5).
enum ChangeKind { addContact, editContact, removeContact, buttonSize, vibration, speechRate }

class PendingChange {
  String id;
  String forUser;
  String fromUser;
  ChangeKind kind;
  String description;
  Map<String, dynamic> payload;

  PendingChange({
    required this.id,
    required this.forUser,
    required this.fromUser,
    required this.kind,
    required this.description,
    required this.payload,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'forUser': forUser,
        'fromUser': fromUser,
        'kind': kind.name,
        'description': description,
        'payload': payload,
      };

  factory PendingChange.fromJson(Map<String, dynamic> j) => PendingChange(
        id: j['id'],
        forUser: j['forUser'],
        fromUser: j['fromUser'],
        kind: ChangeKind.values.byName(j['kind']),
        description: j['description'],
        payload: Map<String, dynamic>.from(j['payload']),
      );
}

class AlertLogEntry {
  DateTime time;
  String recipient;
  String channel; // "Phone call", "SMS", "Push"
  String message;

  AlertLogEntry({
    required this.time,
    required this.recipient,
    required this.channel,
    required this.message,
  });

  Map<String, dynamic> toJson() => {
        'time': time.toIso8601String(),
        'recipient': recipient,
        'channel': channel,
        'message': message,
      };

  factory AlertLogEntry.fromJson(Map<String, dynamic> j) => AlertLogEntry(
        time: DateTime.parse(j['time']),
        recipient: j['recipient'],
        channel: j['channel'],
        message: j['message'],
      );
}
