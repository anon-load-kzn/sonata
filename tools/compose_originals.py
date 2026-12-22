#!/usr/bin/env python3
"""Original songs for Sonata, written as code and saved as standard MIDI files.

Three original compositions in a bright 16-bit console style (melody, bass, chords and drums),
plus an arrangement of the theme of Verdi's "La donna è mobile" (Rigoletto, 1851, public domain).
They are also an example of how to create your own songs: describe the melody as
(note, beats) pairs and the harmony as chord symbols, then run:

    python3 tools/compose_originals.py      # writes songs/*.mid

Only the Python standard library is used. Music and code: GPL-3.0, by Anon.Load.
"""
import os
import struct

TICKS = 480                     # ticks per quarter note
NOTE_NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
CHORD_SHAPES = {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10],
                "maj7": [0, 4, 7, 11]}

# General MIDI drums
KICK, SNARE, RIM, HAT, OPEN_HAT, CRASH = 36, 38, 37, 42, 46, 49


def pitch(name):
    """'C#5' -> 73 (C4 = 60)."""
    letter, rest = name[0], name[1:]
    acc = 0
    while rest and rest[0] in "#b":
        acc += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return 12 * (int(rest) + 1) + NOTE_NAMES[letter] + acc


def chord(symbol):
    """'F#m7' -> (root pitch class, [intervals])."""
    root, rest = symbol[0], symbol[1:]
    acc = 0
    if rest[:1] in ("#", "b"):
        acc = 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return (NOTE_NAMES[root] + acc) % 12, CHORD_SHAPES[rest]


class Song:
    def __init__(self, bpm, programs, bar_beats=4, time_signature=(4, 2)):
        self.bpm = bpm
        self.bar_beats = bar_beats   # quarter-note beats per bar (3/8 = 1.5)
        self.time_signature = time_signature
        self.tracks = {name: [] for name in ("melody", "bass", "chords", "drums")}
        self.programs = programs     # General MIDI instruments, for other MIDI players
        self.bar = 0                 # current bar while composing

    def note(self, track, beat, midi_note, beats, velocity):
        start = self.bar * self.bar_beats + beat
        self.tracks[track].append((start, beats, midi_note, velocity))

    def melody(self, bars):
        """bars: list of bars; each bar a list of (note name or 'r', beats)."""
        for b, bar in enumerate(bars):
            beat = 0
            for name, beats in bar:
                if name != "r":
                    self.note("melody", self.bar_beats * b + beat, pitch(name), beats * 0.92, 100)
                beat += beats
            assert abs(beat - self.bar_beats) < 1e-6, "bar %d has %s beats" % (b + 1, beat)

    def section(self, chords, melody, groove):
        """One section: chords (one per bar, or a tuple for two per bar), melody bars, groove function."""
        start = self.bar
        self.melody(melody)
        for b, c in enumerate(chords):
            self.bar = start + b
            halves = c if isinstance(c, tuple) else (c, c)
            groove(self, halves, b)
        self.bar = start + len(chords)


def write_midi(song, path):
    def vlq(n):
        out = [n & 0x7F]
        n >>= 7
        while n:
            out.append(0x80 | (n & 0x7F))
            n >>= 7
        return bytes(reversed(out))

    def track_chunk(events):
        events.sort(key=lambda e: (e[0], e[1]))
        data, last = b"", 0
        for tick, _, payload in events:
            data += vlq(tick - last) + payload
            last = tick
        data += vlq(0) + b"\xff\x2f\x00"
        return b"MTrk" + struct.pack(">I", len(data)) + data

    tempo = int(60_000_000 / song.bpm)
    chunks = [track_chunk([(0, 0, b"\xff\x51\x03" + tempo.to_bytes(3, "big")),
                           (0, 0, b"\xff\x58\x04" + bytes([song.time_signature[0], song.time_signature[1], 24, 8]))])]
    channels = {"melody": 0, "bass": 1, "chords": 2, "drums": 9}
    for name, notes in song.tracks.items():
        ch = channels[name]
        events = [(0, 0, b"\xff\x03" + vlq(len(name)) + name.encode())]
        if name != "drums":
            events.append((0, 0, bytes([0xC0 | ch, song.programs[name]])))
        for start, beats, n, vel in notes:
            on, off = int(round(start * TICKS)), int(round((start + beats) * TICKS))
            events.append((on, 2, bytes([0x90 | ch, n, vel])))
            events.append((max(off, on + 1), 1, bytes([0x80 | ch, n, 0])))
        chunks.append(track_chunk(events))
    header = b"MThd" + struct.pack(">IHHH", 6, 1, len(chunks), TICKS)
    with open(path, "wb") as f:
        f.write(header + b"".join(chunks))


