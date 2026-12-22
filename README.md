# 🎹 Sonata

**English** · [Русский](README.ru.md)

A rhythm game with **classical music** and original tunes, in the spirit of *Guitar Hero*, made with [LÖVE](https://love2d.org) (Lua).
Notes fall in time with the score and, when you hit them on the beat, **you play the melody**.

It has its **own MIDI engine**: any standard `.mid` file becomes a playable song — just drop it in a folder.
Classical pieces, your own compositions, anything.

Built for **old and modest PCs**: it runs at 60 FPS on a netbook with a Celeron N2808 and 4 GB of RAM.
*Hi-bit* graphics with a modern metal-and-glass look (pixel art at 455×256, scaled ×3) and a piano synthesized in real time:
there are no audio files, the sound comes straight from the MIDI score (piano, 16-bit FM-style synth and drums).

## Songs
| Piece | Composer |
|---|---|
| **Moonlight Sonata** (1st movement) | L. v. Beethoven |
| **The Four Seasons: Spring** (I. Allegro) | A. Vivaldi |
| **The Four Seasons: Summer** (III. Presto) | A. Vivaldi |
| **The Four Seasons: Winter** (I. Allegro non molto) | A. Vivaldi |
| **La traviata: Brindisi** (*Libiamo ne' lieti calici*) | G. Verdi |
| **Sunny Loop Valley** — original, 16-bit style | Anon.Load |
| **Turquoise Shore** — original, 16-bit style | Anon.Load |
| **Neon Canyon Dash** — original, 16-bit style | Anon.Load |

Orchestral pieces are played on the synthesized piano; you play the solo/melody line.

## How to play
| | Keyboard | Gamepad |
|---|---|---|
| Lanes | **S  D  K  L** | Left · Down · A · B |
| Choose song / difficulty | Arrow keys | D-pad |
| Play / accept | Enter | A / Start |
| Pause / back | Esc | Start / Back |
| Language (English / Русский) | Tab | Y |
| Fullscreen | F11 | |

Lane keys work by physical position, so they are the same on any keyboard layout.
Three difficulties (Easy, Normal, Hard), combo multiplier up to ×4, a crowd meter and saved best scores.
The language is picked from the system (`LANG`) and can be changed in the menu.

## Install and run
```sh
# Debian / Ubuntu / Linux Mint
sudo apt install love
git clone https://github.com/anon-load-kzn/sonata.git
love sonata
```
Requires LÖVE 11.x. It also runs on Windows and macOS with LÖVE installed.

## Adding songs (the MIDI engine)
Sonata reads standard MIDI files directly. Put a `.mid` file in either folder and it appears in the menu:
- `songs/` inside the game (to share it with everyone), or
- your own folder: `~/.local/share/love/sonata/songs/` (Linux; the menu shows the exact path on your system).

Optionally, add a text file with the same name (`my-song.txt`) to describe it:
```ini
title_en = My Song
title_ru = Моя мелодия
composer_en = Me
composer_ru = Я
credit = Original composition (CC BY 4.0)
instrument = fm        # piano (default) or fm (16-bit console style)
speed = 0.9            # optional: 0.9 = 10% slower
melody_track = 1       # optional: which MIDI track you play (default: the highest one)
```
How it works: the game picks the notes you play from the melody track (more or fewer depending on the
difficulty), plays everything else as accompaniment, and channel 10 as drums (General MIDI percussion).
Use only music you have the right to share: public domain scores (for example from the
[Mutopia Project](https://www.mutopiaproject.org)) or your own creations.

To compose in code, see [`tools/compose_originals.py`](tools/compose_originals.py): it writes the three
original songs from melodies written as `(note, beats)` pairs and chord symbols.

## Project layout
| File | What it does |
|---|---|
| `main.lua` | menu, gameplay, scoring, input |
| `midi.lua` | MIDI file reader (pure Lua, tempo maps, any number of tracks) |
| `piano.lua` | synthesizer: piano, FM-style lead and drums (recurrence oscillators, disk cache) |
| `scene.lua` | night landscape with ordered (Bayer) dithering |
| `lang.lua` | interface text in English and Russian |
| `songs/` | `.mid` files and their optional `.txt` descriptions |
| `tools/compose_originals.py` | the original songs, written as code (Python standard library only) |

### Automatic test (no window, no sound)
```sh
SDL_VIDEODRIVER=offscreen ALSOFT_DRIVERS=null SONATA_TEST=1 SONATA_LANG=en love .
```
The game plays itself and saves screenshots to `~/.local/share/love/sonata/`.

## License
- **Code:** [GPL-3.0](LICENSE). You may use, study, improve and share it; modified versions you distribute must stay free too.
- **Music:** the compositions are in the public domain. The MIDI files come from the [Mutopia Project](https://www.mutopiaproject.org):
  - Moonlight Sonata ([piece 276](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=276)) — [CC BY-SA 2.5](https://creativecommons.org/licenses/by-sa/2.5/)
  - Spring, Summer, Winter ([301](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=301), [336](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=336), [351](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=351)) — [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
  - La traviata, Brindisi ([1215](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=1215)) — public domain
  - The three original songs are by Anon.Load, under GPL-3.0 like the code.
- **Font:** DejaVu Sans, Bitstream Vera license (see [fonts/LICENSE-DejaVu.txt](fonts/LICENSE-DejaVu.txt)).

---
Made by **Anon.Load** · free software for the community 🐧
