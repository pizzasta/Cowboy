// The voice acting: every bubble has a voice, one voice at a time, the music
// steps aside, and the lines don't wear thin.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/alvie_dialogue.dart';
import 'package:yeehaw_patty/game/banter.dart';
import 'package:yeehaw_patty/game/linda.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';
import 'package:yeehaw_patty/game/voice_bank.dart';
import 'package:yeehaw_patty/game/voice_director.dart';

/// Records what the voice channel was asked to do, on a clock.
class _Channel implements VoiceOutput {
  double now = 0;
  String? playing;
  double endsAt = 0;
  final played = <String>[];
  int cutOff = 0;

  @override
  void playVoice(String file, Duration length) {
    if (playing != null && now < endsAt - 0.05) cutOff++;
    playing = file;
    endsAt = now + length.inMilliseconds / 1000;
    played.add(file);
  }

  @override
  void stopVoice() {
    if (playing != null && now < endsAt - 0.05) cutOff++;
    playing = null;
  }

  bool get busy => playing != null && now < endsAt;
}

const _dt = 1 / 30;

void main() {
  final alvieLine = AlvieDialogue.lines[AlvieMoment.miss]!.firstWhere(
    (l) => VoiceDirector.takesFor(Speaker.alvie, l).length == 2,
  );

  group('the voice bank', () {
    test('every line Alvie, Patty and Linda can say has a voice', () {
      final script = jsonDecode(
        File('tool/audio/voice_lines.json').readAsStringSync(),
      ) as List;
      final missing = <String>[
        for (final l in script)
          if (!RegExp(r'^\s*\*.*\*\s*$').hasMatch(l['text'] as String) &&
              VoiceDirector.takesFor(
                Speaker.values.byName(l['speaker'] as String),
                l['text'] as String,
              ).isEmpty)
            '${l['speaker']}: ${l['text']}',
      ];
      expect(missing, isEmpty);
      // And the script is the game's own dialogue, not a stale copy.
      final scripted = {for (final l in script) l['text'] as String};
      for (final pool in [
        ...AlvieDialogue.lines.values,
        ...AlvieDialogue.managerLines.values,
        LindaEncounter.openers,
        LindaEncounter.mutters,
        LindaEncounter.afterUfo,
        LindaEncounter.lines,
      ]) {
        expect(scripted, containsAll(pool));
      }
    });

    test('every voice file is in the app, and the bank knows them all', () {
      final files = {
        for (final f in Directory('assets/audio').listSync().whereType<File>())
          if (f.uri.pathSegments.last.startsWith('vo_'))
            f.uri.pathSegments.last.split('.').first,
      };
      expect(files, isNotEmpty);
      expect(files, equals(voiceClipMs.keys.toSet()));
      for (final takes in voiceLines.values) {
        expect(files, containsAll(takes));
      }
      expect(voiceClipMs.values.every((ms) => ms > 150 && ms < 8000), isTrue);
    });

    test('the voice moments keep the file names the game already uses', () {
      for (final s in Sfx.values.where(
        (s) =>
            s.file.startsWith('vo_') &&
            !s.file.startsWith('vo_karen_'), // the customer isn't cast
      )) {
        expect(voiceClipMs, contains(s.file), reason: s.file);
      }
      expect(
        VoiceDirector.takesFor(Speaker.linda, 'THAT IS CLASSIFIED.').first,
        'vo_linda_classified',
      );
    });

    test('the aliens squeak and talk nonsense', () {
      expect(alienGibberish.length, greaterThanOrEqualTo(6));
      expect(alienSqueaks.length, greaterThanOrEqualTo(4));
    });
  });

  group('the director', () {
    test('a bubble is heard out in full before the next line starts', () {
      final line = BanterLine(Speaker.alvie, alvieLine);
      expect(
        line.duration,
        greaterThanOrEqualTo(
          VoiceDirector.secondsFor(Speaker.alvie, alvieLine),
        ),
      );
    });

    test('a new line replaces the last: never two voices at once', () {
      final ch = _Channel();
      final d = VoiceDirector(ch);
      d.update(_dt, {Speaker.alvie: alvieLine}, wave: 2);
      expect(ch.played, hasLength(1));
      ch.now += 0.2;
      // Someone takes the floor: Alvie's bubble went, Linda's came.
      d.update(_dt, {Speaker.linda: LindaEncounter.lines[2]}, wave: 2);
      expect(ch.played, hasLength(2));
      expect(ch.playing, ch.played.last);
      // Her bubble goes (she wandered off): she still finishes the sentence,
      // and everyone else waits for her.
      d.update(_dt, {}, wave: 2);
      expect(ch.playing, ch.played.last);
      expect(d.speaking, isTrue);
      expect(d.shout('vo_patty_yeehaw'), isFalse);
    });

    test('shouts and alien gibberish only speak into silence', () {
      final ch = _Channel();
      final d = VoiceDirector(ch);
      d.update(_dt, {Speaker.patty: "Linda, you're a ten."}, wave: 7);
      expect(d.shout('vo_patty_yeehaw'), isFalse);
      expect(d.alien(), isFalse);
      // Her bubble's gone, but she is still finishing her sentence.
      d.update(_dt, {}, wave: 7);
      expect(d.shout('vo_patty_yeehaw'), isFalse);
      while (d.speaking) {
        d.update(_dt, {}, wave: 7);
      }
      expect(d.shout('vo_patty_yeehaw'), isTrue);
      expect(d.holdsTheFloor, isTrue, reason: 'the conversation waits');
      expect(d.alien(squeak: true), isFalse);
      for (var t = 0.0; t < 3; t += _dt) {
        d.update(_dt, {}, wave: 7);
      }
      expect(d.alien(squeak: true), isTrue);
    });

    test('the shift wears on the voices, and lines do not repeat', () {
      final ch = _Channel();
      final d = VoiceDirector(ch);
      final takes = VoiceDirector.takesFor(Speaker.alvie, alvieLine);
      void say(int wave) {
        d.update(_dt, {Speaker.alvie: alvieLine}, wave: wave);
        d.update(_dt, {}, wave: wave);
      }

      say(2);
      expect(ch.played.last, takes[0], reason: 'early shift');
      // Again a moment later: the bubble shows, the voice stays quiet.
      say(2);
      expect(ch.played, hasLength(1));
      for (var t = 0.0; t < VoiceDirector.repeatGap; t += 1) {
        d.update(1, {}, wave: 2);
      }
      // Heard before: the other delivery this time.
      say(3);
      expect(ch.played.last, takes[1]);
      d.reset();
      say(8);
      expect(ch.played.last, takes[1], reason: 'late shift: the weary take');
    });

    test('the music dips for exactly as long as the line', () {
      // (SoundManager ducks for the clip's own length; see playVoice.)
      final ms =
          voiceClipMs[VoiceDirector.takesFor(
            Speaker.linda,
            'THAT IS CLASSIFIED.',
          ).first]!;
      final ch = _Channel();
      VoiceDirector(ch)
          .update(_dt, {Speaker.linda: 'THAT IS CLASSIFIED.'}, wave: 1);
      expect(ch.endsAt, closeTo(ms / 1000, 1e-9));
    });
  });
}
