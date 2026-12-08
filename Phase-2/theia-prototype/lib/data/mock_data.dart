// Seed data for the prototype: two simulated buildings and two demo accounts.

import '../models/models.dart';

const String kDefaultMedInfo =
    'Type 1 diabetes. Carries insulin pen in left bag pocket. '
    'Allergic to penicillin. Low vision: uses audio and vibration cues.';

MapNode _n(
  String id,
  String name,
  NodeType t,
  int floor,
  double x,
  double y, [
  List<String>? aliases,
]) => MapNode(
  id: id,
  name: name,
  type: t,
  floor: floor,
  x: x,
  y: y,
  aliases: aliases,
);

List<Beacon> _beaconsFor(List<MapNode> nodes) => [
  for (final n in nodes)
    Beacon(id: 'BCN-${n.id.toUpperCase()}', label: n.name, nodeId: n.id),
];

/// Science Hall: two floors. The stairwell is on the east side near the
/// lobby and the elevator is on the far west side, so the accessible route
/// and the shortest route differ for upstairs destinations.
Building scienceHall() {
  const r = NodeType.room, h = NodeType.hall;
  final nodes = <MapNode>[
    // Floor 1, north hallway
    _n('a1', 'Hallway 1A', h, 1, 5, 20),
    _n('a2', 'Hallway 1B', h, 1, 15, 20),
    _n('a3', 'Hallway 1C', h, 1, 25, 20),
    _n('a4', 'Hallway 1D', h, 1, 35, 20),
    _n('a5', 'Hallway 1E', h, 1, 45, 20),
    // Floor 1, south hallway
    _n('c1', 'South Hall West', h, 1, 5, 34),
    _n('c3', 'South Hall Center', h, 1, 25, 34),
    _n('c5', 'South Hall East', h, 1, 45, 34),
    // Floor 1, rooms
    _n('e1', 'Elevator, Floor 1', NodeType.elevator, 1, 5, 8),
    _n('s1', 'Stairwell, Floor 1', NodeType.stairs, 1, 45, 8),
    _n('r101', 'Room 101', r, 1, 15, 8, ['chemistry lab', 'chem lab']),
    _n('r102', 'Room 102', r, 1, 15, 27, ['advising office', 'advising']),
    _n('r103', 'Room 103', r, 1, 25, 8, ['physics lab']),
    _n('r104', 'Room 104', r, 1, 35, 8, ['lecture hall']),
    _n('r105', 'Room 105', r, 1, 35, 27, ['front office', 'office']),
    _n('lobby', 'Lobby', r, 1, 45, 42, [
      'main entrance',
      'entrance',
      'front door',
    ]),
    _n('cafe', 'Cafeteria', r, 1, 25, 42, ['cafe', 'food', 'lunch']),
    _n('lounge1', 'Study Lounge', r, 1, 5, 42, ['lounge', 'study area']),
    // Floor 2
    _n('b1', 'Hallway 2A', h, 2, 5, 20),
    _n('b2', 'Hallway 2B', h, 2, 15, 20),
    _n('b3', 'Hallway 2C', h, 2, 25, 20),
    _n('b4', 'Hallway 2D', h, 2, 35, 20),
    _n('b5', 'Hallway 2E', h, 2, 45, 20),
    _n('e2', 'Elevator, Floor 2', NodeType.elevator, 2, 5, 8),
    _n('s2', 'Stairwell, Floor 2', NodeType.stairs, 2, 45, 8),
    _n('r201', 'Room 201', r, 2, 15, 8, ['biology lab', 'bio lab']),
    _n('r202', 'Room 202', r, 2, 15, 32, ['faculty office']),
    _n('r203', 'Room 203', r, 2, 25, 8, ['seminar room']),
    _n('r204', 'Room 204', r, 2, 35, 8, ['computer lab']),
    _n('r205', 'Room 205', r, 2, 35, 32, ['tutoring center', 'tutoring']),
    _n('conf2', 'Conference Room', r, 2, 25, 32, ['meeting room']),
  ];

  final edges = <MapEdge>[
    MapEdge('a1', 'a2'),
    MapEdge('a2', 'a3'),
    MapEdge('a3', 'a4'),
    MapEdge('a4', 'a5'),
    MapEdge('a1', 'c1'),
    MapEdge('c1', 'c3'),
    MapEdge('c3', 'c5'),
    MapEdge('c5', 'a5'),
    MapEdge('e1', 'a1'),
    MapEdge('r101', 'a2'),
    MapEdge('r102', 'a2'),
    MapEdge('r103', 'a3'),
    MapEdge('r104', 'a4'),
    MapEdge('r105', 'a4'),
    MapEdge('s1', 'a5'),
    MapEdge('lounge1', 'c1'),
    MapEdge('cafe', 'c3'),
    MapEdge('lobby', 'c5'),
    MapEdge('r103', 'r104', narrow: true),
    MapEdge('b1', 'b2'),
    MapEdge('b2', 'b3'),
    MapEdge('b3', 'b4'),
    MapEdge('b4', 'b5'),
    MapEdge('e2', 'b1'),
    MapEdge('r201', 'b2'),
    MapEdge('r202', 'b2'),
    MapEdge('r203', 'b3'),
    MapEdge('conf2', 'b3'),
    MapEdge('r204', 'b4'),
    MapEdge('r205', 'b4'),
    MapEdge('s2', 'b5'),
    MapEdge('r203', 'r204', narrow: true),
    MapEdge('e1', 'e2', elevator: true, fixedLength: 4),
    MapEdge('s1', 's2', stairs: true, fixedLength: 6),
  ];

  return Building(
    id: 'science-hall',
    name: 'Science Hall',
    nodes: nodes,
    edges: edges,
    beacons: [
      ..._beaconsFor(nodes),
      Beacon(id: 'BCN-7F3A', label: 'Unregistered beacon'),
      Beacon(id: 'BCN-91C2', label: 'Unregistered beacon'),
    ],
    hazards: [
      Hazard(id: 'hz1', description: 'Wet floor sign', nodeId: 'a3'),
      Hazard(
        id: 'hz2',
        description: 'Ladder and construction materials',
        nodeId: 'b4',
      ),
    ],
  );
}

