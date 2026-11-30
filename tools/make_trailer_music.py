#!/usr/bin/env python3
"""Synthesises the trailer's score: a 3-minute, 140 bpm chiptune anthem in A minor that builds to a key change.

    python3 tools/make_trailer_music.py [out.wav]      (default: trailer_music.wav in the current folder)

It reuses the voices and drums of tools/make_music.py (the game's own songs) but isn't a loop and isn't part of the
game: the wav is only ever mixed into the trailer video. Bars 0-7 intro, 8-23 verse, 24-31 break, 32-55 chorus,
56-63 bridge, 64-87 final chorus a tone higher, 88-103 run-in and climax, 104-105 the last hit.
"""
import importlib.util, math, os, random, sys

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("mm", os.path.join(HERE, "make_music.py"))
mm = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mm)

BARS = 106
BPM = 140

# ---- tunes: one bar is 16 sixteenths -------------------------------------------------------------------------------
P1 = ["Am", "F", "C", "G", "Am", "F", "G", "E"]
P2 = ["F", "G", "Am", "Am", "F", "G", "C", "E"]
TUNE1 = ("E5:2 A5:2 C6:4 B5:2 A5:2 E5:4  F5:2 A5:2 C6:4 A5:2 F5:2 C6:4  G5:2 C6:2 E6:4 D6:2 C6:2 G5:4  B5:2 D6:2 G6:4 F#6:2 D6:2 B5:4"
         "  C6:2 E6:2 A6:4 G6:2 E6:2 C6:4  A5:2 C6:2 F6:4 E6:2 C6:2 A5:4  B5:4 D6:4 G6:4 F#6:2 D6:2  E6:12 r:4")
TUNE2 = ("A5:2 C6:2 F6:6 E6:2 C6:4  B5:2 D6:2 G6:6 F#6:2 D6:4  C6:4 E6:4 A6:8  A6:2 G6:2 E6:4 C6:2 E6:2 A5:4"
         "  A5:2 C6:2 F6:6 G6:2 A6:4  B5:2 D6:2 G6:6 A6:2 B6:4  C7:8 G6:4 E6:4  E6:2 G#6:2 B6:6 G#6:2 E6:4")
BELLS = ("E6:4 r:4 A6:4 r:4  C7:6 r:2 B6:4 A6:4  G6:4 r:4 E6:4 r:4  D6:6 r:2 E6:8"
         "  E6:4 r:4 A6:4 r:4  F6:6 r:2 E6:4 C6:4  D6:4 r:4 B5:4 r:4  E6:12 r:4")


def shifted(text, semis):
    """The same tune `semis` semitones up."""
    out = []
    for tok in text.split():
        nm, ln = tok.split(":")
        out.append(("r" if nm == "r" else mm.transpose(nm, semis)) + ":" + ln)
    return " ".join(out)


def chords_up(chords, semis):
    names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    out = []
    for c in chords:
        root = c[0] + (c[1] if len(c) > 1 and c[1] in "#b" else "")
        kind = c[len(root):]
        base = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}[root]
        out.append(names[(base + semis) % 12] + kind)
    return out


# ---- extra sounds ----------------------------------------------------------------------------------------------------

def riser(secs, seed=5):
    """White noise sweeping up and swelling: the build before a drop."""
    nn = mm.n(secs)
    raw = mm.noise(secs, seed)
    out, lp = [], 0.0
    for i in range(nn):
        u = i / nn
        a = 1.0 - math.exp(-2 * math.pi * (400 + 9000 * u * u) / mm.RATE)
        lp += a * (raw[i] - lp)
        out.append((raw[i] - lp) * (0.02 + 0.4 * u * u))   # high-passed by subtraction, louder as it climbs
    return mm.gain(out, 0.5)


def boom():
    """The hit on a drop: a deep sine thump and a cymbal."""
    thump = mm.shaped(mm.osc("sine", 48, 0.9, slide=lambda t: 18 * math.exp(-t * 6)), 0.002, 0.5, 0.0, 0.3, 0.7)
    return mm.mixl(mm.gain(thump, 0.7), mm.crash_cym(), mm.gain(mm.kick(), 1.2))


def roll(s, bar, bars_len=1, start_vol=0.25, step=1):
    """A snare roll of 16ths getting louder over `bars_len` bars."""
    total = bars_len * s.bar
    for k in range(0, total, step):
        s.put(mm.snare(), bar * s.bar + k, vol=start_vol + (1.0 - start_vol) * k / total)


