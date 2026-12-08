// Signed-in frame: app bar + drawer + current section, for both roles.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/location_service.dart';
import '../services/nav_session.dart';
import '../widgets/common.dart';
import '../widgets/cue_overlay.dart';
import '../widgets/drawers.dart';
import 'caretaker/beacons_screen.dart';
import 'caretaker/buildings_screen.dart';
import 'caretaker/hazards_screen.dart';
import 'caretaker/rooms_screen.dart';
import 'caretaker/user_updates_screen.dart';
import 'communicate_screen.dart';
import 'contacts_screen.dart';
import 'med_info_screen.dart';
import 'pending_changes_dialog.dart';
import 'route_screen.dart';
import 'settings_screen.dart';

class UserShell extends StatefulWidget {
  const UserShell({super.key});

  @override
  State<UserShell> createState() => _UserShellState();
}

class _UserShellState extends State<UserShell> {
  UserSection _section = UserSection.route;
  late final NavSession _nav;

  @override
  void initState() {
    super.initState();
    _nav = context.read<NavSession>();
    final location = context.read<LocationService>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Start at the entrance of the user's building, as detected by beacons.
      location.resetToEntrance();
      if (mounted) showPendingChangesDialog(context);
    });
  }

  @override
  void dispose() {
    final nav = _nav;
    Future.microtask(nav.cancel);
    super.dispose();
  }

  String get _title => switch (_section) {
        UserSection.route => 'Route',
        UserSection.contacts => 'Contacts',
        UserSection.medInfo => 'Med info',
        UserSection.settings => 'Settings',
        UserSection.communicate => 'Communicate',
      };

  Widget get _body => switch (_section) {
        UserSection.route => const RouteScreen(),
        UserSection.contacts => const ContactsScreen(),
        UserSection.medInfo => const MedInfoScreen(),
        UserSection.settings => const SettingsScreen(),
        UserSection.communicate => const CommunicateScreen(),
      };

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          appBar: TheiaAppBar(title: _title),
          drawer: UserDrawer(
            selected: _section,
            onSelect: (s) => setState(() => _section = s),
          ),
          body: _body,
        ),
        const CueOverlay(),
      ],
    );
  }
}

class CaretakerShell extends StatefulWidget {
  const CaretakerShell({super.key});

  @override
  State<CaretakerShell> createState() => _CaretakerShellState();
}

class _CaretakerShellState extends State<CaretakerShell> {
  CaretakerSection _section = CaretakerSection.rooms;

  @override
  void initState() {
    super.initState();
    final location = context.read<LocationService>();
    WidgetsBinding.instance.addPostFrameCallback((_) => location.resetToEntrance());
  }

  String get _title => switch (_section) {
        CaretakerSection.rooms => 'Rooms',
        CaretakerSection.buildings => 'Buildings',
        CaretakerSection.beacons => 'Beacons',
        CaretakerSection.hazards => 'Hazards',
        CaretakerSection.userUpdates => 'User updates',
      };

  Widget get _body => switch (_section) {
        CaretakerSection.rooms => const RoomsScreen(),
        CaretakerSection.buildings => const BuildingsScreen(),
        CaretakerSection.beacons => const BeaconsScreen(),
        CaretakerSection.hazards => const HazardsScreen(),
        CaretakerSection.userUpdates => const UserUpdatesScreen(),
      };

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          appBar: TheiaAppBar(title: _title),
          drawer: CaretakerDrawer(
            selected: _section,
            onSelect: (s) => setState(() => _section = s),
          ),
          body: _body,
        ),
        const CueOverlay(),
      ],
    );
  }
}
