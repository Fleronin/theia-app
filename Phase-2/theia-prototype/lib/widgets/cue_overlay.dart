// Shows vibration cues on screen, since the emulator cannot vibrate.
// The pill fills blue during each "buzz" of the pattern.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/feedback_service.dart';
import '../theme.dart';

class CueOverlay extends StatelessWidget {
  const CueOverlay({super.key});

  IconData _icon(CueType c) => switch (c) {
    CueType.left => Icons.turn_left,
    CueType.right => Icons.turn_right,
    CueType.floorChange => Icons.elevator_outlined,
    CueType.hazard => Icons.warning_amber_rounded,
    CueType.arrived => Icons.flag_outlined,
    CueType.alert => Icons.emergency_outlined,
    CueType.start => Icons.play_arrow,
    CueType.straight => Icons.straight,
  };

  @override
  Widget build(BuildContext context) {
    final feedback = context.read<FeedbackService>();
    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: kToolbarHeight + 8),
            child: ValueListenableBuilder<VisualCue?>(
              valueListenable: feedback.visualCue,
              builder: (context, cue, _) {
                return AnimatedOpacity(
                  opacity: cue == null ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: cue == null ? const SizedBox.shrink() : _pill(cue),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(VisualCue cue) {
    final on = cue.pulseOn;
    final fg = on ? Colors.white : TheiaColors.blue;
    return Semantics(
      liveRegion: true,
      label: 'Vibration: ${cue.cue.label}, ${cue.patternName}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? TheiaColors.blue : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: TheiaColors.blue, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.vibration, size: 18, color: fg),
              const SizedBox(width: 6),
              Icon(_icon(cue.cue), size: 18, color: fg),
              const SizedBox(width: 8),
              Text(
                '${cue.cue.label} · ${cue.patternName}',
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
