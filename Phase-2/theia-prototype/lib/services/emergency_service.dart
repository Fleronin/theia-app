// Fall alert flow (Vision feature 7, WRS FR7 / FS7 / IFRO7).
//
// A detected fall starts a 10-second cancelable countdown. If it runs out,
// alert messages go to emergency services, the user's contacts and the
// building admin (all simulated and written to the alert log), and the
// dialer opens with the team's test number instead of 911 (Vision 3.3).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'feedback_service.dart';
import 'location_service.dart';
import 'nav_session.dart';

enum EmergencyState { idle, countingDown, dispatched, cancelled }

typedef Dialer = Future<bool> Function(String number);

Future<bool> _openDialer(String number) async {
  try {
    return await launchUrl(Uri(scheme: 'tel', path: number));
  } catch (_) {
    return false;
  }
}

class EmergencyService extends ChangeNotifier {
  EmergencyService(
    this._app,
    this._feedback,
    this._location,
    this._nav, {
    Dialer? dialer,
  }) : _dialer = dialer ?? _openDialer;

  final AppState _app;
  final FeedbackService _feedback;
  final LocationService _location;
  final NavSession _nav;
  final Dialer _dialer;

  static const int countdownSeconds = 10;

  EmergencyState state = EmergencyState.idle;
  int remaining = countdownSeconds;
  bool dialerOpened = false;
  List<AlertLogEntry> lastDispatch = [];
  Timer? _timer;

  /// Set by the UI to show the full-screen alert.
  VoidCallback? onTriggered;

  void triggerFall() {
    if (state == EmergencyState.countingDown) return;
    _nav.pauseAuto();
    state = EmergencyState.countingDown;
    remaining = countdownSeconds;
    dialerOpened = false;
    _feedback.cue(CueType.alert);
    _feedback.sayNow(
      'Fall detected. Emergency services and your primary contact '
      'will be contacted in $countdownSeconds seconds. Tap cancel if you are okay.',
    );
    onTriggered?.call();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    notifyListeners();
  }

  /// One second of countdown. Public so tests can drive it without waiting.
  void tick() {
    if (state != EmergencyState.countingDown) return;
    remaining--;
    if (remaining <= 0) {
      dispatch();
      return;
    }
    if (remaining.isEven) _feedback.cue(CueType.alert);
    if (remaining <= 5) _feedback.sayNow('$remaining');
    notifyListeners();
  }

  void cancel() {
    if (state != EmergencyState.countingDown) return;
    _timer?.cancel();
    state = EmergencyState.cancelled;
    _feedback.sayNow('Emergency alert cancelled.');
    notifyListeners();
  }

  /// Skip the countdown ("Call now").
  void callNow() {
    if (state == EmergencyState.countingDown) dispatch();
  }

  void reset() {
    _timer?.cancel();
    state = EmergencyState.idle;
    remaining = countdownSeconds;
    notifyListeners();
  }

  Future<void> dispatch() async {
    _timer?.cancel();
    state = EmergencyState.dispatched;
    remaining = 0;

    final user = _app.current ?? _app.primaryUser;
    final b = _app.activeBuilding;
    final node = _location.detectedNode;
    final where = node == null
        ? 'last known location unavailable in ${b.name}'
        : '${node.name}, floor ${node.floor}, ${b.name}';
    final now = DateTime.now();
    final time =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final med = _app.medInfoOf(user);
    final message =
        'THEIA FALL ALERT: ${user.displayName} may have fallen at '
        '$where at $time and did not respond.'
        '${med.isEmpty ? '' : ' Medical info: $med'}';
    const secure = ' [sent over TLS 1.3 — simulated]';

    final number = user.settings.emergencyTestNumber;
    final contacts = [...user.contacts]
      ..sort((a, c) => (c.primary ? 1 : 0) - (a.primary ? 1 : 0));
    final entries = <AlertLogEntry>[
      AlertLogEntry(
        time: now,
        recipient: 'Emergency services (test line $number)',
        channel: 'Phone call',
        message: message + secure,
      ),
      for (final c in contacts)
        AlertLogEntry(
          time: now,
          recipient: '${c.name}${c.primary ? ' (primary)' : ''} ${c.phone}',
          channel: 'SMS',
          message: message + secure,
        ),
      AlertLogEntry(
        time: now,
        recipient: '${b.name} building admin',
        channel: 'Push notification',
        message: message + secure,
      ),
    ];
    lastDispatch = entries;
    _app.addAlerts(entries);
    _feedback.sayNow(
      'Contacting emergency services and your contacts now. Help is on the way.',
    );
    notifyListeners();

    dialerOpened = await _dialer(number);
    notifyListeners();
  }

  Future<void> reopenDialer() async {
    final user = _app.current ?? _app.primaryUser;
    dialerOpened = await _dialer(user.settings.emergencyTestNumber);
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
