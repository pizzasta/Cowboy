// One conversation at a time.
//
// Alvie, Patty and Linda share a single "floor": a line only starts once the
// last one has finished and a short, natural pause has passed. Exchanges stay
// in order; a line that has waited too long (the fight got busy) is dropped
// along with the rest of its exchange, so nobody answers a joke nobody heard.

import 'dart:math' as math;

import 'voice_director.dart';

enum Speaker { alvie, patty, linda }

/// How much a line matters. Warnings talk over combat; chatter waits for a
/// lull, and story beats wait a little longer before giving up.
enum BanterPriority { chatter, story, warning }

class BanterLine {
  BanterLine(
    this.speaker,
    this.text, {
    this.priority = BanterPriority.story,
    this.patience = 6,
    this.hold,
  });

  final Speaker speaker;
  final String text;
  final BanterPriority priority;

  /// Seconds it may wait for the floor before it's dropped.
  double patience;

  /// Seconds on screen (null: worked out from its length).
  final double? hold;

  /// Lines of one exchange share a group: if one is dropped, the rest go too.
  int group = 0;

  /// On screen long enough to read, and to hear out its voice in full (so
  /// the next speaker never talks over it).
  double get duration => math.max(
    hold ?? (1.6 + text.length * 0.045).clamp(1.8, 3.6).toDouble(),
    voiced ? VoiceDirector.secondsFor(speaker, text) + 0.25 : 0,
  );

  /// Whether its recorded voice counts toward [duration].
  static bool voiced = true;
}

class Banter {
  Banter({math.Random? rng}) : _rng = rng ?? math.Random();

  final math.Random _rng;
  final List<BanterLine> _queue = [];
  int _groups = 0;

  /// The line being said right now, and how long it has left.
  BanterLine? current;
  double _left = 0;

  /// The pause before the next line may start.
  double _gap = 0;

  /// Anyone talking, or about to.
  bool get busy => current != null || _gap > 0;
  bool get idle => !busy && _queue.isEmpty;
  int get pending => _queue.length;

  /// Queues one line.
  void say(BanterLine line) {
    line.group = ++_groups;
    _queue.add(line);
  }

  /// Queues a back-and-forth, said in order.
  void exchange(List<BanterLine> lines) {
    final g = ++_groups;
    for (final l in lines) {
      l.group = g;
      _queue.add(l);
    }
  }

  /// Ends the current line now (a scene was cut short, the run ended).
  void clear() {
    _queue.clear();
    current = null;
    _left = 0;
    _gap = 0;
  }

  /// Advances by [dt]. [blocked]: something else owns the screen's voice
  /// (the intercom, an announcement): nobody starts talking. [intensity]:
  /// 0 calm, 1 busy (no idle chatter), 2 intense (warnings only). Returns a
  /// line the moment it starts.
  BanterLine? update(double dt, {bool blocked = false, int intensity = 0}) {
    if (current != null) {
      _left -= dt;
      if (_left <= 0) {
        final ended = current!;
        current = null;
        // A beat between lines; a touch longer when the speaker changes,
        // like someone thinking of a comeback.
        final next = _queue.isEmpty ? null : _queue.first;
        final turn = next != null && next.speaker != ended.speaker;
        _gap = (turn ? 0.55 : 0.35) + _rng.nextDouble() * 0.35;
      }
      return null;
    }
    if (_gap > 0) {
      _gap -= dt;
      if (_gap > 0) return null;
    }
    // Waiting lines lose patience; a dropped line takes its exchange with it.
    for (final l in _queue) {
      l.patience -= dt;
    }
    final dropped = {
      for (final l in _queue)
        if (l.patience <= 0) l.group,
    };
    if (dropped.isNotEmpty) {
      _queue.removeWhere((l) => dropped.contains(l.group));
    }
    if (_queue.isEmpty || blocked) return null;
    // Warnings jump the queue; everything else keeps its order.
    var i = _queue.indexWhere((l) => l.priority == BanterPriority.warning);
    if (i < 0) {
      if (_queue.first.priority.index < intensity) return null;
      i = 0;
    }
    final line = _queue.removeAt(i);
    current = line;
    _left = line.duration;
    return line;
  }
}