def voicing(symbol, low=55):
    root, shape = chord(symbol)
    base = low + (root - low) % 12
    return [base + i for i in shape]


def bass_root(symbol, low=36):
    root, _ = chord(symbol)
    return low + (root - low) % 12


# ------------------------------------------------------------------ grooves
def groove_bounce(s, halves, b):
    """Song 1: octave-jumping bass, off-beat chord stabs, kick/snare backbeat."""
    for beat in (0, 1, 2, 3):
        c = halves[0] if beat < 2 else halves[1]
        r = bass_root(c)
        s.note("bass", beat, r, 0.45, 95)
        s.note("bass", beat + 0.5, r + 12, 0.4, 80)
        for n in voicing(c):
            s.note("chords", beat + 0.5, n, 0.25, 62)
    for beat in (0, 2, 2.5):
        s.note("drums", beat, KICK, 0.1, 110)
    for beat in (1, 3):
        s.note("drums", beat, SNARE, 0.1, 100)
    for k in range(8):
        s.note("drums", k * 0.5, HAT, 0.05, 70 if k % 2 else 50)
    if b == 0:
        s.note("drums", 0, CRASH, 0.1, 90)


def groove_shore(s, halves, b):
    """Song 2: bossa-like bass, sustained 7th chords, light rim and hats."""
    for half, c in enumerate(halves):
        r = bass_root(c, 38)
        _, shape = chord(c)
        s.note("bass", half * 2, r, 1.4, 90)
        s.note("bass", half * 2 + 1.5, r + shape[2], 0.45, 75)
        for n in voicing(c, 57):
            s.note("chords", half * 2, n, 1.3, 55)
            s.note("chords", half * 2 + 1.5, n, 0.4, 45)
    for beat in (0, 2.5):
        s.note("drums", beat, KICK, 0.1, 90)
    for beat in (1, 3):
        s.note("drums", beat, RIM, 0.1, 80)
    for k in range(8):
        s.note("drums", k * 0.5, HAT, 0.05, 55 if k % 2 else 40)
    if b == 0:
        s.note("drums", 0, CRASH, 0.1, 70)


def groove_dash(s, halves, b):
    """Song 3: driving eighth-note bass, power chords, four-on-the-floor kick."""
    pattern = [0, 0, 12, 0, 0, 12, 0, 7]
    for k, interval in enumerate(pattern):
        c = halves[0] if k < 4 else halves[1]
        s.note("bass", k * 0.5, bass_root(c) + interval, 0.42, 100)
    for half, c in enumerate(halves):
        for n in voicing(c, 52):
            s.note("chords", half * 2, n, 0.35, 60)
            s.note("chords", half * 2 + 0.75, n, 0.35, 55)
            s.note("chords", half * 2 + 1.5, n, 0.3, 50)
    for beat in (0, 1, 2, 3):
        s.note("drums", beat, KICK, 0.1, 115)
    for beat in (1, 3):
        s.note("drums", beat, SNARE, 0.1, 105)
    for k in range(8):
        s.note("drums", k * 0.5, OPEN_HAT if k == 7 else HAT, 0.05, 75 if k % 2 else 55)
    if b in (0, 4):
        s.note("drums", 0, CRASH, 0.1, 95)


