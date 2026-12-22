# 🎹 Sonata

**English** · [Русский](README.ru.md)

A rhythm game with **classical music**, in the spirit of *Guitar Hero*, made with [LÖVE](https://love2d.org) (Lua).
Notes fall in time with the score and, when you hit them on the beat, **you play the melody**.

Built for **old and modest PCs**: it runs at 60 FPS on a netbook with a Celeron N2808 and 4 GB of RAM.
*Hi-bit* graphics (pixel art at 455×256, scaled ×3) and a piano synthesized in real time:
there are no audio files, the sound comes straight from the MIDI score.

## Songs
- **Moonlight Sonata** — L. v. Beethoven, Piano Sonata No. 14, 1st movement

Coming next: Vivaldi's *The Four Seasons*.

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

## Adding songs
Any MIDI file works (use freely licensed scores, for example from the [Mutopia Project](https://www.mutopiaproject.org)):
```sh
python3 tools/midi2lua.py midi/piece.mid songs/piece.lua \
    --title-en "Title" --title-ru "Название" \
    --composer-en "Composer" --composer-ru "Композитор" \
    --credit "MIDI: source (license)" [--speed 0.9]
```
The game chooses which notes you play depending on the difficulty (from the melody hand)
and plays the rest as accompaniment.

## Project layout
| File | What it does |
|---|---|
| `main.lua` | menu, gameplay, scoring, input |
| `piano.lua` | synthesized piano (recurrence oscillators, disk cache) |
| `scene.lua` | night landscape with ordered (Bayer) dithering |
| `lang.lua` | interface text in English and Russian |
| `songs/` | one song per file |
| `tools/midi2lua.py` | MIDI → song converter (Python standard library only) |

### Automatic test (no window, no sound)
```sh
SDL_VIDEODRIVER=offscreen ALSOFT_DRIVERS=null SONATA_TEST=1 SONATA_LANG=en love .
```
The game plays itself and saves screenshots to `~/.local/share/love/sonata/`.

## License
- **Code:** [GPL-3.0](LICENSE). You may use, study, improve and share it; modified versions you distribute must stay free too.
- **Moonlight Sonata:** MIDI file from the [Mutopia Project](https://www.mutopiaproject.org/cgibin/piece-info.cgi?id=276),
  [CC BY-SA 2.5](https://creativecommons.org/licenses/by-sa/2.5/). Beethoven's work itself is in the public domain.
- **Font:** DejaVu Sans, Bitstream Vera license (see [fonts/LICENSE-DejaVu.txt](fonts/LICENSE-DejaVu.txt)).

---
Made by **Kuznetsov** · free software for the community 🐧