def build(s):
    kick, snare, hat, open_hat = mm.kick, mm.snare, mm.hat, mm.open_hat

    def drums(first, last, style):
        """Fills bars first..last-1 with a groove: 'light', 'drive', 'big' or 'double'."""
        nb = last - first
        if nb <= 0:
            return
        pat = {"light": ("x.......x.......", "........x.......", "x.x.x.x.x.x.x.x."),
               "drive": ("x...x...x...x..x", "....x.......x...", "x.o.x.o.x.o.x.o."),
               "big": ("x..xx..xx..xx.x.", "....x.......x..x", "xoxoxoxoxoxoxoxo"),
               "double": ("x.x.x.x.x.x.x.xx", "....x..x....x.x.", "xxxxxxxxxxxxxxxx")}[style]
        s.hits(kick, pat[0], nb, first)
        s.hits(snare, pat[1], nb, first, vol=0.8)
        s.hits(hat, pat[2], nb, first, pan=0.3)
        if style in ("big", "double"):
            s.hits(open_hat, "..x...x...x...x.", nb, first, pan=-0.3)

    def bass_for(chords, start, rhythm, vol=1.0):
        mm.bassline(s, chords, start, rhythm, vol=vol)

    # -- intro (0-7): the pad, a creeping arpeggio and a riser
    mm.pads(s, P1 + P1[:0], 0, vol=0.9)
    mm.arpeggiate(s, P1, 0, pattern=(0, 1, 2, 3), octave=4, pan=0.5, vol=0.5)
    mm.arpeggiate(s, P1, 4, pattern=(0, 2, 1, 3, 2, 1), octave=5, pan=-0.5, vol=0.7)
    s.hits(kick, "x...............", 4, 4, vol=0.8)
    s.hits(kick, "x...x...x...x...", 3, 8 - 3, vol=0.9)
    s.put(riser(7 * 16 * s.step), 0 * 16)
    roll(s, 7, 1, 0.2, 2)
    s.put(mm.crash_cym(), 0, 0.2)

    # -- verse (8-23): beat in, then the tune, then brass doubles it
    s.put(boom(), 8 * 16)
    drums(8, 24, "drive")
    mm.pads(s, P1 + P1, 8, vol=0.8)
    mm.arpeggiate(s, P1 + P1, 8, pattern=(0, 1, 2, 3, 2, 1), octave=4, pan=0.5, vol=0.7, every=1)
    bass_for(P1 + P1, 8, "R..R..F.O..R..F.")
    s.line(mm.lead, TUNE1, 8 * 16, pan=-0.1, bus="echo")
    s.line(mm.lead, TUNE1, 16 * 16, pan=-0.1, bus="echo")
    s.line(mm.brass, TUNE1, 16 * 16, pan=0.2, vol=0.8, octave=-1)
    s.put(mm.crash_cym(), 16 * 16, 0.2)
    roll(s, 23, 1, 0.2, 2)

    # -- break (24-31): bells and a held breath, then the riser back up
    mm.pads(s, P1, 24, vol=1.0)
    s.line(mm.marimba, BELLS, 24 * 16, pan=0.2, bus="echo", vol=1.0)
    s.hits(kick, "x...............", 8, 24, vol=0.7)
    s.hits(mm.hat, "....x.......x...", 8, 24, pan=0.3)
    mm.arpeggiate(s, P1, 28, pattern=(0, 1, 2, 3), octave=5, pan=-0.4, vol=0.6)
    s.put(riser(4 * 16 * s.step, 9), 28 * 16)
    roll(s, 31, 1, 0.15, 1)

    # -- chorus (32-55): the big one. three times round P2, more on each pass
    s.put(boom(), 32 * 16)
    drums(32, 56, "big")
    for rep in range(3):
        b0 = 32 + 8 * rep
        mm.pads(s, P2, b0, vol=0.8)
        mm.arpeggiate(s, P2, b0, pattern=(0, 1, 2, 3, 2, 1), octave=4, pan=0.5, vol=0.6)
        bass_for(P2, b0, "R.RR..F.R.RR..O.")
        s.line(mm.lead, TUNE2, b0 * 16, pan=-0.1, bus="echo")
        if rep >= 1:
            s.line(mm.brass, TUNE2, b0 * 16, pan=0.2, vol=0.9, octave=-1)
            for b, sym in enumerate(P2):
                for nm in mm.chord(sym, 3)[:2]:
                    s.put(mm.power(mm.hz(nm), s.step * 3), (b0 + b) * 16, vol=0.8)
                    s.put(mm.power(mm.hz(nm), s.step * 2), (b0 + b) * 16 + 6, vol=0.7)
        if rep == 2:
            s.line(mm.chip, shifted(TUNE2, 12), b0 * 16, pan=0.5, vol=2.0)
        s.put(mm.crash_cym(), b0 * 16, 0.2)
        s.put(mm.crash_cym(), (b0 + 4) * 16, -0.2)
    roll(s, 55, 1, 0.3, 1)

    # -- bridge (56-63): everything drops to a pulse, then climbs
    mm.pads(s, P1, 56, vol=1.1)
    s.line(mm.lead, shifted(TUNE1, 0), 56 * 16, pan=0.1, bus="echo", vol=0.7, octave=0)
    s.hits(kick, "x.......x.......", 4, 56, vol=0.8)
    s.hits(kick, "x...x...x...x...", 4, 60, vol=0.9)
    s.hits(hat, "x.x.x.x.x.x.x.x.", 8, 56, pan=0.3, vol=0.7)
    mm.arpeggiate(s, P1, 56, pattern=(0, 1, 2, 3, 2, 1), octave=5, pan=-0.5, vol=0.6)
    bass_for(P1, 60, "R.R.R.R.R.R.R.R.", vol=0.9)
    s.put(riser(7 * 16 * s.step, 12), 56 * 16)
    roll(s, 62, 2, 0.2, 1)

    # -- the drop and final chorus (64-87): a tone up, everything on
    up = 2
    P2u, P1u = chords_up(P2, up), chords_up(P1, up)
    s.put(boom(), 64 * 16)
    drums(64, 88, "double")
    for rep in range(3):
        b0 = 64 + 8 * rep
        mm.pads(s, P2u, b0, vol=0.9)
        mm.arpeggiate(s, P2u, b0, pattern=(0, 1, 2, 3, 2, 1), octave=4, pan=0.5, vol=0.7)
        bass_for(P2u, b0, "R.RR.RF.R.RR.RO.")
        s.line(mm.lead, shifted(TUNE2, up), b0 * 16, pan=-0.1, bus="echo")
        s.line(mm.brass, shifted(TUNE2, up), b0 * 16, pan=0.2, vol=1.0, octave=-1)
        s.line(mm.chip, shifted(TUNE2, up + 12), b0 * 16, pan=0.5, vol=1.6)
        for b, sym in enumerate(P2u):
            for nm in mm.chord(sym, 3)[:2]:
                s.put(mm.power(mm.hz(nm), s.step * 3), (b0 + b) * 16, vol=0.9)
                s.put(mm.power(mm.hz(nm), s.step * 2), (b0 + b) * 16 + 6, vol=0.8)
                s.put(mm.power(mm.hz(nm), s.step * 2), (b0 + b) * 16 + 10, vol=0.7)
        s.put(mm.crash_cym(), b0 * 16, 0.2)
        s.put(mm.crash_cym(), (b0 + 2) * 16, -0.2)
        s.put(mm.crash_cym(), (b0 + 4) * 16, 0.2)
        s.put(mm.crash_cym(), (b0 + 6) * 16, -0.2)

    # -- run-in (88-95): the verse tune, racing, then the climax (96-103)
    s.put(boom(), 88 * 16)
    drums(88, 104, "double")
    mm.pads(s, P1u + P1u, 88, vol=1.0)
    mm.arpeggiate(s, P1u + P1u, 88, pattern=(0, 1, 2, 3, 2, 1, 3, 2), octave=5, pan=0.5, vol=0.9)
    bass_for(P1u + P1u, 88, "R.RR.RF.R.RR.RO.")
    s.line(mm.lead, shifted(TUNE1, up), 88 * 16, pan=-0.1, bus="echo")
    s.line(mm.brass, shifted(TUNE1, up), 88 * 16, pan=0.2, vol=1.0, octave=-1)
    s.line(mm.lead, shifted(TUNE1, up + 12), 96 * 16, pan=0.1, bus="echo", vol=0.9)
    s.line(mm.brass, shifted(TUNE1, up), 96 * 16, pan=0.2, vol=1.0, octave=-1)
    for b, sym in enumerate(P1u + P1u):
        for nm in mm.chord(sym, 3)[:2]:
            s.put(mm.power(mm.hz(nm), s.step * 8), (88 + b) * 16, vol=0.8 if b < 8 else 1.1)
            if b >= 8:
                s.put(mm.power(mm.hz(nm), s.step * 4), (88 + b) * 16 + 8, vol=1.0)
    for b in range(88, 104, 2):
        s.put(mm.crash_cym(), b * 16, 0.2 if b % 4 == 0 else -0.2)
    roll(s, 102, 2, 0.3, 1)

    # -- the end (104-105): one huge hit and a long ring
    s.put(boom(), 104 * 16)
    s.put(mm.crash_cym(), 104 * 16, 0.0)
    root = ["B2", "B3", "F#4", "B4", "D5", "F#5"]
    for k, nm in enumerate(root):
        s.put(mm.pad(mm.hz(nm), s.step * 22), 104 * 16, pan=(-0.5, -0.3, -0.1, 0.1, 0.3, 0.5)[k], vol=3.0)
        s.put(mm.brass(mm.hz(nm), s.step * 8), 104 * 16, vol=1.0)
    s.put(mm.bell(1950, 2.4), 104 * 16 + 6, 0.4)
    s.put(mm.bell(2350, 2.4), 104 * 16 + 9, -0.4)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "trailer_music.wav"
    s = mm.Song(BPM, BARS)
    build(s)
    mm.echo(s, "echo", 3, feedback=0.38, wet=0.3, damp=3200)
    mm.OUT = os.path.dirname(os.path.abspath(out))
    secs = mm.write(os.path.splitext(os.path.basename(out))[0], s)
    print("%s (%.1f s)" % (out, secs))


if __name__ == "__main__":
    main()
