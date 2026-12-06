import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import 'game_data.dart';
import 'voice_director.dart';

/// Every sound the game knows about. Drop a file with this name
/// (.wav, .mp3, .m4a, .ogg or .aac) into assets/audio/ and it plays.
/// Missing files are skipped silently.
enum Sfx {
  revolver('sfx_revolver'),
  burgerSplat('sfx_burger_splat'),
  ketchupClog('sfx_ketchup_clog'),
  bottleShake('sfx_bottle_shake'),
  splatReload('sfx_splat_reload'),
  wiperScrub('sfx_wiper_scrub'),
  saladFail('sfx_salad_fail'),
  highNoonWhistle('sfx_high_noon_whistle'),
  spatulaClang('sfx_spatula_clang'),
  siren('sfx_siren'),
  receiptPrint('sfx_receipt_print'),
  speakerCrackle('sfx_speaker_crackle'),
  speakerSigh('sfx_speaker_sigh'),
  freeze('sfx_freeze'),
  unplug('sfx_unplug'),
  alvieMeow('sfx_alvie_meow'),
  tipJar('sfx_tip_jar'),
  casingTink('sfx_casing_tink'),
  radioClick('sfx_radio_click'),
  westernWhistle('sfx_western_whistle'),
  recordScratch('sfx_record_scratch'),
  spaFlutes('sfx_spa_flutes'),
  pickleTaunt('sfx_pickle_taunt'),
  foilRip('sfx_foil_rip'),
  boxPop('sfx_box_pop'),
  propHit('sfx_prop_hit'),
  glassBreak('sfx_glass_break'),
  carHorn('sfx_car_horn'),
  coin('sfx_coin'),
  lindaMoo('sfx_moo'),
  lindaMooAnnoyed('sfx_moo_annoyed'),
  chew('sfx_chew'),
  hoofstep('sfx_hoofstep'),
  documentFound('sfx_document'),
  achievement('sfx_achievement'),
  // Moments that used to be silent
  miss('sfx_miss'),
  hatLost('sfx_hat_lost'),
  chomp('sfx_chomp'),
  gameOver('sfx_game_over'),
  waveClear('sfx_wave_clear'),
  bossDown('sfx_boss_down'),
  orderBell('sfx_order_bell'),
  whoosh('sfx_whoosh'),
  thud('sfx_thud'),
  crunch('sfx_crunch'),
  twigSnap('sfx_twig_snap'),
  sizzle('sfx_sizzle'),
  feverEnd('sfx_fever_end'),
  ranchSplat('sfx_ranch_splat'),
  kaChing('sfx_ka_ching'),
  wind('sfx_wind'),
  uiTap('sfx_ui_tap'),
  clockIn('sfx_clock_in'), // PULL UP TO THE WINDOW: a guitar sting
  vending('sfx_vending'),
  ufo('sfx_ufo'),
  metalHit('sfx_metal_hit'),
  woodBreak('sfx_wood_break'),
  tractorBeam('sfx_tractor_beam'),
  vendRattle('sfx_vend_rattle'),
  spark('sfx_spark'),
  // The saucer takes Linda; three tiny aliens fall out.
  ufoSuck('sfx_ufo_suck'),
  ufoSputter('sfx_ufo_sputter'),
  alienPop('sfx_alien_pop'),
  alienChatter('sfx_alien_chatter'),
  alienEep('sfx_alien_eep'),
  // Low-budget voice acting
  pattyYeehaw('vo_patty_yeehaw'),
  pattyEatMustard('vo_patty_eat_mustard'),
  karenManager('vo_karen_manager'),
  karenUnacceptable('vo_karen_unacceptable'),
  // Optional extra voice moments (voiced by tool/audio/make_voices.py)
  pattyBossKill('vo_patty_boss_kill'),
  pattyGameOver('vo_patty_game_over'),
  pattySalad('vo_patty_salad'),
  lindaClassified('vo_linda_classified'),
  // Alvie (male: a low, dry, unimpressed tomcat). Voiced offline with Piper;
  // a line with no voice gets a meow. See docs/VOICE_CREDITS.md.
  alvieStreak('vo_alvie_streak'),
  alvieNearDeath('vo_alvie_near_death'),
  alvieBoss('vo_alvie_boss'),
  alvieSalad('vo_alvie_salad'),
  alviePetted('vo_alvie_petted'),
  alvieUfo('vo_alvie_ufo'),
  alvieAccounting('vo_alvie_accounting');

