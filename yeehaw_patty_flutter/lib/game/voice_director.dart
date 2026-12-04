// One voice at a time.
//
// Every speech bubble Alvie, Patty or Linda shows is voiced from the bank
// (voice_bank.dart, generated offline by tool/audio/make_voices.py). The
// director owns the single voice channel:
//
// - A new bubble stops whatever was being said, so two voices never
//   overlap; and everyone else waits for a voice to finish (see
//   [speaking]), so a line is only ever cut short on purpose.
// - Shouts that have no bubble ("YEE-HAW.") and the aliens' gibberish only
//   speak into silence.
// - The music dips for exactly as long as the clip runs.
// - Lines come in takes: the shift wears on the voices (Alvie gets wearier,
//   Patty more unhinged, Linda flatter still), a repeated line gets the
//   other take, and the same line is never voiced twice within a short
//   while: the bubble shows on its own instead.

import 'dart:math' as math;

import 'banter.dart';
import 'voice_bank.dart';

/// What the director needs from the audio layer (the real one is
/// SoundManager; tests can watch the calls).
abstract class VoiceOutput {
  void playVoice(String file, Duration length);
  void stopVoice();
}

class VoiceDirector {
  VoiceDirector(this.out, {math.Random? rng}) : _rng = rng ?? math.Random();

  final VoiceOutput out;
  final math.Random _rng;

  /// The same line isn't voiced again within this many seconds.
  static const repeatGap = 30.0;

  /// From this wave on, lines use their late-shift take.
  static const lateShiftWave = 6;

  static String normalize(String text) =>
      text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static String key(Speaker speaker, String text) =>
      '${speaker.name}|${normalize(text)}';

  /// The takes recorded for this line (empty: it has no voice).
  static List<String> takesFor(Speaker speaker, String text) =>
      voiceLines[key(speaker, text)] ?? const [];

  /// How long this line's longest take runs (0 if it has no voice), so a
  /// bubble can stay up until the voice has finished.
  static double secondsFor(Speaker speaker, String text) {
    var ms = 0;
    for (final f in takesFor(speaker, text)) {
      ms = math.max(ms, voiceClipMs[f] ?? 0);
    }
    return ms / 1000;
  }

  /// How long a vo_ file runs, in seconds (0 if unknown).
  static double fileSeconds(String file) => (voiceClipMs[file] ?? 0) / 1000;

  double _clock = 0;

  /// The clip playing now, and how long it has left.
  String? current;
  double _left = 0;

  /// The bubble [current] belongs to (null: a shout or alien gibberish).
  String? _owner;

  final Map<String, double> _lastVoiced = {};
  final Map<String, int> _lastTake = {};
  final Set<String> _showing = {};
  String? _lastGibberish;

  /// Someone is being heard right now.
  bool get speaking => _left > 0;

  /// A clip with no bubble (a shout, the aliens): the conversation waits.
  bool get holdsTheFloor => speaking && _owner == null;

  /// Whether [speaker] is being heard saying [text] right now.
  bool isVoicing(Speaker speaker, String? text) =>
      speaking && text != null && _owner == key(speaker, text);

  /// A new run: everything may be said again.
  void reset() {
    stop();
    _lastVoiced.clear();
    _lastTake.clear();
    _showing.clear();
  }

  void stop() {
    if (current != null) out.stopVoice();
    current = null;
    _owner = null;
    _left = 0;
  }

  /// Every frame, with the bubbles on screen right now. Returns the bubbles
  /// that just appeared and got a voice, with how long their voice runs.
  Map<Speaker, double> update(
    double dt,
    Map<Speaker, String> bubbles, {
    required int wave,
  }) {
    _clock += dt;
    if (_left > 0) {
      _left -= dt;
      if (_left <= 0) {
        current = null;
        _owner = null;
      }
    }
    final now = {for (final e in bubbles.entries) key(e.key, e.value)};
    // (A clip finishes its sentence even if its speaker wanders off.)
    final started = <Speaker, double>{};
    for (final e in bubbles.entries) {
      final k = key(e.key, e.value);
      if (_showing.contains(k)) continue;
      final seconds = _voiceLine(e.key, e.value, k, wave);
      if (seconds > 0) started[e.key] = seconds;
    }
    _showing
      ..clear()
      ..addAll(now);
    return started;
  }

  double _voiceLine(Speaker speaker, String text, String k, int wave) {
    final takes = takesFor(speaker, text);
    if (takes.isEmpty) return 0;
    final last = _lastVoiced[k];
    if (last != null && _clock - last < repeatGap) return 0;
    var take = takes.length > 1 && wave >= lateShiftWave ? 1 : 0;
    // Heard this one already this run: the other delivery.
    if (takes.length > 1 && _lastTake[k] == take) take = 1 - take;
    final file = takes[take];
    _lastVoiced[k] = _clock;
    _lastTake[k] = take;
    _play(file, owner: k);
    return _left;
  }

  /// A cutscene line, now: whatever was playing stops first, so lines
  /// never overlap. Returns how long it runs (0 if it has no recording).
  double sayNow(Speaker speaker, String text) {
    final takes = takesFor(speaker, text);
    if (takes.isEmpty) {
      stop();
      return 0;
    }
    _play(takes.first, owner: key(speaker, text));
    return _left;
  }

  /// A shout with no bubble (Patty's "YEE-HAW."). Only into silence: it
  /// never talks over a line, a bubble or another shout.
  bool shout(String file) {
    if (speaking || _showing.isNotEmpty) return false;
    if (!voiceClipMs.containsKey(file)) return false;
    _play(file);
    return true;
  }

  /// The aliens chatter (gibberish) or squeak, if nobody else is talking.
  bool alien({bool squeak = false}) {
    if (speaking || _showing.isNotEmpty) return false;
    final pool = squeak ? alienSqueaks : alienGibberish;
    if (pool.isEmpty) return false;
    var file = pool[_rng.nextInt(pool.length)];
    if (file == _lastGibberish && pool.length > 1) {
      file = pool[(pool.indexOf(file) + 1) % pool.length];
    }
    _lastGibberish = file;
    _play(file);
    return true;
  }

  void _play(String file, {String? owner}) {
    if (current != null) out.stopVoice();
    final ms = voiceClipMs[file] ?? 0;
    current = file;
    _owner = owner;
    _left = ms / 1000;
    out.playVoice(file, Duration(milliseconds: ms));
  }
}
