// Unit tests for the THEIA prototype's core logic.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:theia/data/mock_backend.dart';
import 'package:theia/data/mock_data.dart';
import 'package:theia/models/models.dart';
import 'package:theia/services/crypto_service.dart';
import 'package:theia/services/destination_matcher.dart';
import 'package:theia/services/emergency_service.dart';
import 'package:theia/services/feedback_service.dart';
import 'package:theia/services/location_service.dart';
import 'package:theia/services/nav_session.dart';
import 'package:theia/services/routing_service.dart';
import 'package:theia/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Routing (FR2, NFR3, Vision metric 1)', () {
    test('every pair of rooms has at least one route', () {
      for (final b in [scienceHall(), libraryAnnex()]) {
        final rooms = b.rooms;
        for (final from in rooms) {
          for (final to in rooms) {
            if (from.id == to.id) continue;
            final plans = RoutingService.plan(b, from.id, to.id);
            expect(
              plans,
              isNotEmpty,
              reason: '${b.name}: ${from.name} -> ${to.name}',
            );
            expect(plans.length, lessThanOrEqualTo(3));
          }
        }
      }
    });

    test('accessible route avoids stairs; shortest route uses them', () {
      final b = scienceHall();
      final plans = RoutingService.plan(b, 'lobby', 'r204');
      final accessible = plans.firstWhere(
        (p) => p.kind == RouteKind.accessible,
      );
      final shortest = plans.firstWhere((p) => p.kind == RouteKind.shortest);
      expect(plans.first.kind, RouteKind.accessible); // default first (FRI2)
      expect(accessible.usesStairs, isFalse);
      expect(accessible.usesNarrow, isFalse);
      expect(accessible.nodeIds, containsAll(['e1', 'e2']));
      expect(shortest.usesStairs, isTrue);
      expect(shortest.length, lessThan(accessible.length));
    });

    test('closures are routed around', () {
      final b = scienceHall();
      final before = RoutingService.shortestPath(b, 'lobby', 'r104')!;
      b.hazards.add(
        Hazard(id: 'x', description: 'Closed', nodeId: 'a4', closure: true),
      );
      b.hazards.add(
        Hazard(id: 'y', description: 'Closed', nodeId: 'a3', closure: true),
      );
      final after = RoutingService.shortestPath(b, 'lobby', 'r104');
      expect(before, isNotNull);
      // r104 is only reachable through a4 (or the narrow door from r103 via a3),
      // so closing both leaves no route.
      expect(after, isNull);

      final b2 = scienceHall()
        ..hazards.add(
          Hazard(id: 'z', description: 'Closed', nodeId: 'a3', closure: true),
        );
      final around = RoutingService.shortestPath(b2, 'lounge1', 'r104')!;
      expect(around, isNot(contains('a3')));
    });

    test('closures the route detours around are reported', () {
      final b = scienceHall();
      expect(RoutingService.closuresAvoided(b, 'lounge1', 'r104'), isEmpty);
      b.hazards.add(
        Hazard(id: 'z', description: 'Construction', nodeId: 'a3', closure: true),
      );
      final avoided = RoutingService.closuresAvoided(b, 'lounge1', 'r104');
      expect(avoided.map((h) => h.id), ['z']);
      // A closure off the route is not mentioned.
      expect(RoutingService.closuresAvoided(b, 'lobby', 'cafe'), isEmpty);
    });

    test('cross-floor route announces the floor change', () {
      final b = scienceHall();
      final r = RoutingService.plan(b, 'lobby', 'r204').first;
      final floors = r.nodeIds.map((id) => b.node(id)!.floor).toSet();
      expect(floors, {1, 2});
      expect(r.steps.any((s) => s.cue == CueType.floorChange), isTrue);
      expect(r.steps.last.cue, CueType.arrived);
      expect(r.steps.length, r.nodeIds.length);
    });

    test('turn directions are correct', () {
      final b = scienceHall();
      // Room 101 (north) -> hallway 1B (walking south) -> turn east = left.
      final steps = RoutingService.instructions(b, ['r101', 'a2', 'a3']);
      expect(steps[1].cue, CueType.left);
      // Walking east along the hallway then north into Room 103 = left.
      final s2 = RoutingService.instructions(b, ['a2', 'a3', 'r103']);
      expect(s2[1].cue, CueType.left);
      // Walking east then south into the south hallway = right.
      final s3 = RoutingService.instructions(b, ['a4', 'a5', 'c5']);
      expect(s3[1].cue, CueType.right);
    });
  });

  group('Destination matcher (FR6)', () {
    final rooms = scienceHall().rooms;

    test('normalizes spoken numbers', () {
      expect(
        DestinationMatcher.normalize('Take me to room two oh four'),
        'room 204',
      );
      expect(DestinationMatcher.normalize('room two hundred four'), 'room 204');
      expect(DestinationMatcher.normalize('ROOM 101, please'), 'room 101');
    });

    test('clear requests match confidently', () {
      for (final q in [
        'take me to room two oh four',
        'computer lab',
        'Room 204',
      ]) {
        final r = DestinationMatcher.match(q, rooms);
        expect(r.confident, isTrue, reason: q);
        expect(r.top.first.node.id, 'r204', reason: q);
      }
      expect(
        DestinationMatcher.match('the cafeteria', rooms).top.first.node.id,
        'cafe',
      );
    });

    test('unclear requests return three suggestions', () {
      final r = DestinationMatcher.match('rum', rooms);
      expect(r.confident, isFalse);
      expect(r.top.length, 3);
    });
  });

  group('Crypto (NFR1)', () {
    test('AES-256 round trip with random IV', () {
      final c = CryptoService(CryptoService.newKey());
      const text = 'Allergic to penicillin.';
      final a = c.encrypt(text), b = c.encrypt(text);
      expect(a, isNot(contains('penicillin')));
      expect(a, isNot(equals(b)));
      expect(c.decrypt(a), text);
      expect(c.decrypt('garbage'), '');
    });
  });

  group('Location (FR4, NFR5)', () {
    test('beacon readings resolve to the nearest room and floor', () {
      final b = scienceHall();
      final loc = LocationService(() => b);
      final target = b.node('r204')!;
      for (var i = 0; i < 3; i++) {
        loc.teleportTo(target);
      }
      expect(loc.detectedNodeId, 'r204');
      expect(loc.detectedNode!.floor, 2);
      expect(loc.signalLost, isFalse);
    });
  });

  group('Fall alert (FR7, Vision metrics 4-5)', () {
    test(
      'countdown lasts 10 ticks, then alerts everyone and opens dialer',
      () async {
        SharedPreferences.setMockInitialValues({});
        final app = AppState(MockBackend());
        await app.init();
        await app.login('dana', '1234', Role.user);
        final feedback = FeedbackService(() => app.settings);
        final loc = LocationService(() => app.activeBuilding)
          ..resetToEntrance();
        final nav = NavSession(app, feedback, loc);
        final dialed = <String>[];
        final em = EmergencyService(
          app,
          feedback,
          loc,
          nav,
          dialer: (n) async {
            dialed.add(n);
            return true;
          },
        );

        em.triggerFall();
        expect(em.state, EmergencyState.countingDown);
        for (var i = 0; i < EmergencyService.countdownSeconds - 1; i++) {
          em.tick();
          expect(
            em.state,
            EmergencyState.countingDown,
            reason: 'tick ${i + 1}',
          );
        }
        expect(app.alertLog, isEmpty);
        em.tick(); // 10th second
        await Future<void>.delayed(Duration.zero);
        expect(em.state, EmergencyState.dispatched);
        expect(dialed, [app.settings.emergencyTestNumber]);
        // Emergency line + 3 contacts + building admin.
        expect(em.lastDispatch.length, 5);
        expect(em.lastDispatch.first.channel, 'Phone call');
        expect(em.lastDispatch.first.message, contains('Dana Whitfield'));
        expect(em.lastDispatch.first.message, contains('insulin'));

        em.reset();
        em.triggerFall();
        em.cancel();
        expect(em.state, EmergencyState.cancelled);
        expect(dialed.length, 1);
        em.dispose();
        nav.dispose();
      },
    );
  });
}
