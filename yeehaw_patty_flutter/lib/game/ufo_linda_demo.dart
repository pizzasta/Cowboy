// The "UFO takes Linda" QA scene as a fixed script on the game clock.
//
// It used to be two wall-clock timers: if anything was off at the moment the
// second one fired (Linda mid-cameo, off screen, the encounter paused), the
// UFO quietly never came. Now each beat waits for the one before it, puts the
// stage right if needed, and says out loud what it is waiting on.

/// Where the scene has got to.
enum UfoDemoPhase {
  /// Waiting for the first laid-out frame to bring Linda on.
  staging,

  /// Linda strolls in.
  stroll,

  /// She stops and complains to the camera.
  complain,

  /// Trying to launch the UFO (retries every frame until it goes).
  launching,

  /// The saucer is out and the beam is on her.
  abduction,

  /// The tiny aliens are out.
  aliens,

  /// Everyone has gone home.
  done,

  /// The UFO could not be launched in time; [UfoLindaDemo.log] says why.
  failed,
}

class UfoLindaDemo {
  /// Game seconds at which Linda stops to complain, and the UFO comes.
  static const complainAt = 4.0;
  static const launchAt = 6.0;

  /// How long launching may keep retrying before the scene reports failure.
  static const launchGrace = 6.0;

  /// How long the saucer may take, once launched, before the tiny aliens
  /// must be out (the slow comedy beat is ~9 s; this is generous).
  static const aliensWithin = 20.0;

  UfoDemoPhase phase = UfoDemoPhase.staging;

  /// Game seconds since the scene started (not wall clock: pauses hold it).
  double t = 0;

  /// Game seconds when the UFO actually launched.
  double? launchedAt;

  /// What happened, in order: for the console and for tests.
  final List<String> log = [];

  String? _lastWait;

  bool get finished =>
      phase == UfoDemoPhase.done || phase == UfoDemoPhase.failed;

  void note(String message) {
    log.add('${t.toStringAsFixed(1)}s $message');
  }

  /// Notes what the launch is waiting on, once per distinct reason.
  /// True when the reason is new.
  bool waitingOn(String reason) {
    if (reason == _lastWait) return false;
    _lastWait = reason;
    note('waiting: $reason');
    return true;
  }
}