  const Sfx(this.file);
  final String file;
}

/// How the game's audio sits with the rest of the phone (see [SoundManager.init]).
final AudioContext gameAudioContext = AudioContext(
  iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  android: const AudioContextAndroid(
    usageType: AndroidUsageType.game,
    contentType: AndroidContentType.sonification,
    audioFocus: AndroidAudioFocus.none,
  ),
);

class SoundManager implements VoiceOutput {
  SoundManager._();
  static final SoundManager instance = SoundManager._();

  static const musicFile = 'bgm_western_loop';

  /// Music for each part of the game (see YeehawGame._enter).
  static const titleMusic = 'bgm_title';

  /// The main menu's own theme ("Something's Up at the Drive-Thru"). It
  /// plays on the menu only, and eases in and out more slowly than the
  /// in-game track changes so leaving or returning never feels abrupt.
  static const menuMusic = 'bgm_menu';

  /// Crossfades that involve the menu theme: 24 steps x 50 ms = 1.2 s.
  static const menuFadeSteps = 24;
  static const menuFadeStepMs = 50;
  static const bossMusic = 'bgm_boss';
  static const nightMusic = 'bgm_night';
  String _track = titleMusic;

  /// The loop the game wants right now (tests: which part plays what).
  @visibleForTesting
  String get track => _track;
  String? _loadedTrack;
  static const feverMusicFile = 'sfx_banjo_hallucination';

  /// The loops a first night at the stand can play; on the web these are
  /// fetched right after the menu appears, and every other loop waits.
  @visibleForTesting
  static const firstShiftMusic = {
    musicFile,
    bossMusic,
    nightMusic,
    feverMusicFile,
    titleMusic,
  };
  static const _extensions = ['wav', 'mp3', 'm4a', 'ogg', 'aac'];

  final Map<String, Uint8List> _generated = {};
  late GameData _data;

  /// False until [init] has run (e.g. a pause before audio loads, or tests).
  bool _hasData = false;
  final Map<String, String> _paths =
      {}; // base name -> path relative to assets/
  final List<AudioPlayer> _voices = [];
  int _nextVoice = 0;
  final Set<AudioPlayer> _startingVoices = {};
  final math.Random _pitchRandom = math.Random();
  final Stopwatch _audioClock = Stopwatch()..start();
  final Map<Sfx, int> _lastPlayed = {};
  AudioPlayer? _music;
  AudioPlayer? _outgoingMusic;
  int _fadeGeneration = 0;
  int _gainGeneration = 0;
  double _appliedMusicGain = 0;
  double _appliedFeverGain = 0;
  bool _ducked = false;

  /// Music dips under a spoken punchline so the line always lands.
  bool _voiceDuck = false;

  /// How loud effects play while someone is speaking.
  static const sfxUnderVoiceGain = 0.6;
  double get _sfxUnderVoice => _voiceDuck ? sfxUnderVoiceGain : 1.0;
  int _voiceDuckGen = 0;
  double get _musicGain =>
      _data.musicVolume * (_ducked || _voiceDuck ? 0.2 : 0.6);

  /// The FEVER-DREAM banjo loop dips under voice lines too.
  double get _feverGain => _data.musicVolume * (_voiceDuck ? 0.25 : 0.7);

  /// True once a real recording exists for this voice line.
  bool hasVoice(Sfx sfx) => _source(sfx.file) != null;

  Future<void> _cancelFade() async {
    _fadeGeneration++;
    _gainGeneration++;
    final old = _outgoingMusic;
    _outgoingMusic = null;
    if (old != null) await old.dispose();
  }

  AudioPlayer? _fever;
  bool _musicWanted = false;
  bool _musicHeld = false; // stopMusic() (cutscenes) until startMusic()
  bool _suspended = false; // app in the background
  bool _feverOn = false;