def intro(s, chord_symbol, bars, groove):
    for _ in range(bars):
        start = s.bar
        groove(s, (chord_symbol, chord_symbol), 1)
        s.tracks["chords"] = [n for n in s.tracks["chords"] if n[0] < start * s.bar_beats]  # bass + drums only
        s.bar += 1


def ending(s, chord_symbol):
    for n in voicing(chord_symbol):
        s.note("chords", 0, n, 3, 70)
    s.note("bass", 0, bass_root(chord_symbol), 3, 100)
    s.note("drums", 0, KICK, 0.1, 110)
    s.note("drums", 0, CRASH, 0.1, 100)
    s.bar += 1


# ------------------------------------------------------------------ 1. Sunny Loop Valley
def sunny_loop_valley():
    s = Song(140, {"melody": 80, "bass": 38, "chords": 4})
    A_chords = ["C", "Am", "F", "G", "C", "Am", ("Dm7", "G"), "C"]
    A = [
        [("E5", .5), ("G5", .5), ("C6", 1), ("B5", .5), ("G5", .5), ("E5", 1)],
        [("A5", .75), ("G5", .25), ("E5", .5), ("C5", .5), ("E5", 1), ("r", 1)],
        [("F5", .5), ("A5", .5), ("C6", .5), ("A5", .5), ("G5", .5), ("F5", .5), ("E5", .5), ("F5", .5)],
        [("G5", 1.5), ("D5", .5), ("G5", .5), ("A5", .5), ("B5", 1)],
        [("C6", .5), ("B5", .5), ("G5", .5), ("E5", .5), ("G5", 1), ("C6", 1)],
        [("E6", .75), ("D6", .25), ("C6", .5), ("A5", .5), ("C6", 1), ("r", .5), ("A5", .5)],
        [("D6", .5), ("C6", .5), ("A5", .5), ("F5", .5), ("G5", .5), ("B5", .5), ("D6", 1)],
        [("C6", 2), ("r", 1), ("G5", .5), ("B5", .5)],
    ]
    B_chords = ["F", "G", "Em", "Am", "F", "G", "E7", ("Am", "G")]
    B = [
        [("C6", 1), ("A5", .5), ("C6", .5), ("D6", 1), ("C6", 1)],
        [("B5", 1), ("G5", .5), ("B5", .5), ("D6", 1.5), ("r", .5)],
        [("E6", .5), ("D6", .5), ("B5", .5), ("G5", .5), ("B5", 1), ("E5", 1)],
        [("A5", 1.5), ("B5", .5), ("C6", 1), ("E6", 1)],
        [("F6", 1), ("E6", .5), ("C6", .5), ("A5", 1), ("C6", 1)],
        [("D6", .5), ("C6", .5), ("B5", .5), ("G5", .5), ("D6", 1), ("G6", 1)],
        [("G#5", 1), ("B5", .5), ("D6", .5), ("E6", 1), ("D6", .5), ("B5", .5)],
        [("C6", 1), ("A5", 1), ("B5", 1), ("D6", 1)],
    ]
    intro(s, "C", 2, groove_bounce)
    for _ in range(2):
        s.section(A_chords, A, groove_bounce)
        s.section(B_chords, B, groove_bounce)
    s.section(A_chords, A, groove_bounce)
    ending(s, "C")
    return s


