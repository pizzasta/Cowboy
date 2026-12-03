# Voice credits and licenses

All character voices in Yeehaw Patty are synthesized offline with
[Piper](https://github.com/OHF-Voice/piper1-gpl), a free text-to-speech
engine. No paid API or online service is involved, and nothing about it ships
in the app: the game plays ordinary MP3 files (`assets/audio/vo_*.mp3`), so it
needs no new runtime dependency and works fully offline.

## Voice model in the game

| Character | Voice | Model | Dataset license |
|---|---|---|---|
| Alvie | speaker 533 | `en_US-libritts_r-medium` | CC BY 4.0 |
| Patty | speaker 853 | `en_US-libritts_r-medium` | CC BY 4.0 |
| Linda | speaker 220 | `en_US-libritts_r-medium` | CC BY 4.0 |
| Tiny aliens | speaker 853, pitched up | `en_US-libritts_r-medium` | CC BY 4.0 |

CC BY 4.0 allows commercial use with attribution. Credit line for the app's
credits screen and store listing:

> Character voices synthesized with Piper using the LibriTTS-R voice model.
> LibriTTS-R: Koizumi et al., 2023, licensed CC BY 4.0
> (https://www.openslr.org/141/).

## Casting alternatives (web playtest only)

The playtest's voice page (`voices.html`) also plays samples from these
models. All allow commercial use:

| Model | Dataset license |
|---|---|
| `en_US-norman-medium` | public domain (LibriVox) |
| `en_US-kristin-medium` | public domain (LibriVox) |
| `en_US-kathleen-low` | CC0 |

Models we deliberately did not use because their datasets are
non-commercial or unclear: `lessac` (Blizzard license), `ryan`, `hfc_*`,
`l2arctic` (CC BY-NC), `amy`, `danny`, `kusal` (unstated).

## Tools used only to make the files

- Piper (`piper-tts`): the synthesizer. GPL-3.0 software; its license
  covers the program, not the audio it produces.
- faster-whisper (MIT) with OpenAI's Whisper `base.en` model (MIT): checks
  every clip is intelligible and re-synthesizes garbled takes.
- ffmpeg: trimming, pitch, levels and MP3 encoding.

To regenerate every voice after a dialogue change, see
`tool/audio/make_voices.py`.
