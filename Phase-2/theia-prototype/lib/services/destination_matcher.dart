// Matches spoken or typed destinations to rooms (Vision feature 3, FR6).
//
// Clear input starts a route directly. Unclear input returns the three
// closest destinations so the user can pick one or repeat (FRI6 option 3).

import 'dart:math' as math;

import '../models/models.dart';

class DestinationMatch {
  final MapNode node;
  final double score; // 0..1
  const DestinationMatch(this.node, this.score);
}

class MatchResult {
  final String normalized;
  final List<DestinationMatch> top; // up to 3, best first
  final bool confident;
  const MatchResult(this.normalized, this.top, this.confident);
}

class DestinationMatcher {
  static const _fillers = {
    'take',
    'me',
    'go',
    'the',
    'i',
    'want',
    'need',
    'please',
    'navigate',
    'find',
    'where',
    'is',
    'a',
    'an',
    'get',
    'directions',
    'route',
    'can',
    'you',
    'guide',
    'lead',
    'would',
    'like',
    'and',
    'of',
    'show',
    'way',
    'to',
    'for',
    'at',
  };

  static const _digitWords = {
    'zero': '0',
    'oh': '0',
    'o': '0',
    'one': '1',
    'two': '2',
    'too': '2',
    'three': '3',
    'four': '4',
    'five': '5',
    'six': '6',
    'seven': '7',
    'eight': '8',
    'nine': '9',
  };

  /// Lowercase, drop punctuation and filler, turn spoken digits into numbers
  /// ("two oh four" -> "204", "two hundred four" -> "204").
  static String normalize(String input) {
    final tokens = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

    final out = <String>[];
    var digits = '';
    void flush() {
      if (digits.isNotEmpty) out.add(digits);
      digits = '';
    }

    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (_digitWords.containsKey(t) && !(t == 'o' && digits.isEmpty)) {
        digits += _digitWords[t]!;
      } else if (RegExp(r'^\d+$').hasMatch(t)) {
        digits += t;
      } else if (t == 'hundred' && digits.length == 1) {
        // "two hundred [and] four" -> 204 ; "two hundred" -> 200
        var j = i + 1;
        if (j < tokens.length && tokens[j] == 'and') j++;
        final next = j < tokens.length ? tokens[j] : null;
        final d = next == null
            ? null
            : (_digitWords[next] ??
                  (RegExp(r'^\d$').hasMatch(next) ? next : null));
        if (d != null) {
          digits += '0$d';
          i = j;
        } else {
          digits += '00';
        }
      } else {
        flush();
        if (!_fillers.contains(t)) out.add(t);
      }
    }
    flush();
    return out.join(' ');
  }

  static int _lev(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        cur[j] = math.min(
          math.min(cur[j - 1] + 1, prev[j] + 1),
          prev[j - 1] + cost,
        );
      }
      prev = cur;
    }
    return prev[b.length];
  }

  static double _similarity(String q, String c) {
    if (q.isEmpty || c.isEmpty) return 0;
    if (q == c) return 1;
    final padded = ' $q ';
    if (padded.contains(' $c ')) return 0.95;

    final lev = 1 - _lev(q, c) / math.max(q.length, c.length);

    final qt = q.split(' ').toSet(), ct = c.split(' ').toSet();
    // Fuzzy token overlap: each candidate token matched to its best query token.
    var tokenScore = 0.0;
    for (final t in ct) {
      var best = 0.0;
      for (final u in qt) {
        final s = 1 - _lev(t, u) / math.max(t.length, u.length);
        if (s > best) best = s;
      }
      tokenScore += best;
    }
    tokenScore /= ct.length;
    // Penalise when the query has many extra words.
    final coverage = math.min(1.0, ct.length / qt.length);
    final overlap = tokenScore * (0.75 + 0.25 * coverage);

    return math.max(lev, overlap * 0.92);
  }

  static MatchResult match(String input, List<MapNode> rooms) {
    final q = normalize(input);
    if (q.isEmpty || rooms.isEmpty) return MatchResult(q, const [], false);

    final queryNumbers = RegExp(r'\d+')
        .allMatches(q)
        .map((m) => m.group(0)!)
        .toSet();

    final scored = <DestinationMatch>[];
    for (final room in rooms) {
      var best = 0.0;
      for (final text in [room.name, ...room.aliases]) {
        final c = normalize(text);
        var s = _similarity(q, c);
        final roomNumbers = RegExp(r'\d+')
            .allMatches(c)
            .map((m) => m.group(0)!)
            .toSet();
        if (queryNumbers.isNotEmpty && roomNumbers.isNotEmpty) {
          // A spoken room number is decisive: same number = strong match,
          // different number = weak match even if the text looks similar.
          s = roomNumbers.any(queryNumbers.contains)
              ? math.max(s, 0.97)
              : math.min(s, 0.6);
        }
        best = math.max(best, s);
      }
      scored.add(DestinationMatch(room, best));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    final top = scored.take(3).toList();
    final confident =
        top.first.score >= 0.85 &&
        (top.length < 2 || top.first.score - top[1].score >= 0.15);
    return MatchResult(q, top, confident);
  }
}
