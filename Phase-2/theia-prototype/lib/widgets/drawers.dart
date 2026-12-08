// Side menus from the WRS mock-ups (user and caretaker accounts).

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';

enum UserSection { route, contacts, medInfo, settings, communicate }

enum CaretakerSection { rooms, buildings, beacons, hazards, userUpdates }

class _Item<T> {
  final T value;
  final IconData icon;
  final String label;
  const _Item(this.value, this.icon, this.label);
}

const _userItems = [
  _Item(UserSection.route, Icons.alt_route, 'Route'),
  _Item(UserSection.contacts, Icons.contact_page_outlined, 'Contacts'),
  _Item(UserSection.medInfo, Icons.medical_information_outlined, 'Med info'),
  _Item(UserSection.settings, Icons.settings, 'Settings'),
  _Item(
    UserSection.communicate,
    Icons.record_voice_over_outlined,
    'Communicate',
  ),
];

const _caretakerItems = [
  _Item(CaretakerSection.rooms, Icons.meeting_room_outlined, 'Rooms'),
  _Item(CaretakerSection.buildings, Icons.apartment, 'Buildings'),
  _Item(CaretakerSection.beacons, Icons.bluetooth_searching, 'Beacons'),
  _Item(CaretakerSection.hazards, Icons.warning_amber_rounded, 'Hazards'),
  _Item(
    CaretakerSection.userUpdates,
    Icons.manage_accounts_outlined,
    'User updates',
  ),
];

class UserDrawer extends StatelessWidget {
  const UserDrawer({super.key, required this.selected, required this.onSelect});

  final UserSection selected;
  final ValueChanged<UserSection> onSelect;

  @override
  Widget build(BuildContext context) => _TheiaDrawer<UserSection>(
    items: _userItems,
    selected: selected,
    onSelect: onSelect,
  );
}

class CaretakerDrawer extends StatelessWidget {
  const CaretakerDrawer({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final CaretakerSection selected;
  final ValueChanged<CaretakerSection> onSelect;

  @override
  Widget build(BuildContext context) => _TheiaDrawer<CaretakerSection>(
    items: _caretakerItems,
    selected: selected,
    onSelect: onSelect,
  );
}

class _TheiaDrawer<T> extends StatelessWidget {
  const _TheiaDrawer({
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  final List<_Item<T>> items;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final u = app.current;
    final isCaretaker = T == CaretakerSection;

    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.account_circle,
                    size: 56,
                    color: TheiaColors.muted,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    u?.displayName ?? '',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(isCaretaker ? 'CARETAKER' : 'USER', style: kLabelStyle),
                ],
              ),
            ),
            const Divider(),
            const SizedBox(height: 4),
            for (final item in items)
              _DrawerTile(
                icon: item.icon,
                label: item.label,
                selected: item.value == selected,
                onTap: () {
                  Navigator.pop(context);
                  onSelect(item.value);
                },
              ),
            const Spacer(),
            const Divider(),
            _DrawerTile(
              icon: Icons.logout,
              label: 'Log out',
              selected: false,
              onTap: () {
                Navigator.pop(context);
                app.logout();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? TheiaColors.blue : TheiaColors.ink;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? TheiaColors.blueSoft : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            child: Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 18),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
