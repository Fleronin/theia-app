// Shared widgets in the WRS mock-up style.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';

/// Hamburger left, uppercase centered title, profile icon right.
class TheiaAppBar extends StatelessWidget implements PreferredSizeWidget {
  const TheiaAppBar({super.key, required this.title, this.actions = const []});

  final String title;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leading: Builder(
        builder: (ctx) => IconButton(
          icon: const Icon(Icons.menu),
          tooltip: 'Open menu',
          onPressed: () => Scaffold.of(ctx).openDrawer(),
        ),
      ),
      title: Semantics(header: true, child: Text(title.toUpperCase())),
      actions: [...actions, const ProfileButton()],
    );
  }
}

class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final u = app.current;
    return PopupMenuButton<String>(
      tooltip: 'Profile',
      icon: const Icon(Icons.account_circle, size: 30),
      onSelected: (v) {
        if (v == 'logout') app.logout();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                u?.displayName ?? '',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: TheiaColors.ink,
                ),
              ),
              Text(
                u?.role == Role.caretaker ? 'CARETAKER' : 'USER',
                style: kLabelStyle,
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'logout',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout),
            title: Text('Log out'),
          ),
        ),
      ],
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing, this.padding});

  final String text;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 20, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text.toUpperCase(), style: kLabelStyle),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.onPressed, this.label = 'Add'});

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.add, size: 18),
          label: Text(label),
        ),
      ),
    );
  }
}

/// Thin-bordered box (CURRENT INSTRUCTIONS card, Med Info description).
class BoxedCard extends StatelessWidget {
  const BoxedCard({super.key, required this.child, this.padding, this.color});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        border: Border.all(color: TheiaColors.ink.withValues(alpha: 0.55)),
      ),
      child: child,
    );
  }
}

/// "‹ value ›" selector, as described in the WRS user manual.
class ArrowSelector extends StatelessWidget {
  const ArrowSelector({
    super.key,
    required this.label,
    required this.values,
    required this.index,
    required this.onChanged,
    this.trailing,
  });

  final String label;
  final List<String> values;
  final int index;
  final ValueChanged<int> onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final i = index.clamp(0, values.length - 1);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15))),
          IconButton(
            tooltip: 'Previous option for $label',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onChanged((i - 1) % values.length),
          ),
          SizedBox(
            width: 112,
            child: Semantics(
              liveRegion: true,
              label: '$label: ${values[i]}',
              child: Text(
                values[i],
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next option for $label',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => onChanged((i + 1) % values.length),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context,
  String title,
  String message, {
  String confirm = 'Delete',
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> textPrompt(
  BuildContext context,
  String title, {
  String initial = '',
  String hint = '',
  String confirm = 'Save',
}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: Text(confirm),
        ),
      ],
    ),
  );
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