/// A small one-floor building to show multi-building support.
Building libraryAnnex() {
  const r = NodeType.room, h = NodeType.hall;
  final nodes = <MapNode>[
    _n('h1', 'Main Corridor West', h, 1, 5, 15),
    _n('h2', 'Main Corridor Center', h, 1, 20, 15),
    _n('h3', 'Main Corridor East', h, 1, 35, 15),
    _n('entr', 'Entrance', r, 1, 5, 27, ['front door', 'lobby']),
    _n('read', 'Reading Room', r, 1, 20, 3, ['reading']),
    _n('arch', 'Archives', r, 1, 35, 3, ['archive']),
    _n('media', 'Media Room', r, 1, 35, 27, ['media', 'computers']),
  ];
  return Building(
    id: 'library-annex',
    name: 'Library Annex',
    nodes: nodes,
    edges: [
      MapEdge('h1', 'h2'),
      MapEdge('h2', 'h3'),
      MapEdge('entr', 'h1'),
      MapEdge('read', 'h2'),
      MapEdge('arch', 'h3'),
      MapEdge('media', 'h3'),
    ],
    beacons: _beaconsFor(nodes),
    hazards: [],
  );
}

/// Template used when an admin "uploads" a new building plan.
Building blankTemplate(String id, String name) {
  final nodes = <MapNode>[
    _n('h1', 'Hallway West', NodeType.hall, 1, 5, 15),
    _n('h2', 'Hallway Center', NodeType.hall, 1, 20, 15),
    _n('h3', 'Hallway East', NodeType.hall, 1, 35, 15),
    _n('entr', 'Entrance', NodeType.room, 1, 5, 27, ['front door']),
  ];
  return Building(
    id: id,
    name: name,
    nodes: nodes,
    edges: [MapEdge('h1', 'h2'), MapEdge('h2', 'h3'), MapEdge('entr', 'h1')],
    beacons: _beaconsFor(nodes),
    hazards: [],
  );
}

List<UserAccount> seedUsers() => [
  UserAccount(
    username: 'dana',
    password: '1234',
    displayName: 'Dana Whitfield',
    role: Role.user,
    contacts: [
      Contact(
        id: 'c1',
        name: 'Jordan Whitfield',
        phone: '(555) 014-2290',
        email: 'jordan.w@example.com',
        primary: true,
      ),
      Contact(
        id: 'c2',
        name: 'Marcus Lee',
        phone: '(555) 018-7741',
        email: 'm.lee@example.com',
      ),
      Contact(
        id: 'c3',
        name: 'Clinic Front Desk',
        phone: '(555) 010-3300',
        email: 'desk@example.com',
      ),
    ],
  ),
  UserAccount(
    username: 'caretaker',
    password: '1234',
    displayName: 'Caretaker account',
    role: Role.caretaker,
  ),
];