# ------------------------------------------------------------------ 2. Turquoise Shore
def turquoise_shore():
    s = Song(116, {"melody": 81, "bass": 33, "chords": 4})
    A_chords = ["Fmaj7", ("Em7", "A7"), "Dm7", ("Cm7", "F7"), "Bbmaj7", "C", ("Am7", "Dm7"), ("Gm7", "C7")]
    A = [
        [("A5", 1), ("C6", .5), ("E6", 1), ("D6", .5), ("C6", 1)],
        [("G5", .5), ("A5", .5), ("B5", .5), ("C#6", .5), ("E6", 1), ("C#6", 1)],
        [("D6", 1.5), ("F6", .5), ("E6", .5), ("D6", .5), ("C6", .5), ("A5", .5)],
        [("G5", 1), ("Bb5", .5), ("A5", .5), ("Eb6", 1), ("C6", 1)],
        [("D6", 1), ("F6", .5), ("D6", .5), ("A5", 1), ("Bb5", 1)],
        [("C6", .5), ("D6", .5), ("E6", .5), ("G6", .5), ("E6", 1), ("C6", 1)],
        [("E6", 1), ("C6", .5), ("A5", .5), ("F6", 1), ("D6", 1)],
        [("Bb5", 1), ("A5", .5), ("G5", .5), ("E5", 1), ("r", 1)],
    ]
    B_chords = ["Dm7", "G7", "Cmaj7", "Am7", "Dm7", "G7", ("Em7", "A7"), ("Gm7", "C7")]
    B = [
        [("F5", .5), ("A5", .5), ("C6", .5), ("E6", .5), ("D6", 2)],
        [("B5", .5), ("D6", .5), ("F6", .5), ("D6", .5), ("B5", 1), ("G5", 1)],
        [("E5", .5), ("G5", .5), ("B5", .5), ("D6", .5), ("C6", 2)],
        [("A5", 1), ("C6", .5), ("E6", .5), ("G6", 1), ("E6", 1)],
        [("F6", 1.5), ("E6", .5), ("D6", 1), ("A5", 1)],
        [("B5", 1.5), ("C6", .5), ("D6", 1), ("G6", 1)],
        [("E6", 1), ("D6", .5), ("C#6", .5), ("A5", 1), ("C#6", 1)],
        [("Bb5", 1), ("D6", 1), ("C6", 1), ("E5", 1)],
    ]
    intro(s, "Fmaj7", 2, groove_shore)
    for _ in range(2):
        s.section(A_chords, A, groove_shore)
        s.section(B_chords, B, groove_shore)
    s.section(A_chords, A, groove_shore)
    ending(s, "Fmaj7")
    return s


# ------------------------------------------------------------------ 3. Neon Canyon Dash
def neon_canyon_dash():
    s = Song(162, {"melody": 80, "bass": 39, "chords": 30})
    A_chords = ["Am", "F", "G", "Em", "Am", "F", "G", "E7"]
    A = [
        [("A5", .5), ("C6", .5), ("E6", .5), ("A6", .5), ("G6", .5), ("E6", .5), ("C6", .5), ("E6", .5)],
        [("F6", 1), ("E6", .5), ("C6", .5), ("A5", 1), ("C6", 1)],
        [("B5", .5), ("D6", .5), ("G6", .5), ("D6", .5), ("B5", .5), ("G5", .5), ("B5", .5), ("D6", .5)],
        [("E6", 1.5), ("G6", .5), ("B6", 1), ("G6", 1)],
        [("A6", .5), ("G6", .5), ("E6", .5), ("C6", .5), ("A5", .5), ("C6", .5), ("E6", 1)],
        [("F6", .5), ("A6", .5), ("F6", .5), ("C6", .5), ("A5", 1), ("F5", 1)],
        [("G5", .5), ("B5", .5), ("D6", .5), ("G6", .5), ("F6", .5), ("D6", .5), ("B5", 1)],
        [("G#5", 1), ("B5", 1), ("D6", 1), ("E6", 1)],
    ]
    B_chords = ["Dm", "G", "C", "Am", "Dm", "E7", "Am", "E7"]
    B = [
        [("D6", 1), ("F6", .5), ("A6", .5), ("F6", 1), ("D6", 1)],
        [("B5", 1), ("D6", .5), ("G6", .5), ("F6", 1), ("D6", 1)],
        [("E6", .5), ("G6", .5), ("C7", 1), ("B6", .5), ("G6", .5), ("E6", 1)],
        [("A6", 1.5), ("E6", .5), ("C6", 1), ("A5", 1)],
        [("F6", .5), ("E6", .5), ("D6", .5), ("F6", .5), ("A6", 1), ("D7", 1)],
        [("B6", 1), ("G#6", .5), ("E6", .5), ("D6", 1), ("B5", 1)],
        [("C6", .5), ("E6", .5), ("A6", .5), ("C7", .5), ("B6", .5), ("A6", .5), ("E6", 1)],
        [("E6", 2), ("G#5", 1), ("B5", 1)],
    ]
    intro(s, "Am", 2, groove_dash)
    s.section(A_chords, A, groove_dash)
    s.section(A_chords, A, groove_dash)
    s.section(B_chords, B, groove_dash)
    s.section(A_chords, A, groove_dash)
    s.section(B_chords, B, groove_dash)
    s.section(A_chords, A, groove_dash)
    ending(s, "Am")
    return s


