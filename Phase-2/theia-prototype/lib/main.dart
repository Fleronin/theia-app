// THEIA throwaway prototype: indoor navigation for blind and visually
// impaired users. All external systems (backend, beacons, emergency
// services) are emulated.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/mock_backend.dart';
import 'models/models.dart';
import 'screens/fall_alert_screen.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/emergency_service.dart';
import 'services/feedback_service.dart';
import 'services/location_service.dart';
import 'services/nav_session.dart';
import 'services/voice_service.dart';
import 'state/app_state.dart';
import 'theme.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final app = AppState(MockBackend());
  await app.init();

  final feedback = FeedbackService(() => app.settings);
  await feedback.init();

  final location = LocationService(() => app.activeBuilding)..start();
  final nav = NavSession(app, feedback, location);
  final voice = VoiceService();
  final emergency = EmergencyService(app, feedback, location, nav)
    ..onTriggered = () => navigatorKey.currentState?.push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => const FallAlertScreen(),
          ),
        );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: app),
        Provider.value(value: feedback),
        ChangeNotifierProvider.value(value: location),
        ChangeNotifierProvider.value(value: nav),
        Provider.value(value: voice),
        ChangeNotifierProvider.value(value: emergency),
      ],
      child: const TheiaApp(),
    ),
  );
}

class TheiaApp extends StatelessWidget {
  const TheiaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final buttonSize = context.select<AppState, int>((a) => a.settings.buttonSize);
    return MaterialApp(
      title: 'THEIA',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: buildTheme(buttonSize: buttonSize),
      home: const _Home(),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    final user = context.select<AppState, UserAccount?>((a) => a.current);
    if (user == null) return const LoginScreen();
    return user.role == Role.caretaker
        ? CaretakerShell(key: ValueKey('ct-${user.username}'))
        : UserShell(key: ValueKey('u-${user.username}'));
  }
}
