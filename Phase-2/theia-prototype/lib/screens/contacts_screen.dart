// CONTACTS screen from the WRS mock-up: PRIMARY / OTHER sections with
// pencil and trash actions and a "+ Add" button.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.current!;
    return ContactsList(
      contacts: user.contacts,
      onAdd: () async {
        final c = await showContactEditor(context, null, app.newId('c-'));
        if (c != null) app.saveContact(user, c);
      },
      onEdit: (c) async {
        final edited = await showContactEditor(context, c, c.id);
        if (edited != null) app.saveContact(user, edited);
      },
      onDelete: (c) async {
        if (await confirmDialog(
          context,
          'Delete contact',
          'Remove ${c.name}?',
        )) {
          app.removeContact(user, c.id);
        }
      },
    );
  }
}

/// Reusable list (also used by the caretaker's User updates screen).
class ContactsList extends StatelessWidget {
  const ContactsList({
    super.key,
    required this.contacts,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    this.header,
    this.embedded = false,
  });

  final List<Contact> contacts;
  final VoidCallback onAdd;
  final ValueChanged<Contact> onEdit;
  final ValueChanged<Contact> onDelete;
  final Widget? header;

  /// When true the list sizes to its content (for use inside another list).
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final primary = contacts.where((c) => c.primary).toList();
    final others = contacts.where((c) => !c.primary).toList();
    return ListView(
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      children: [
        ?header,
        const SectionLabel('Primary'),
        if (primary.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('No primary contact.'),
          ),
        for (final c in primary)
          ContactTile(contact: c, onEdit: () => onEdit(c)),
        const Divider(indent: 16, endIndent: 16),
        const SectionLabel('Other'),
        if (others.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('No other contacts.'),
          ),
        for (final c in others) ...[
          ContactTile(
            contact: c,
            onEdit: () => onEdit(c),
            onDelete: () => onDelete(c),
          ),
          const Divider(indent: 16, endIndent: 16),
        ],
        AddButton(onPressed: onAdd),
      ],
    );
  }
}

class ContactTile extends StatelessWidget {
  const ContactTile({
    super.key,
    required this.contact,
    required this.onEdit,
    this.onDelete,
  });

  final Contact contact;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(color: TheiaColors.muted, fontSize: 13);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label:
                  '${contact.name}, phone ${contact.phone}, email ${contact.email}',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contact.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.phone, size: 14),
                      const SizedBox(width: 6),
                      Text(contact.phone, style: small),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.mail_outline, size: 14),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          contact.email,
                          style: small,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Edit ${contact.name}',
            icon: const Icon(Icons.edit),
            onPressed: onEdit,
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete ${contact.name}',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

/// Add/edit dialog. Returns the edited copy, or null if cancelled.
Future<Contact?> showContactEditor(
  BuildContext context,
  Contact? existing,
  String id,
) {
  final name = TextEditingController(text: existing?.name ?? '');
  final phone = TextEditingController(text: existing?.phone ?? '');
  final email = TextEditingController(text: existing?.email ?? '');
  var primary = existing?.primary ?? false;
  String? error;

  return showDialog<Contact>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(existing == null ? 'Add contact' : 'Edit contact'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Primary contact'),
                value: primary,
                onChanged: (v) => setState(() => primary = v),
              ),
              if (error != null)
                Text(
                  error!,
                  style: const TextStyle(color: TheiaColors.closure),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
                setState(() => error = 'Name and phone are required.');
                return;
              }
              Navigator.pop(
                ctx,
                Contact(
                  id: id,
                  name: name.text.trim(),
                  phone: phone.text.trim(),
                  email: email.text.trim(),
                  primary: primary,
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}