  /// [assetList] is every asset path in the bundle (from the AssetManifest).
  Future<void> init(GameData data, Iterable<String> assetList) async {
    _data = data;
    _hasData = true;
    for (final path in assetList) {
      if (!path.startsWith('assets/audio/')) continue;
      final file = path.substring('assets/audio/'.length);
      final dot = file.lastIndexOf('.');
      if (dot <= 0) continue;
      if (!_extensions.contains(file.substring(dot + 1).toLowerCase())) {
        continue;
      }
      _paths[file.substring(0, dot)] = 'audio/$file';
    }
    data.addListener(_applyVolumes);
    // Original synthesized fallback audio; recorded assets override it.
    // (Voice lines are never faked with beeps: no file, no voice.)
    for (final name in [
      musicFile,
      feverMusicFile,
      ...Sfx.values.map((e) => e.file).where((f) => !f.startsWith('vo_')),
    ]) {
      if (!_paths.containsKey(name)) _generated[name] = _synthesize(name);
    }
    if (!enabled) return; // tests: no audio plugin
    // A game, not a music app: on iOS, respect the Ring/Silent switch and
    // mix with whatever the player is listening to (Apple's guidance for
    // games); on Android, play as game audio without grabbing audio focus
    // on every splat. Calls and backgrounding pause us via the app
    // lifecycle (see YeehawGame.appLifecycleChanged).
    try {
      await AudioPlayer.global.setAudioContext(gameAudioContext);
    } catch (_) {}
    // Preload every sound at boot so the first splat never stutters. (Not
    // the hundreds of voice lines: each loads the first time it's said.)
    // In a browser every byte is a download before the menu appears, so
    // there only the effects and the menu theme load up front; the other
    // music loops of the first shift follow in the background, its own
    // theme first. The later chapters' music loads when it first plays.
    final now = <String>[], later = <String>[];
    for (final e in _paths.entries) {
      if (e.key.startsWith('vo_') || e.key.startsWith('amb_')) continue;
      if (!kIsWeb || !_isLoop(e.key) || e.key == menuMusic) {
        now.add(e.value);
      } else if (firstShiftMusic.contains(e.key)) {
        later.add(e.value);
      }
    }
    try {
      await AudioCache.instance.loadAll(now);
    } catch (_) {}
    if (later.isNotEmpty) {
      final first = _paths[musicFile];
      if (first != null && later.remove(first)) later.insert(0, first);
      _prefetch(later);
    }
    try {
      _voicePlayer = AudioPlayer()..setReleaseMode(ReleaseMode.stop);
    } catch (_) {}
    try {
      _ambience = AudioPlayer()..setReleaseMode(ReleaseMode.loop);
    } catch (_) {}
    try {
      for (var i = 0; i < 8; i++) {
        _voices.add(AudioPlayer()..setReleaseMode(ReleaseMode.stop));
      }
    } catch (_) {
      _voices.clear();
    }
  }

  /// A music loop (as opposed to a short effect).
  static bool _isLoop(String name) =>
      name.startsWith('bgm_') || name == feverMusicFile;

  /// Web: fetch the remaining music one file at a time, after the menu is
  /// up, so it never competes with the first load. A loop that is needed
  /// before its turn simply loads when it starts.
  void _prefetch(List<String> paths) {
    Future<void>(() async {
      for (final p in paths) {
        try {
          await AudioCache.instance.load(p);
        } catch (_) {}
      }
    });
  }

  /// True only for a real recorded file (not the synthesized fallback).
  bool hasRecorded(Sfx sfx) => _paths.containsKey(sfx.file);

  bool has(String file) =>
      _paths.containsKey(file) || _generated.containsKey(file);
  Source? _source(String name) {
    final path = _paths[name];
    if (path != null) return AssetSource(path);
    final bytes = _generated[name];
    return bytes == null ? null : BytesSource(bytes, mimeType: 'audio/wav');
  }

