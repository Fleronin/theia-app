// Bottom sheets used by the Route screen: destination list, voice input
// with top-3 suggestions (FR6), and route options with hazards (FR2, FR3).

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/destination_matcher.dart';
import '../services/feedback_service.dart';
import '../services/nav_session.dart';
import '../services/routing_service.dart';
import '../services/voice_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

Future<T?> _sheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: child,
      ),
    );

// ------------------------------------------------------------ destination

Future<String?> showDestinationSheet(
  BuildContext context,
  Building building,
  String? hereId,
) => _sheet<String>(
  context,
  _DestinationSheet(building: building, hereId: hereId),
);

class _DestinationSheet extends StatefulWidget {
  const _DestinationSheet({required this.building, required this.hereId});
  final Building building;
  final String? hereId;

  @override
  State<_DestinationSheet> createState() => _DestinationSheetState();
}

class _DestinationSheetState extends State<_DestinationSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final rooms = widget.building.rooms.where((r) {
      if (_q.isEmpty) return true;
      final q = _q.toLowerCase();
      return r.name.toLowerCase().contains(q) ||
          r.aliases.any((a) => a.contains(q));
    }).toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          const SectionLabel('Choose destination'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              autofocus: false,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search rooms',
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: [
                for (final floor in widget.building.floors) ...[
                  if (rooms.any((r) => r.floor == floor))
                    SectionLabel('Floor $floor'),
                  for (final r in rooms.where((r) => r.floor == floor))
                    ListTile(
                      title: Text(r.name),
                      subtitle: r.aliases.isEmpty
                          ? null
                          : Text(r.aliases.first),
                      trailing: r.id == widget.hereId
                          ? const Text('You are here', style: kLabelStyle)
                          : const Icon(Icons.chevron_right),
                      enabled: r.id != widget.hereId,
                      onTap: () => Navigator.pop(context, r.id),
                    ),
                ],
                if (rooms.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No rooms match.', textAlign: TextAlign.center),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ voice input

Future<String?> showVoiceSheet(BuildContext context, Building building) =>
    _sheet<String>(context, _VoiceSheet(building: building));

class _VoiceSheet extends StatefulWidget {
  const _VoiceSheet({required this.building});
  final Building building;

  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<_VoiceSheet> {
  final _typed = TextEditingController();
  String _heard = '';
  String? _status;
  MatchResult? _result;
  bool _listening = false;

  VoiceService get _voice => context.read<VoiceService>();
  FeedbackService get _feedback => context.read<FeedbackService>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _listen());
  }

  @override
  void dispose() {
    _voice.stop();
    _typed.dispose();
    super.dispose();
  }

  Future<void> _listen() async {
    setState(() {
      _heard = '';
      _result = null;
      _status = 'Listening… say a room name or number.';
      _listening = true;
    });
    await _feedback.stopSpeech();
    await _voice.listen(
      onPartial: (t) {
        if (mounted) setState(() => _heard = t);
      },
      onFinal: (t) {
        if (!mounted) return;
        setState(() {
          _heard = t;
          _listening = false;
        });
        _interpret(t);
      },
      onError: (e) {
        if (!mounted) return;
        setState(() {
          _listening = false;
          _status = '$e Type the destination below instead.';
        });
      },
    );
  }

  void _interpret(String text) {
    if (text.trim().isEmpty) {
      setState(() => _status = 'Nothing was heard. Try again or type below.');
      _feedback.say('I did not hear anything. Please try again.');
      return;
    }
    final r = DestinationMatcher.match(text, widget.building.rooms);
    setState(() => _result = r);
    if (r.top.isEmpty) {
      setState(() => _status = 'No destinations in this building.');
      return;
    }
    // FS6: repeat back what was understood.
    if (r.confident) {
      final room = r.top.first.node;
      _feedback.say('I heard: $text. Routing to ${room.name}.');
      Navigator.pop(context, room.id);
    } else {
      final names = r.top.map((m) => m.node.name).toList();
      final spoken = names.length == 1
          ? names.first
          : '${names.sublist(0, names.length - 1).join(', ')}, or ${names.last}';
      setState(() => _status = 'Did you mean…');
      _feedback.say(
        'I heard: $text. Did you mean $spoken? Choose one, or say again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionLabel(
            'Where to?',
            padding: EdgeInsets.fromLTRB(0, 12, 0, 12),
          ),
          Center(
            child: ValueListenableBuilder<bool>(
              valueListenable: _voice.listening,
              builder: (_, on, _) => AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on || _listening ? TheiaColors.blue : Colors.white,
                  border: Border.all(color: TheiaColors.blue, width: 2),
                ),
                child: IconButton(
                  tooltip: 'Listen again',
                  iconSize: 38,
                  icon: Icon(
                    Icons.mic,
                    color: on || _listening ? Colors.white : TheiaColors.blue,
                  ),
                  onPressed: _listen,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_heard.isNotEmpty)
            Text(
              '“$_heard”',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _status!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: TheiaColors.muted),
                ),
              ),
            ),
          if (r != null && !r.confident && r.top.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final m in r.top)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  onPressed: () {
                    _feedback.say('Routing to ${m.node.name}.');
                    Navigator.pop(context, m.node.id);
                  },
                  child: Row(
                    children: [
                      Expanded(child: Text(m.node.name)),
                      Text('Floor ${m.node.floor}', style: kLabelStyle),
                    ],
                  ),
                ),
              ),
            TextButton.icon(
              onPressed: _listen,
              icon: const Icon(Icons.replay),
              label: const Text('Say again'),
            ),
          ],
          const SizedBox(height: 16),
          const Text('OR TYPE A DESTINATION', style: kLabelStyle),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _typed,
                  textInputAction: TextInputAction.go,
                  decoration: const InputDecoration(
                    hintText: 'e.g. room two oh four',
                  ),
                  onSubmitted: (v) {
                    setState(() => _heard = v);
                    _interpret(v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Find destination',
                onPressed: () {
                  setState(() => _heard = _typed.text);
                  _interpret(_typed.text);
                },
                icon: const Icon(Icons.arrow_forward),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------- route options

/// Returns true when the user taps Begin Route.
Future<bool?> showRouteOptionsSheet(BuildContext context) =>
    _sheet<bool>(context, const _RouteOptionsSheet());

class _RouteOptionsSheet extends StatelessWidget {
  const _RouteOptionsSheet();

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavSession>();
    final b = nav.building;
    final route = nav.route;
    if (route == null) return const SizedBox(height: 120);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionLabel(
            'Routes to ${nav.destination?.name ?? ''}',
            padding: const EdgeInsets.fromLTRB(0, 16, 0, 10),
          ),
          if (nav.notice != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                nav.notice!,
                style: const TextStyle(color: TheiaColors.hazard),
              ),
            ),
          for (var i = 0; i < nav.options.length; i++)
            _RouteCard(
              route: nav.options[i],
              building: b,
              selected: i == nav.selected,
              onTap: () => nav.selectRoute(i),
            ),
          SectionLabel(
            'Hazards on this route',
            padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
          ),
          if (route.hazards.isEmpty)
            const Text('No known hazards.')
          else
            for (final h in route.hazards)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.warning_amber_rounded,
                  color: TheiaColors.hazard,
                ),
                title: Text(h.description),
                subtitle: Text('Near ${b.node(h.nodeId)?.name ?? '?'}'),
              ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Begin Route'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({
    required this.route,
    required this.building,
    required this.selected,
    required this.onTap,
  });

  final PlannedRoute route;
  final Building building;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final floors =
        route.nodeIds.map((id) => building.node(id)!.floor).toSet().toList()
          ..sort();
    final tags = <String>[
      '${route.length.round()} m',
      floors.length > 1
          ? 'Floors ${floors.join(' → ')}'
          : 'Floor ${floors.first}',
      if (route.usesStairs) 'Uses stairs',
      if (route.usesNarrow) 'Narrow passage',
      if (route.hazards.isNotEmpty)
        '${route.hazards.length} hazard${route.hazards.length == 1 ? '' : 's'}',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        button: true,
        label: '${route.kind.label}. ${tags.join(', ')}',
        excludeSemantics: true,
        child: Material(
          color: selected ? TheiaColors.blueSoft : Colors.white,
          shape: RoundedRectangleBorder(
            side: BorderSide(
              color: selected ? TheiaColors.blue : TheiaColors.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    route.kind == RouteKind.accessible
                        ? Icons.accessible
                        : Icons.alt_route,
                    color: selected ? TheiaColors.blue : TheiaColors.ink,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          route.kind.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tags.join(' · '),
                          style: const TextStyle(
                            color: TheiaColors.muted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.check_circle, color: TheiaColors.blue),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
