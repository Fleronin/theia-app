// Augmentative Communication Screen (WRS FR1 / FS1 / IFRO1): present a
// sentence as speech, a pictorial symbol, or both, chosen at runtime.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/feedback_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

enum OutputMode { speech, symbol, both }

class _Phrase {
  final String text;
  final IconData icon;
  const _Phrase(this.text, this.icon);
}

const _phrases = [
  _Phrase('I need help', Icons.sos),
  _Phrase('I am lost', Icons.explore_off_outlined),
  _Phrase('Can you guide me?', Icons.accessibility_new),
  _Phrase('Please call my caregiver', Icons.phone_in_talk),
  _Phrase('Where is the exit?', Icons.exit_to_app),
  _Phrase('Thank you', Icons.favorite_border),
  _Phrase('Yes', Icons.check_circle_outline),
  _Phrase('No', Icons.cancel_outlined),
];

IconData _iconFor(String text) {
  final t = text.toLowerCase();
  const map = <String, IconData>{
    'help': Icons.sos,
    'emergency': Icons.emergency,
    'call': Icons.phone_in_talk,
    'phone': Icons.phone_in_talk,
    'lost': Icons.explore_off_outlined,
    'water': Icons.water_drop_outlined,
    'drink': Icons.local_drink_outlined,
    'eat': Icons.restaurant,
    'food': Icons.restaurant,
    'thank': Icons.favorite_border,
    'exit': Icons.exit_to_app,
    'elevator': Icons.elevator_outlined,
    'stairs': Icons.stairs_outlined,
    'pain': Icons.healing,
    'medicine': Icons.medication_outlined,
    'yes': Icons.check_circle_outline,
    'no': Icons.cancel_outlined,
    'where': Icons.help_outline,
    'wait': Icons.hourglass_bottom,
  };
  for (final e in map.entries) {
    if (RegExp('\\b${e.key}').hasMatch(t)) return e.value;
  }
  return Icons.chat_bubble_outline;
}

class CommunicateScreen extends StatefulWidget {
  const CommunicateScreen({super.key});

  @override
  State<CommunicateScreen> createState() => _CommunicateScreenState();
}

class _CommunicateScreenState extends State<CommunicateScreen> {
  OutputMode _mode = OutputMode.both;
  final _ctrl = TextEditingController();
  String? _shown;
  IconData _shownIcon = Icons.chat_bubble_outline;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _present(String text, IconData icon) {
    if (text.trim().isEmpty) return;
    setState(() {
      _shown = _mode == OutputMode.speech ? null : text;
      _shownIcon = icon;
    });
    if (_mode != OutputMode.symbol) {
      context.read<FeedbackService>().sayNow(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const SectionLabel('Output'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<OutputMode>(
            segments: const [
              ButtonSegment(
                value: OutputMode.speech,
                icon: Icon(Icons.volume_up),
                label: Text('Speech'),
              ),
              ButtonSegment(
                value: OutputMode.symbol,
                icon: Icon(Icons.image_outlined),
                label: Text('Symbol'),
              ),
              ButtonSegment(
                value: OutputMode.both,
                icon: Icon(Icons.layers_outlined),
                label: Text('Both'),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() {
              _mode = s.first;
              if (_mode == OutputMode.speech) _shown = null;
            }),
          ),
        ),
        if (_shown != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(20),
                color: TheiaColors.ink,
                child: Column(
                  children: [
                    Icon(_shownIcon, size: 96, color: Colors.white),
                    const SizedBox(height: 12),
                    Text(
                      _shown!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SectionLabel('Quick phrases'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.1,
            children: [
              for (final p in _phrases)
                OutlinedButton(
                  onPressed: () => _present(p.text, p.icon),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: TheiaColors.ink,
                    side: const BorderSide(color: TheiaColors.border),
                    padding: const EdgeInsets.all(8),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(p.icon, size: 26),
                      const SizedBox(height: 4),
                      Text(
                        p.text,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SectionLabel('Your sentence'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  textInputAction: TextInputAction.send,
                  decoration: const InputDecoration(
                    hintText: 'Type a sentence',
                  ),
                  onSubmitted: (v) => _present(v, _iconFor(v)),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () => _present(_ctrl.text, _iconFor(_ctrl.text)),
                child: const Text('Say'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