# ------------------------------------------------------------------ 4. La donna è mobile (Verdi)
def groove_waltz(s, halves, b):
    """3/8 "oom-pah-pah": bass on the first eighth, chord on the other two."""
    c = halves[0]
    s.note("bass", 0, bass_root(c, 35), 0.45, 85)
    for n in voicing(c, 54):
        s.note("chords", 0.5, n, 0.4, 55)
        s.note("chords", 1.0, n, 0.4, 50)


def la_donna_e_mobile():
    """Theme of "La donna è mobile" in B major, 3/8, as in W. V. Wallace's public-domain piano
    transcription (1855); the middle section is a short bridge written for this arrangement."""
    s = Song(84, {"melody": 0, "bass": 32, "chords": 0}, bar_beats=1.5, time_signature=(3, 3))
    A_chords = ["F#7", "B", "B", "F#7", "C#m", "G#7", "F#7", "B"]
    A = [
        [("A#4", .5), ("A#4", .5), ("A#4", .5)],
        [("C#5", .375), ("B4", .125), ("G#4", 1)],
        [("B4", .5), ("B4", .5), ("B4", .5)],
        [("D#5", .375), ("C#5", .125), ("A#4", 1)],
        [("C#5", .5), ("C#5", .5), ("C#5", .5)],
        [("E5", .375), ("D#5", .125), ("B#4", 1)],
        [("C#5", .5), ("D#5", .5), ("E5", .5)],
        [("D#5", .5), ("B4", 1)],
    ]
    A_high = A[:7] + [[("F#5", .5), ("B5", 1)]]          # same phrase, ending on the high B
    bridge_chords = ["B", "F#7", "G#m", "D#7", "E", "B", "C#7", "F#7"]
    bridge = [
        [("F#4", .5), ("B4", .5), ("D#5", .5)],
        [("C#5", .75), ("A#4", .25), ("F#4", .5)],
        [("G#4", .5), ("B4", .5), ("D#5", .5)],
        [("C#5", .75), ("B4", .25), ("A#4", .5)],
        [("G#4", .5), ("B4", .5), ("E5", .5)],
        [("D#5", .75), ("C#5", .25), ("B4", .5)],
        [("G#4", .5), ("B4", .5), ("E#5", .5)],
        [("F#5", 1), ("E5", .5)],
    ]
    intro(s, "B", 2, groove_waltz)
    for _ in range(2):
        s.section(A_chords, A, groove_waltz)
        s.section(A_chords, A_high, groove_waltz)
        s.section(bridge_chords, bridge, groove_waltz)
    s.section(A_chords, A, groove_waltz)
    s.section(A_chords, A_high, groove_waltz)
    ending(s, "B")
    return s


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "songs")
    for name, make in (("original-sunny-loop-valley", sunny_loop_valley),
                       ("original-turquoise-shore", turquoise_shore),
                       ("original-neon-canyon-dash", neon_canyon_dash),
                       ("verdi-rigoletto-donna-mobile", la_donna_e_mobile)):
        song = make()
        write_midi(song, os.path.join(out, name + ".mid"))
        seconds = song.bar * song.bar_beats * 60 / song.bpm
        print("%-30s %3d bars  %3.0f s  %d notes" % (name, song.bar, seconds,
                                                     sum(len(t) for t in song.tracks.values())))
