# 🎹 Sonata

**English** · [Русский](README.ru.md)

A rhythm game with **classical music** and original tunes, in the spirit of *Guitar Hero*, made with [LÖVE](https://love2d.org) (Lua).
Notes fall in time with the score and, when you hit them on the beat, **you play the melody**.

It has its **own MIDI engine**: any standard `.mid` file becomes a playable song — just drop it in a folder.
Classical pieces, your own compositions, anything.

Built for **old and modest PCs**: it runs at 60 FPS on a netbook with a Celeron N2808 and 4 GB of RAM.
*Hi-bit* graphics with a modern metal-and-glass look (pixel art at 455×256, scaled ×3) and a piano synthesized in real time:
there are no audio files, the sound comes straight from the MIDI score (piano, 16-bit FM-style synth and drums).

## Songs (29)
| Piece | Composer | Source / license |
|---|---|---|
| **Air on the G String** | J. S. Bach - Orchestral Suite No. 3, BWV 1068 | Mutopia Project (public domain) |
| **Toccata and Fugue in D minor** | J. S. Bach - BWV 565 | Mutopia Project (public domain) |
| **Für Elise** | L. v. Beethoven - Bagatelle WoO 59 | Mutopia Project (public domain) |
| **Moonlight Sonata** | L. v. Beethoven - Piano Sonata No. 14, 1st movement | Mutopia Project (CC BY-SA 2.5) |
| **Ode to Joy** | L. v. Beethoven - Symphony No. 9 | Mutopia Project (public domain) |
| **Symphony No. 5 (1st movement)** | L. v. Beethoven - Op. 67 | Mutopia Project (public domain) |
| **Carmen: Prelude** | G. Bizet - Carmen | Mutopia Project (CC BY-SA 2.5) |
| **Minute Waltz** | F. Chopin - Waltz Op. 64 No. 1 | Mutopia Project (public domain) |
| **Nocturne Op. 9 No. 2** | F. Chopin | Mutopia Project (CC BY-SA 3.0) |
| **Clair de Lune** | C. Debussy - Suite bergamasque | Mutopia Project (public domain) |
| **In the Hall of the Mountain King** | E. Grieg - Peer Gynt | Mutopia Project (public domain) |
| **Hallelujah Chorus** | G. F. Handel - Messiah | Mutopia Project (public domain) |
| **Maple Leaf Rag** | S. Joplin | Mutopia Project (public domain) |
| **The Entertainer** | S. Joplin | Mutopia Project (public domain) |
| **Neon Canyon Dash** | Anon.Load - original song, 16-bit style | Original composition (GPL-3.0) |
| **Sunny Loop Valley** | Anon.Load - original song, 16-bit style | Original composition (GPL-3.0) |
| **Turquoise Shore** | Anon.Load - original song, 16-bit style | Original composition (GPL-3.0) |
| **Wedding March** | F. Mendelssohn - A Midsummer Night's Dream | Mutopia Project (CC BY-SA 4.0) |
| **Eine kleine Nachtmusik (I. Allegro)** | W. A. Mozart - Serenade No. 13, K. 525 | Mutopia Project (public domain) |
| **Rondo alla Turca** | W. A. Mozart - Piano Sonata No. 11, K. 331 | Mutopia Project (public domain) |
| **Gymnopédie No. 1** | E. Satie | Mutopia Project (public domain) |
| **The Blue Danube** | J. Strauss II - main theme | Mutopia Project (CC BY-SA 4.0) |
| **Swan Lake: Neapolitan Dance** | P. I. Tchaikovsky | Mutopia Project (public domain) |
| **La traviata: Brindisi (Libiamo)** | G. Verdi - La traviata, Act I | Mutopia Project (public domain) |
| **Rigoletto: La donna è mobile** | G. Verdi - Rigoletto, Act III (theme arranged by Anon.Load) | Verdi's theme (public domain), after W. V. Wallace's 1855 transcription |
| **The Four Seasons: Autumn (I. Allegro)** | A. Vivaldi - Violin Concerto Op. 8 No. 3, RV 293 | Mutopia Project (CC BY-SA 3.0) |
| **The Four Seasons: Spring (I. Allegro)** | A. Vivaldi - Violin Concerto Op. 8 No. 1, RV 269 | Mutopia Project (CC BY-SA 3.0) |
| **The Four Seasons: Summer (III. Presto)** | A. Vivaldi - Violin Concerto Op. 8 No. 2, RV 315 | Mutopia Project (CC BY-SA 3.0) |
| **The Four Seasons: Winter (I. Allegro non molto)** | A. Vivaldi - Violin Concerto Op. 8 No. 4, RV 297 | Mutopia Project (CC BY-SA 3.0) |

Orchestral pieces are played on the synthesized piano; you play the solo/melody line.

## How to play
| | Keyboard | Gamepad |
|---|---|---|
| Lanes | **S  D  K  L** | Left · Down · A · B |
| Lanes in Extreme (6) | **A  S  D · J  K  L** | Left · Down · Right · X · A · B |
| Choose song / difficulty | Arrow keys | D-pad |
| Play / accept | Enter | A / Start |
| Pause / back | Esc | Start / Back |
| Language (English / Русский) | Tab | Y |
| Fullscreen | F11 | |

Lane keys work by physical position, so they are the same on any keyboard layout.
Four difficulties: Easy, Normal, Hard and **Extreme**, which uses six lanes (three per hand) and more notes. Combo multiplier up to ×4, a crowd meter and saved best scores.
The language is picked from the system (`LANG`) and can be changed in the menu.

## Download
Get the latest version from [**Releases**](https://github.com/anon-load-kzn/sonata/releases/latest):

- **Windows** (7 or newer): download `Sonata-…-windows-64bit.zip` (or `32bit` for old PCs), unzip it and
  double-click `Sonata.exe`. Nothing to install. The file is not code-signed, so Windows may show
  "Windows protected your PC": click *More info → Run anyway*.
- **Linux / macOS**: install [LÖVE 11.5](https://love2d.org) and open `sonata-….love` with it.

## Run from source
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
| `tools/build.sh` | builds the `.love` file and the Windows zips into `dist/` |
| `tools/compose_originals.py` | the original songs, written as code (Python standard library only) |

### Automatic test (no window, no sound)
```sh
SDL_VIDEODRIVER=offscreen ALSOFT_DRIVERS=null SONATA_TEST=1 SONATA_LANG=en love .
```
The game plays itself and saves screenshots to `~/.local/share/love/sonata/`.

## License
- **Code:** [GPL-3.0](LICENSE). You may use, study, improve and share it; modified versions you distribute must stay free too.
- **Music:** all the classical compositions are in the public domain. Each song's source and license is in the
  [Songs](#songs-29) table: most MIDI files come from the [Mutopia Project](https://www.mutopiaproject.org)
  (public domain or Creative Commons BY-SA). The original songs and the *La donna è mobile* arrangement are by
  Anon.Load, under GPL-3.0 like the code.
- **Font:** DejaVu Sans, Bitstream Vera license (see [fonts/LICENSE-DejaVu.txt](fonts/LICENSE-DejaVu.txt)).

---
Made by **Anon.Load** · free software for the community 🐧