  Uint8List _synthesize(String name) {
    const sr = 22050;
    final music = name == musicFile || name == feverMusicFile;
    final fever = name == feverMusicFile;
    final beat = fever ? 0.18 : 0.30;
    final duration = music ? beat * 32 : (name.contains('siren') ? 1.1 : 0.38);
    final count = (sr * duration).round();
    final bytes = ByteData(44 + count * 2);
    void tag(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    bytes.setUint32(4, 36 + count * 2, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little);
    bytes.setUint16(20, 1, Endian.little);
    bytes.setUint16(22, 1, Endian.little);
    bytes.setUint32(24, sr, Endian.little);
    bytes.setUint32(28, sr * 2, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    bytes.setUint32(40, count * 2, Endian.little);
    final rng = math.Random(name.codeUnits.fold<int>(0, (a, b) => a * 31 + b));
    const notes = [
      55,
      62,
      67,
      71,
      69,
      67,
      62,
      59,
      60,
      64,
      67,
      72,
      71,
      67,
      64,
      60,
      55,
      59,
      62,
      67,
      69,
      71,
      67,
      62,
      57,
      62,
      66,
      69,
      67,
      62,
      59,
      55,
    ];
    double hz(int n) => 440 * math.pow(2, (n - 69) / 12).toDouble();
    for (var i = 0; i < count; i++) {
      final t = i / sr;
      final noise = rng.nextDouble() * 2 - 1;
      double v;
      if (music) {
        final step = (t / beat).floor() % 32;
        final u = t % beat;
        final f = hz(notes[step] + (fever ? 12 : 0));
        final env = math.min(1.0, u * 300) * math.exp(-u * 12);
        final p = 2 * math.pi * f * u;
        final bass = hz(notes[(step ~/ 8) * 8] - 12);
        v =
            env *
            (0.36 * math.sin(p) +
                0.16 * math.sin(2 * p) +
                0.08 * math.sin(3 * p) +
                0.12 * math.sin(2 * math.pi * bass * u));
        if (fever) v = math.sin(v * 2.5) * 0.65;
      } else {
        final env = math.min(1.0, t * 500) * math.exp(-t * 9);
        final f = name.contains('meow')
            ? 650 - 900 * t
            : name.contains('siren')
            ? 700 + 250 * math.sin(t * 18)
            : name.contains('whistle')
            ? 1300 - 700 * t
            : name.contains('tink') ||
                  name.contains('clang') ||
                  name.contains('tip')
            ? 1250
            : name.contains('freeze')
            ? 1600 - 1800 * t
            : 180 - 220 * t;
        final noisy =
            name.contains('revolver') ||
            name.contains('splat') ||
            name.contains('rip') ||
            name.contains('scrub') ||
            name.contains('crackle') ||
            name.contains('shake') ||
            name.contains('print') ||
            name.contains('pop');
        v =
            env *
            (noisy
                ? 0.55 * noise + 0.25 * math.sin(2 * math.pi * f * t)
                : 0.45 * math.sin(2 * math.pi * f * t) +
                      0.12 * math.sin(4 * math.pi * f * t));
      }
      final fade = math.min(1.0, (count - i) / 100);
      bytes.setInt16(
        44 + i * 2,
        (v * fade * 28000).round().clamp(-32768, 32767).toInt(),
        Endian.little,
      );
    }
    return bytes.buffer.asUint8List();
  }

  /// [pan]: -1 (left) .. 1 (right), so a sound comes from where it happened.
  void play(Sfx sfx, {double volume = 1.0, double rate = 1.0, double pan = 0}) {
    if (_suspended) return;
    // Throttle: at most one of each sound every 60ms, so rapid thumb-tapping
    // can't distort or overrun Android's audio buffer.
    final now = _audioClock.elapsedMilliseconds;
    if (now - (_lastPlayed[sfx] ?? -1000) < 60) return;
    _lastPlayed[sfx] = now;
    final path = _source(sfx.file);
    if (path == null || _voices.isEmpty) return;
    final isVoice = sfx.file.startsWith('vo_');
    final channel = isVoice ? _data.voiceVolume : _data.sfxVolume;
    if (channel <= 0) return;
    if (!enabled) return;
    if (isVoice) _duckForVoice();
    AudioPlayer? selected;
    for (var i = 0; i < _voices.length; i++) {
      final candidate = _voices[_nextVoice++ % _voices.length];
      if (!_startingVoices.contains(candidate)) {
        selected = candidate;
        break;
      }
    }
    if (selected == null) return;
    final player = selected;
    _startingVoices.add(player);
    final gain = switch (sfx) {
      Sfx.revolver => 1.0, // the gun must hit harder than the music
      Sfx.casingTink || Sfx.hoofstep || Sfx.wind => 0.42,
      Sfx.burgerSplat || Sfx.propHit => 0.85,
      _ => 0.9,
    };
    final variation = switch (sfx) {
      Sfx.revolver ||
      Sfx.burgerSplat ||
      Sfx.propHit ||
      Sfx.casingTink => 0.96 + _pitchRandom.nextDouble() * 0.08,
      // Alvie is a big, unimpressed tomcat: his meow sits low.
      Sfx.alvieMeow => 0.82,
      _ => 1.0,
    };
    _safely(() async {
      try {
        await player.stop();
        if (_suspended) return;
        await player.setPlaybackRate(
          (rate * variation).clamp(0.5, 2.0).toDouble(),
        );
        if (_suspended) return;
        try {
          await player.setBalance(pan.clamp(-1.0, 1.0).toDouble());
        } catch (_) {
          // Some platforms can't pan: the sound plays centred.
        }
        if (_suspended) return;
        await player.play(
          path,
          // Effects step back under a character's line (music dips more).
          volume: (volume * channel * gain * (isVoice ? 1 : _sfxUnderVoice))
              .clamp(0.0, 1.0),
        );
      } finally {
        _startingVoices.remove(player);
      }
    });
  }

  void startMusic() {
    _musicWanted = true;
    _musicHeld = false;
    if (_suspended) return;
    final file = _paths.containsKey(_track) ? _track : musicFile;
    final path = _source(file);
    if (path == null) return;
    _safely(() async {
      if (_loadedTrack == file && _music?.state == PlayerState.playing) return;
      await _cancelFade();
      if (_suspended || _musicHeld || _feverOn) return;
      if (file != (_paths.containsKey(_track) ? _track : musicFile)) return;
      final generation = _fadeGeneration;
      final old = _music;
      if (old == null ||
          old.state != PlayerState.playing ||
          _loadedTrack == file) {
        _music ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
        final player = _music!;
        // The menu theme eases in from silence; other loops start as before.
        final ease = file == menuMusic;
        _appliedMusicGain = ease ? 0 : _musicGain;
        await player.play(path, volume: _appliedMusicGain);
        _loadedTrack = file;
        if (await _holdIfSilenced(player)) return;
        if (ease) await _fadeIn(player, generation);
        return;
      }
      // Fade the old loop out from wherever it is now (it may itself have
      // been mid-fade), so an interrupted crossfade never jumps up first.
      final oldFrom = _appliedMusicGain;
      final menu = file == menuMusic || _loadedTrack == menuMusic;
      final steps = menu ? menuFadeSteps : 10;
      final stepMs = menu ? menuFadeStepMs : 45;
      final incoming = AudioPlayer();
      _outgoingMusic = old;
      _music = incoming;
      _loadedTrack = file;
      await incoming.setReleaseMode(ReleaseMode.loop);
      if (generation != _fadeGeneration) return;
      await incoming.play(path, volume: 0);
      if (await _holdIfSilenced(incoming)) {
        await old.pause();
        return;
      }
      for (var step = 1; step <= steps; step++) {
        await Future<void>.delayed(Duration(milliseconds: stepMs));
        if (generation != _fadeGeneration ||
            _suspended ||
            _musicHeld ||
            _feverOn) {
          return;
        }
        final t = step / steps;
        final mix = t * t * (3 - 2 * t);
        _appliedMusicGain = _musicGain * mix;
        await incoming.setVolume(_appliedMusicGain);
        if (generation != _fadeGeneration) return;
        await old.setVolume(oldFrom * (1 - mix));
      }
      if (generation == _fadeGeneration) {
        _outgoingMusic = null;
        await old.dispose();
      }
    });
  }

  /// Switches the background loop (title / main / boss / night). Fever and
  /// cutscenes take priority; the new track starts when they end.
  void setTrack(String file) {
    if (_track == file) return;
    _track = file;
    if (!_musicWanted || _musicHeld || _suspended || _feverOn) return;
    startMusic();
  }

  /// FEVER-DREAM: switch to the distorted banjo solo, or speed up the loop if it's missing.
  void setFever(bool on) {
    if (on == _feverOn) return;
    _feverOn = on;
    if (!_musicWanted) return;
    final feverPath = _source(feverMusicFile);
    _safely(() async {
      if (on) {
        await _cancelFade();
        if (_suspended || _musicHeld) return;
        if (feverPath != null) {
          await _music?.pause();
          _fever ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
          _appliedFeverGain = _feverGain;
          await _fever!.play(feverPath, volume: _appliedFeverGain);
          if (!_feverOn) {
            await _fever!.stop(); // the fever ended while it was starting
          } else {
            await _holdIfSilenced(_fever);
          }
        } else {
          await _music?.setPlaybackRate(1.45);
        }
      } else {
        await _fever?.stop();
        await _music?.setPlaybackRate(1.0);
        final wanted = _paths.containsKey(_track) ? _track : musicFile;
        if (_loadedTrack != wanted) {
          startMusic(); // the track changed during the fever (e.g. a boss)
        } else if (_music != null &&
            _music!.state != PlayerState.playing &&
            _data.musicVolume > 0) {
          _appliedMusicGain = _musicGain; // keep later ramps in step
          await _music!.setVolume(_appliedMusicGain);
          if (_suspended || _musicHeld || _feverOn) return;
          await _music!.resume();
        }
      }
    });
  }

  /// Back to normal: fever banjo off, main loop at 1.0x speed.
  void resetMusic() {
    _feverOn = false;
    _safely(() async {
      await _cancelFade();
      await _music?.setVolume(_musicGain);
      await _fever?.stop();
      await _music?.setPlaybackRate(1.0);
    });
  }

  /// Dead silence (the victory cutscene).
  /// App backgrounded: pause every loop and cut any one-shot mid-play.
  void suspend() {
    if (_suspended) return;
    _suspended = true;
    _safely(() async {
      await _cancelFade();
      await _music?.pause();
      await _fever?.pause();
      for (final v in _voices) {
        await v.stop();
      }
      await _voicePlayer?.stop();
      await _ambience?.pause();
    });
  }

  /// Web only: on the browser, each player gets its own Web Audio context
  /// the first time it is given a sound. Music and taps start theirs inside
  /// a tap, but the voice channel, the ambience bed and some effects are
  /// first started by the game clock, and iOS Safari leaves a context
  /// started outside a tap suspended: the line "plays" in silence, with no
  /// error. So the first few taps (and the first taps after coming back
  /// from the background) play a sliver of silence on each of those
  /// players, inside the tap, which starts their contexts for good.
  int _primeTaps = 0;
  static const _primeTapsWanted = 6; // down and up of the first taps
  void primeAudio() {
    if (!kIsWeb || !enabled) return;
    _unblockMusic();
    if (_primeTaps >= _primeTapsWanted) return;
    _primeTaps++;
    final silence = BytesSource(_silence, mimeType: 'audio/wav');
    for (final p in [?_voicePlayer, ?_ambience, ..._voices]) {
      _safely(() async {
        if (p.state == PlayerState.playing) return; // already running
        await p.play(silence, volume: 0);
      });
    }
  }

  /// Web only: the menu theme is asked for as the game loads, before any
  /// tap, and browsers (iOS Safari, Chrome on Android) refuse to start
  /// audio then. The refused play() throws, so the track is never marked
  /// loaded. On the next tap, start it again from inside the tap. One
  /// music player only, and nothing happens once the loop is running, so
  /// this can never start a second copy.
  AudioPlayer? _unblocking;
  void _unblockMusic() {
    if (!_hasData ||
        !_musicWanted ||
        _musicHeld ||
        _suspended ||
        _feverOn ||
        _outgoingMusic != null) {
      return;
    }
    final file = _paths.containsKey(_track) ? _track : musicFile;
    final m = _music;
    if (m != null && _loadedTrack == file && m.state == PlayerState.playing) {
      return; // already playing
    }
    if (m != null && _loadedTrack == file && m.state == PlayerState.paused) {
      return; // paused on purpose (unsuspend brings it back)
    }
    if (m != null && m == _unblocking) return; // this tap's start is under way
    final path = _source(file);
    if (path == null) return;
    // A fresh player, made inside the tap. The refused one's Web Audio
    // context was created outside a tap, and iOS Safari keeps such a
    // context suspended for good: reusing it would "play" in silence.
    final refused = _music;
    final player = AudioPlayer()..setReleaseMode(ReleaseMode.loop);
    _music = player;
    if (refused != null) _safely(refused.dispose);
    _unblocking = player;
    _safely(() async {
      final generation = ++_fadeGeneration;
      // Starts silent and eases up: no sudden blast on the first tap.
      _appliedMusicGain = 0;
      try {
        await player.play(path, volume: 0);
      } finally {
        if (_unblocking == player) _unblocking = null;
      }
      if (_music != player) return;
      _loadedTrack = file;
      if (await _holdIfSilenced(player)) return;
      await _fadeIn(player, generation);
    });
  }

  /// Eases [player] from silence up to the music volume over ~1.2 s.
  Future<void> _fadeIn(AudioPlayer player, int generation) async {
    for (var step = 1; step <= menuFadeSteps; step++) {
      await Future<void>.delayed(const Duration(milliseconds: menuFadeStepMs));
      if (generation != _fadeGeneration ||
          _music != player ||
          _suspended ||
          _musicHeld ||
          _feverOn) {
        return;
      }
      final t = step / menuFadeSteps;
      _appliedMusicGain = _musicGain * t * t * (3 - 2 * t);
      await player.setVolume(_appliedMusicGain);
    }
  }

  /// 50 ms of silence, 8 kHz mono 16-bit WAV.
  static final Uint8List _silence = () {
    const sr = 8000, n = 400;
    final b = ByteData(44 + n * 2);
    void str(int at, String t) {
      for (var i = 0; i < t.length; i++) {
        b.setUint8(at + i, t.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    b.setUint32(4, 36 + n * 2, Endian.little);
    str(8, 'WAVEfmt ');
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little);
    b.setUint16(22, 1, Endian.little);
    b.setUint32(24, sr, Endian.little);
    b.setUint32(28, sr * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    str(36, 'data');
    b.setUint32(40, n * 2, Endian.little);
    return b.buffer.asUint8List();
  }();

  /// App foregrounded: bring back whichever loop was playing (if any).
  void unsuspend() {
    if (!_suspended) return;
    _suspended = false;
    _primeTaps = 0; // the browser may have suspended them again
    _resumeAmbience();
    if (!_musicWanted || _musicHeld) return;
    _safely(() async {
      if (_feverOn && _fever != null) {
        if (_suspended) return; // backgrounded again already
        await _fever!.resume();
      } else if (_music != null) {
        if (_loadedTrack != (_paths.containsKey(_track) ? _track : musicFile) ||
            _music!.state == PlayerState.stopped) {
          startMusic();
        } else {
          _appliedMusicGain = _musicGain; // keep later ramps in step
          await _music!.setVolume(_appliedMusicGain);
          if (_suspended || _musicHeld) return; // backgrounded again already
          await _music!.resume();
        }
      } else {
        startMusic();
      }
    });
  }

  // ---- Location ambience: a quiet bed under everything ----

  AudioPlayer? _ambience;
  String? _ambienceFile;
  int _ambienceGen = 0;
  double _ambienceLevel = 0;

  /// How loud the bed sits, relative to the SFX volume.
  static const ambienceGain = 0.45;

  double get _ambienceTarget =>
      (_data.sfxVolume * ambienceGain).clamp(0.0, 1.0).toDouble();

  /// Fades to the bed for [file] (amb_desert, amb_gas, amb_fair, amb_night),
  /// or to silence for null. Missing files just mean no bed.
  void setAmbience(String? file) {
    if (file == _ambienceFile) return;
    _ambienceFile = file;
    final player = _ambience;
    if (player == null || !enabled) return;
    final gen = ++_ambienceGen;
    _safely(() async {
      // Out with the old (a short fade, never a cut)...
      final from = _ambienceLevel;
      for (var i = 1; i <= 8 && from > 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        if (gen != _ambienceGen) return;
        _ambienceLevel = from * (1 - i / 8);
        await player.setVolume(_ambienceLevel);
      }
      await player.stop();
      final source = file == null ? null : _source(file);
      if (source == null || gen != _ambienceGen || _suspended) return;
      // ...and in with the new, slowly.
      _ambienceLevel = 0;
      await player.play(source, volume: 0);
      for (var i = 1; i <= 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        if (gen != _ambienceGen) return;
        _ambienceLevel = _ambienceTarget * i / 20;
        await player.setVolume(_ambienceLevel);
      }
    });
  }

  void _resumeAmbience() {
    final player = _ambience;
    if (player == null || _ambienceFile == null) return;
    _safely(() async {
      if (_suspended) return;
      _ambienceLevel = _ambienceTarget;
      await player.setVolume(_ambienceLevel);
      await player.resume();
    });
  }

  void stopMusic() {
    _musicHeld = true;
    _safely(() async {
      await _cancelFade();
      await _fever?.stop();
      await _music?.pause();
    });
  }

  void duckMusic(bool ducked) {
    _ducked = ducked;
    _rampGains();
  }

  /// The one channel every character speaks on (see VoiceDirector): a new
  /// line always replaces the last, so voices can't overlap.
  AudioPlayer? _voicePlayer;
  int _voiceGen = 0;

  @override
  void playVoice(String file, Duration length) {
    final source = _source(file);
    final player = _voicePlayer;
    final gen = ++_voiceGen;
    if (source == null || player == null || !enabled || _suspended) return;
    if (_data.voiceVolume <= 0) return;
    _duckForVoice(length + const Duration(milliseconds: 300));
    _safely(() async {
      await player.stop();
      if (gen != _voiceGen || _suspended) return;
      await player.setPlaybackRate(1.0);
      await player.play(source, volume: _data.voiceVolume.clamp(0.0, 1.0));
    });
  }

  @override
  void stopVoice() {
    final gen = ++_voiceGen;
    final player = _voicePlayer;
    if (player == null || !enabled) return;
    _safely(() async {
      if (gen == _voiceGen) await player.stop();
    });
    // The music comes back up shortly after the voice is cut off.
    _duckForVoice(const Duration(milliseconds: 250));
  }

  /// Dips the music under a voice line for [length] (about 1.8 s for a
  /// one-shot), then brings it back.
  void _duckForVoice([Duration length = const Duration(milliseconds: 1800)]) {
    final gen = ++_voiceDuckGen;
    _voiceDuck = true;
    _rampGains();
    Future<void>.delayed(length, () {
      if (gen != _voiceDuckGen) return;
      _voiceDuck = false;
      _rampGains();
    });
  }

  void _applyVolumes() {
    _rampGains();
    final bed = _ambience;
    if (bed == null || _ambienceFile == null || _suspended || !enabled) return;
    _ambienceLevel = _ambienceTarget;
    _safely(() => bed.setVolume(_ambienceLevel));
  }

  // Short gain ramps avoid abrupt volume jumps under dialogue or settings changes.
  void _rampGains() {
    final generation = ++_gainGeneration;
    if (!_hasData || _suspended || _musicHeld || _outgoingMusic != null) {
      return;
    }
    final music = _music;
    final fever = _fever;
    final fromMusic = _appliedMusicGain;
    final fromFever = _appliedFeverGain;
    final toMusic = _musicGain;
    final toFever = _feverGain;
    _safely(() async {
      for (var step = 1; step <= 6; step++) {
        if (generation != _gainGeneration ||
            _suspended ||
            _musicHeld ||
            _outgoingMusic != null) {
          return;
        }
        final t = step / 6;
        _appliedMusicGain = fromMusic + (toMusic - fromMusic) * t;
        _appliedFeverGain = fromFever + (toFever - fromFever) * t;
        await music?.setVolume(_appliedMusicGain);
        if (generation != _gainGeneration) return;
        await fever?.setVolume(_appliedFeverGain);
        if (step < 6) {
          await Future<void>.delayed(const Duration(milliseconds: 24));
        }
      }
    });
  }

  /// False in widget tests, where the audio plugin doesn't exist.
  static bool enabled = true;

  /// Starting playback is a slow platform call, and these calls aren't
  /// serialized: the app can be backgrounded (or a cutscene can stop the
  /// music) while it is in flight, and the pause that ran meanwhile would be
  /// undone when play() finishes. Re-check afterwards and pause if so.
  /// Returns true when it paused.
  Future<bool> _holdIfSilenced(AudioPlayer? p) async {
    if (p == null || !(_suspended || _musicHeld)) return false;
    await p.pause();
    return true;
  }

  void _safely(Future<void> Function() action) {
    if (!enabled) return;
    action().catchError((Object _) {});
  }
}
