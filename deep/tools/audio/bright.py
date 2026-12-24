"""The lighter half of the score: the Kettle, Halden Heights, Topside, the Garden. Rendered by music.py.

The same clock and the same key as the rest. The motif that never comes right in the dark half (D A Bb A F) comes right here: D A B A F sharp.

The five phrases the player learns are the motif cut in five, each starting on the note the last one ended on:
HELLO D A Bb   HERE Bb A F   PLEASE F G D'   GO D' C A   THANK YOU A F# D'
"""
from folk import *
from music import *
from music import PIECES, Band, line, master, piece, stems

PHRASES = {"hello": [62, 69, 70], "here": [70, 69, 65], "please": [65, 67, 74], "go": [74, 72, 69], "thanks": [69, 66, 74]}
WARM = [(18, -40), (28, -14), (45, -4), (70, 0), (180, .5), (320, -1), (700, 0), (2600, .5), (7000, 0), (12000, -2), (20000, -9)]
AIRY = [(18, -40), (28, -18), (50, -9), (90, -4), (180, -1.5), (320, -1), (700, 0), (2600, 3), (7000, 4), (12000, 3), (20000, -5)]

_ = None
CH = {"D": (50, 57, 62, 66), "D/F#": (54, 57, 62, 66), "D7": (50, 57, 60, 66), "D6": (50, 57, 59, 66), "G": (43, 59, 62, 67), "Gm": (43, 58, 62, 67), "G6": (43, 59, 64, 67), "Em": (40, 59, 64, 67), "E7": (40, 56, 62, 68),
      "A": (45, 57, 61, 64), "A7": (45, 55, 61, 64), "Asus": (45, 57, 62, 64), "Bm": (47, 59, 62, 66), "B7": (47, 57, 63, 66), "F#7": (42, 58, 61, 64), "Dm": (50, 57, 62, 65), "Bb": (46, 58, 62, 65), "C": (48, 60, 64, 67), "F": (41, 57, 60, 65),
      "Gmaj": (43, 59, 62, 66), "Eb7": (51, 58, 61, 67), "G#o": (44, 59, 62, 65), "Bb7": (46, 56, 62, 65), "Csus": (48, 60, 62, 67)}


class Tune(Band):
    """A band that counts in bars."""

    def __init__(self, name, beats_per_thump, per_bar, cycles, human=.007, swing=0.0):
        super().__init__(name, beats_per_thump, cycles * THUMP, True, human)
        self.per_bar, self.swing, self.cycles = per_bar, swing, cycles

    def at(self, bar, beat=0.0):
        whole, part = int(beat // 1), beat % 1
        if self.swing and abs(part - .5) < .01:
            part += self.swing
        return max(0, (bar * self.per_bar + whole + part) * self.beat + self.r.normal(0, self.human))

    def play(self, st, bar, notes, make, level, p=0.0, legato=1.0, accent=1.5, **send):
        """notes: (midi or None, beats) one after another from the start of a bar."""
        q = 0.0
        for m, d in notes:
            if m is not None:
                on = q % self.per_bar == 0
                st.hit(make(self.r, m, d * self.beat * legato), self.at(bar + int(q // self.per_bar), q % self.per_bar), level + self.r.uniform(-1.2, .4) + (accent if on else 0), p, **send)
            q += d

    def bars(self, st, bars, text, make, level, p=0.0, step=.5, vary=.12, **send):
        """A one-bar (or longer) drum pattern over a range of bars."""
        s = steps(text)
        size = len(text.replace(" ", "").replace("|", ""))
        span = round(size * step / self.per_bar)
        for b0 in bars:
            for i, v in s:
                q = i * step
                if (b0 + int(q // self.per_bar)) % 1 == 0:
                    v2 = float(np.clip(v * (1 + self.r.normal(0, vary)), .1, 1.1))
                    st.hit(make(self.r, v2), self.at(b0 + int(q // self.per_bar), q % self.per_bar), level + 20 * np.log10(v2), p, **send)
        return span


def with_(kind_fn, kind, vel, **kw):
    return lambda r, m, s: kind_fn(r, m, s, vel, kind, **kw)


# ================================================================ the Kettle

@piece("kettle")
def kettle():
    """80 bpm with a lilt, three bars to a thump, 72 bars: nine eight-bar turns with different people playing, two of them barely there."""
    b = Tune("kettle", 12, 4, 24, .018, .12)
    r = b.r
    S = Stage(b.sec)
    TA = ["D", "G", "A7", "D", "Bm", "E7", "A", "A7"]
    TA2 = ["D", "G", "A7", "D/F#", "G", "Gm", "A7", "D"]
    TB = ["G", "D/F#", "Em", "A7", "G", "Gm", "D", "A7"]
    TC = ["Bm", "F#7", "Bm", "E7", "G", "D/F#", "Em", "A7"]
    A1 = [(69, 1), (74, 1), (76, .5), (78, 1.5), (79, 1), (78, .5), (76, .5), (74, 1), (71, 1), (73, 1.5), (71, .5), (69, 2), (_, 1), (69, .5), (71, .5), (74, 1), (76, 1),
          (78, 1), (76, .5), (74, .5), (71, 2), (76, 1), (74, .5), (71, .5), (68, 1.5), (71, .5), (73, 1.5), (74, .5), (76, 1), (73, 1), (69, 3), (_, 1)]
    A2 = [(69, 1), (74, 1), (76, .5), (78, 1.5), (83, 1), (81, .5), (79, .5), (78, .5), (76, .5), (74, 1), (76, 1.5), (78, .5), (79, 1), (76, 1), (78, 3), (_, 1),
          (79, 1), (78, .5), (79, .5), (83, 1.5), (81, .5), (82, 1), (79, 1), (74, 1), (70, 1), (73, 1), (76, .5), (79, .5), (78, .5), (76, .5), (73, 1), (74, 3), (_, 1)]
    B1 = [(83, 1.5), (81, .5), (79, 1), (74, 1), (81, 1.5), (79, .5), (78, 2), (_, .5), (76, .5), (78, .5), (79, .5), (83, 1), (79, 1), (78, .5), (76, .5), (73, 1), (69, 2),
          (71, 1), (74, 1), (79, 1), (83, 1), (82, 2), (79, 1), (82, 1), (81, 1.5), (78, .5), (74, 1), (78, 1), (76, 3), (_, 1)]
    # the motif, come right: D A B A F#
    C1 = [(62, 2), (69, 2), (70, .5), (69, 1), (66, 2.5), (_, 1), (66, .5), (71, .5), (74, 1), (73, .5), (71, .5), (68, 2), (71, 1), (68, 1),
          (62, 1.5), (69, 2.5), (71, 1), (69, 1), (66, 2), (67, 1.5), (74, 1.5), (73, .5), (71, .5), (69, 3), (_, 1)]
    order = [TA, TA2, TB, TC, TA2, TB, TC, TA, TA2]
    gtr, man, bass = (with_(pluck, k, v) for k, v in (("guitar", .5), ("mandolin", .6), ("bass", .6)))
    con_, har = with_(reed, "concertina", .6, swell=(.2, .85)), with_(reed, "harmonium", .45, swell=(.25, .85))
    cla, hum_ = with_(pipe, "clarinet", .5), with_(pipe, "lips", .4)
    con = lambda r, m, s: con_(r, m - 12, s * 1.12)            # the big old one from behind the stove, an octave down
    small = dict(room=.5, hall=.08)

    def strum(bar, ch, level, beats=(1, 2.5, 3), p=-.35):
        for q in beats:
            back = q % 1 != 0
            for k, m in enumerate(ch[1:][::-1] if back else ch[1:]):
                S.hit(gtr(r, m, 2.4), b.at(bar, q) + k * r.uniform(.016, .03), level - 4 * back + r.uniform(-1.5, .5), p + .05 * k, **small)

    def walk(bar, ch, nxt, level, busy):
        lo = ch[0] if ch[0] < 48 else ch[0] - 12
        to = nxt[0] if nxt[0] < 48 else nxt[0] - 12
        S.hit(bass(r, lo, 2.2), b.at(bar), level, .05, room=.2)
        S.hit(bass(r, lo + (7 if lo < 41 else -5), 1.1), b.at(bar, 2), level - 1.5, .05, room=.2)
        if busy and r.random() < .55:
            S.hit(bass(r, to + r.choice([-1, 2, -2]), .6), b.at(bar, 3.5 if r.random() < .4 else 3), level - 3, .05, room=.2)

    def pad(bar, ch, bars, level, p=.3):
        for k, m in enumerate(ch[1:]):
            S.hit(har(r, m if m > 54 else m + 12, bars * 3.0 + .5), b.at(bar) + .04 * k, level - k, p + .1 * k, room=.3, hall=.12)

    # who plays in each turn: (tune, lead, second, strum, bass, brushes, pad)
    for turn, ch in enumerate(order):
        b0 = turn * 8
        names = [CH[c] for c in ch] + [CH[order[(turn + 1) % 9][0]]]
        quiet = turn in (3, 7)
        for k in range(8):
            if turn in (0, 1, 4, 5, 8):
                strum(b0 + k, names[k], -31, [(1, 2.5, 3), (1, 3), (1, 3.5)][r.integers(3)])
            if turn in (2, 6):                         # guitar picks instead
                for j, q in enumerate((0, .5, 1, 1.5, 2, 2.5, 3, 3.5)):
                    if r.random() < .85:
                        S.hit(gtr(r, names[k][[0, 2, 1, 3, 2, 1, 3, 2][j]] + (12 if names[k][0] < 45 and j == 0 else 0), 1.8), b.at(b0 + k, q), -30 + r.uniform(-2, 1), -.3, **small)
            if turn != 3:
                walk(b0 + k, names[k], names[k + 1], -27 - 2 * quiet, turn in (1, 4, 5, 8))
            pad(b0 + k, names[k], 1.15, -35 + 2 * quiet)          # the harmonium never quite stops
        if turn in (1, 2, 4, 5, 6, 8):
            b.bars(S, range(b0, b0 + 8), "6.4.6.4.", lambda r, v: brush(r, 1, .42), -39, .3, room=.3)
            b.bars(S, range(b0, b0 + 8), "..7...7.", lambda r, v: brush(r, 1, .2, .7), -35, .3, room=.35)
            b.bars(S, range(b0, b0 + 8), ".....3.3" if turn % 2 else ".......3", lambda r, v: brush(r, 1, .12, .5), -39, .3, room=.35)
        if turn in (4, 8):
            b.bars(S, range(b0, b0 + 8), "..5...5.", lambda r, v: tambourine(r), -41, -.5, room=.4)
    b.play(S, 0, A1, con, -23.5, .12, .95, **small)
    b.play(S, 8, A2, con, -23.5, .12, .95, **small)
    b.play(S, 8, [(m - (9 if m and m % 12 in (6, 11) else 8) if m else m, d) for m, d in A2[:16]], con, -30, -.1, .95, **small)
    # mandolin has the next one, tremolo on the long notes
    q = 0.0
    for m, d in B1:
        if m:
            for j in range(max(1, int(d / .25)) if d >= 1.5 else 1):
                S.hit(man(r, m, 1.2), b.at(16 + int(q // 4), 0) + (q % 4 + (b.swing if abs(q % 1 - .5) < .01 else 0) + j * .25) * b.beat, -25.5 - (j > 0) * r.uniform(2, 5), .4, **small)
        q += d
    b.play(S, 24, C1, with_(reed, "harmonium", .5), -25, .05, 1.0, room=.3, hall=.18)
    low_cla = lambda r, m, s: cla(r, m - 12, s * 1.05)                    # the clarinet's brown bottom octave
    b.play(S, 32, A2, low_cla, -24.5, -.2, 1, room=.45, hall=.12)
    b.play(S, 32, [(_, 28), (69, 1), (71, .5), (69, .5), (66, 1), (62, 1)], man, -28, .4, **small)
    b.play(S, 40, B1, con, -24, .12, .95, **small)
    b.play(S, 40, [(m - (4 if m % 12 in (7, 11) else 3) if m else m, d) for m, d in B1[:14]], cla, -30, -.35, .95, room=.3, hall=.1)
    b.play(S, 48, [(m + 12 if m else m, d) for m, d in C1], hum_, -30, .35, .96, room=.4, hall=.15)       # somebody whistling at the sink
    b.play(S, 48, C1, gtr, -27, -.25, 1.6, **small)
    # nobody much is playing: a phrase, a wait, a phrase
    b.play(S, 56, [(78, 1), (76, .5), (74, .5), (71, 2), (_, 4), (76, 1), (73, 1), (69, 2), (_, 4), (74, 1), (71, 1), (66, 2), (_, 4), (73, 1), (76, 1), (69, 2)], gtr, -26, -.2, 2.0, **small)
    b.play(S, 64, A2, con, -23.5, .12, .95, **small)
    b.play(S, 64, [(m - 12 if m else m, d) for m, d in A2], man, -30, .45, **small)
    # the kettle itself: air first, then nearly a note, and somebody takes it off. It lands on a note of the chord.
    for bar, m in ((30.2, 93), (61.4, 88)):
        n = n_(4.2)
        rise = curve([(0, 0), (.55, .75), (.86, 1), (1, .8)], n)
        f = float(hz(m)) * 2 ** ((rise - 1) * .45)
        air = sweep(r.normal(0, .3, n), np.clip(f, 200, 9000), 14, "band")
        x = norm(air) * .8 + .5 * np.sin(TAU * np.cumsum(f * (1 + .004 * drift(n, 9, r))) / SR) * rise ** 3
        S.hit(x * curve([(0, 0), (.6, .4), (.88, 1), (.93, .5), (1, 0)], n) ** 1.3, bar * 3, -37, .6, room=.5, hall=.3)
    master("kettle_calm", S.mix(), -23, "The Kettle. Concertina, guitar, mandolin, harmonium, clarinet, brushes, taking turns over 72 bars; two turns are nearly empty. The kettle almost whistles twice. The motif comes right for the first time: D A B A F sharp.",
           "80 bpm swung, 4/4, 3 bars per thump, 72 bars", 80, 4, True, WARM, 1.1)


# ================================================================ Halden Heights

@piece("heights")
def heights():
    """160 bpm waltz: eight bars, a whole phrase, to a thump. Twelve phrases. Funny, faded, and after half way a little off."""
    b = Tune("heights", 24, 3, 12, .008)
    r = b.r
    H = [["D", "D", "A7", "A7", "A7", "A7", "D", "D"], ["D", "D7", "G", "G", "Gm", "D", "A7", "D"],
         ["G", "G", "D", "D", "A7", "A7", "D", "D7"], ["G", "G", "D", "B7", "E7", "A7", "D", "A7"],
         ["Dm", "Dm", "Dm", "Bb", "Gm", "Bb", "C", "A7"], ["Dm", "Dm", "Dm", "Bb", "Gm", "Eb7", "A7", "A7"],
         ["D", "D", "A7", "A7", "A7", "Bb7", "D", "D"], ["D", "D7", "G", "G", "Gm", "D", "Eb7", "D"],
         ["Bb", "Bb", "F", "F", "Gm", "Gm", "D", "D"], ["Bb", "Bb", "F", "F#7", "Bm", "E7", "A7", "A7"],
         ["D", "D", "A7", "A7", "A7", "A7", "D", "D"], ["D", "D7", "G", "G#o", "D", "Bm", "E7", "A7"]]
    a1 = [(78, 2), (74, 1), (81, 2), (78, 1), (79, 1), (76, 1), (73, 1), (76, 3), (76, 2), (73, 1), (79, 2), (76, 1), (78, 1), (76, 1), (74, 1), (69, 3)]
    a2 = [(78, 2), (74, 1), (81, 2), (78, 1), (83, 2), (79, 1), (83, 3), (82, 2), (79, 1), (81, 1), (78, 1), (74, 1), (73, 1), (76, 1), (79, 1), (74, 2), (_, 1)]
    s1 = [(83, 1), (79, 1), (74, 1), (83, 2), (81, 1), (81, 1), (78, 1), (74, 1), (81, 3), (76, 1), (78, 1), (79, 1), (81, 1), (79, 1), (76, 1), (78, 1), (74, 1), (78, 1), (81, 3)]
    s2 = [(83, 1), (79, 1), (74, 1), (86, 2), (83, 1), (81, 1), (78, 1), (74, 1), (75, 2), (78, 1), (80, 2), (76, 1), (79, 1), (76, 1), (73, 1), (74, 3), (_, 3)]
    e2 = [(78, 2), (74, 1), (81, 2), (78, 1), (83, 2), (79, 1), (80, 3), (81, 2), (78, 1), (74, 1), (78, 1), (83, 1), (80, 1), (76, 1), (74, 1), (73, 2), (_, 1)]
    t1 = [(77, 2), (74, 1), (82, 2), (81, 1), (81, 1), (77, 1), (72, 1), (77, 3), (74, 1), (79, 1), (82, 1), (81, 1), (79, 1), (74, 1), (78, 3), (74, 3)]
    t2 = [(77, 2), (74, 1), (82, 2), (81, 1), (81, 1), (77, 1), (72, 1), (76, 2), (73, 1), (74, 1), (78, 1), (83, 1), (80, 2), (76, 1), (79, 2), (76, 1), (73, 2), (_, 1)]
    motif = [(m + 24, d) for m, d in MOTIF]                      # 24 beats: exactly one thump of waltz
    tunes = {0: a1, 1: a2, 2: s1, 3: s2, 4: motif, 6: a1, 7: a2, 8: t1, 9: t2, 10: a1, 11: e2}
    sour = {6: .25, 7: .5}                                         # how far the band has drooped, in semitones
    BAND, PIER = Stage(b.sec), Stage(b.sec)
    tuba, trb, cor, cla, org = with_(brass, "tuba", .6), with_(brass, "trombone", .45), with_(brass, "cornet", .5, vib=.006), with_(pipe, "clarinet", .5), with_(pipe, "organ", .5)
    air = dict(hall=.22)
    for c in range(12):
        off = -sour.get(c, 0)
        playing = c not in (4, 5)
        for k, name in enumerate(H[c]):
            ch, bar = CH[name], c * 8 + k
            lo = ch[0] - (12 if ch[0] > 46 else 0)
            lo += 7 * (k % 2) if lo < 41 and H[c][k - 1] == name else 0
            if playing and c not in (8, 9):
                BAND.hit(tuba(r, lo + off, .30), b.at(bar), -26, -.1, **air)
                for q in (1, 2):
                    for j, m in enumerate(ch[1:]):
                        BAND.hit(trb(r, m + off, .15 + .05 * (q == 1)), b.at(bar, q) + j * .004, -34, .25 + .12 * j, **air)
            elif playing:                                                # the pier organ takes the trio
                PIER.hit(org(r, lo + 12, .34), b.at(bar), -29, -.3, hall=.3)
                for q in (1, 2):
                    for j, m in enumerate(ch[1:]):
                        PIER.hit(org(r, m + 12, .16), b.at(bar, q), -36, -.3 + .1 * j, hall=.3)
            else:                                                        # only a music box is left going round
                for q, j in ((0, 0), (1, 2), (2, 3)):
                    PIER.hit(box(r, (ch[j] % 12) + 72 + 12 * (j > 0), 2.2, .5, .09), b.at(bar, q), -26 - 2 * (j > 0), .45, hall=.45)
        if c in tunes and c not in (4, 8, 9):
            lead = [(m + off if m else m, d) for m, d in tunes[c]]
            b.play(BAND, c * 8, lead, cor, -24.5, -.25, .9, **air)
            if c in (1, 3, 7, 11):
                b.play(BAND, c * 8, [(m - (3 if m % 12 in (2, 9) else 4) if m else m, d) for m, d in lead], cla, -29, .3, .92, **air)
        if c in (2, 10):                                              # a flourish that arrives late
            b.play(BAND, c * 8 + 3, [(_, .6)] + [(m, 1 / 3) for m in (74, 78, 81, 86, 81, 78)], cla, -28, .35, .9, **air)
        if c in (8, 9):
            b.play(PIER, c * 8, tunes[c], org, -26, -.3, .92, hall=.3)
            b.play(PIER, c * 8, [(m + 12 if m else m, d) for m, d in tunes[c]], lambda r, m, s: bars(r, m, 1.2, .5, "bells"), -33, .3, hall=.35)
        if playing:
            b.bars(BAND, range(c * 8, c * 8 + 8), "9..", lambda r, v: boom(r, 1, 58, .5), -33, 0, 1, **air)
            b.bars(BAND, range(c * 8, c * 8 + 8), ".54", lambda r, v: brush(r, 1, .1, .7), -40, .1, 1, **air)
            BAND.hit(cymbal(r, 1, 1.6), b.at(c * 8), -38, .2, **air)
    # the comic trombone, which is not as good as it thinks
    for bar, notes in ((7, [(62, 1), (57, 1), (50, 1)]), (15, [(_, 1), (69, 1), (62, 1)]), (31, [(61, 1), (62, 1), (63, 1)]), (62, [(66, 1.5), (65, 1.5), (62, 3)]), (95, [(61, 1), (60, 1), (61, 1)])):
        b.play(BAND, bar, notes, with_(brass, "trombone", .6, slide=-3), -26, .4, .95, **air)
    for k in range(16):                                                    # the organ's bellows, still leaking under it
        if k % 2 == 0:
            m = CH[H[4 + k // 8][k % 8]][0]
            PIER.hit(org(r, m if m > 45 else m + 12, 2.6), b.at(32 + k), -34, -.5, hall=.4, cathedral=.2)
    b.play(PIER, 4 * 8, motif, lambda r, m, s: mix((box(r, m, 4, .6, .10), 1), (box(r, m - 12, 4, .6, .10), .45, .012)), -18.5, .25, hall=.45, tunnel=.1)
    b.play(PIER, 5 * 8, [(m, d) for m, d in motif[:5]] + [(_, 12)], lambda r, m, s: mix((box(r, m, 4, .55, .28), 1), (box(r, m - 12, 4, .55, .28), .45, .02)), -19.5, .25, hall=.5, tunnel=.1)     # it runs down before the end
    A = level(old_speaker(BAND.mix(), r), -23.5) + level(PIER.mix(), -26)
    lost = bow(r, 81, 26, .3, .002, .5, swell=(.4, .7))                 # one held note, much too high, behind the music box
    X = Stage(b.sec).hit(lost, 4 * 9 + 1, -39, -.6, cathedral=.8).mix()
    A = A + X

    B = Stage(b.sec)
    for c in range(12):
        for k, name in enumerate(H[c]):
            ch, bar = CH[name], c * 8 + k
            up = [m + 12 for m in ch[1:]]
            for i, v in steps("958465"):
                B.hit(pluck(r, [up[0], up[1], up[2], up[1] + (1 if c in (4, 5, 7) and k % 4 == 3 else 0), up[2], up[1]][i], .5, .4 + .3 * v, "harp"), b.at(bar, i * .5), -29 + 12 * np.log10(v), -.4, tunnel=.12)
            B.hit(pluck(r, ch[0] - (12 if ch[0] > 46 else 0), .9, .6, "bass"), b.at(bar), -26, 0, tunnel=.1)
            if k % 2:
                B.hit(bars(r, up[2] + 12, .5, .5, "xylophone"), b.at(bar, 2), -32, .5, hall=.2)
                B.hit(bars(r, up[2] + 11, .5, .5, "xylophone"), b.at(bar, 2.5), -33, .5, hall=.2)
        b.strings(B, H_top(H[c][0]) + 12, 9.4, c * 9 + .1, -33, .5, 0, .7, swell=(.6, .88), trem=12, hall=.3)
        b.play(B, c * 8 + 6, [(_, 1), (77, .5), (78, .5), (80, .5), (81, .5), (_, 3)] if c % 3 == 1 else [(_, 6)], with_(pipe, "clarinet", .5), -29, .3, .7, hall=.2)
    b.bars(B, range(96), "6.4.4.", lambda r, v: woodblock(r, r.choice([820, 1010])), -35, .55, tunnel=.3)
    b.bars(B, range(0, 96, 2), "....5." "..5...", lambda r, v: tick(r, 2300, .04, .02), -36, -.55, tunnel=.3)

    C = Stage(b.sec)
    gal = with_(brass, "cornet", .75)
    for c in range(12):
        up = 0
        for k, name in enumerate(H[c]):
            ch, bar = CH[name], c * 8 + k
            lo = ch[0] - (12 if ch[0] > 46 else 0)
            for q, m in ((0, lo), (1, lo + 12), (1.5, lo + 12), (2, lo + (7 if lo < 41 else -5))):
                C.hit(brass(r, m, .17, .8, "tuba"), b.at(bar, q), -24 - 2 * (q > 0), -.05, tunnel=.12)
            for q in (1, 2, 2.5):
                for m in ch[1:]:
                    C.hit(chug(r, m + 12, .14, .8), b.at(bar, q), -30, .45, tunnel=.15)
            run = [ch[1], ch[2], ch[3], ch[1] + 12, ch[3], ch[2]]
            for j, m in enumerate(run):                                 # xylophone, running along the promenade
                if (c + k) % 4 != 3 or j < 3:
                    C.hit(bars(r, m + 24, .4, .6 + .2 * (j % 2 == 0), "xylophone"), b.at(bar, j * .5), -29 + 2 * (j == 0), .35, hall=.12)
        lead = tunes.get(c, motif)
        b.play(C, c * 8, [(m - (12 if c == 4 or c == 5 else 0) if m else m, d) for m, d in lead], gal, -23, -.2, .75, tunnel=.18)
        if c % 2:
            C.hit(brass(r, 57, .8, .9, "trombone", slide=-7), b.at(c * 8 + 7, 1), -25, .4, tunnel=.2)
            C.hit(pipe(r, 93, .55, .6, "whistle", slide=-9), b.at(c * 8 + 7, 2), -29, -.5, hall=.2)
        if c % 3 == 2:
            for j in range(12):                                           # everything falls down the stairs
                C.hit(bars(r, 98 - 2 * j - (j % 3 == 1), .35, .7, "xylophone"), b.at(c * 8 + 6, j * .5) if j < 6 else b.at(c * 8 + 7, (j - 6) * .5), -26, .5 - .08 * j, hall=.15)
    b.bars(C, range(96), "9..7..", lambda r, v: mix((kick(r), .8), (boom(r, 1, 60, .4), .5)), -22.5, 0)
    b.bars(C, range(0, 96, 2), "3.7.73" "3.7.77", lambda r, v: side_drum(r), -25, .1, tunnel=.12)
    b.bars(C, range(7, 96, 8), "797979", lambda r, v: side_drum(r), -23, .1, tunnel=.12)
    b.bars(C, range(96), "..5.5.", lambda r, v: cymbal(r, 1, .25, True), -31, .3, tunnel=.1)
    b.bars(C, range(3, 96, 8), "....7.", lambda r, v: pan_hit(r, 5, 5, 1, .5), -27, -.6, hall=.2)
    b.bars(C, range(0, 96, 8), "9.....", lambda r, v: cymbal(r, 1, 2.4), -26, -.2, hall=.2)
    kd = [bar * 3 * b.beat + q * b.beat for bar in range(96) for q in (0, 1.5)]
    stems("heights", A, B.mix(), duck_by(C.mix(), kd, .10, .16), {
        "calm": "Halden Heights. A bandstand waltz through a tired tannoy, tuba and all. After half way the band leaves a worn music box alone with the motif, comes back a little flat, and the pier organ has a turn.",
        "tense": "The same waltz with pizzicato, woodblock and a tremolo that does not find it funny.",
        "combat": "The town band running away: galloping tuba, xylophone, side drum, slide whistle, a trombone that falls over."}, "160 bpm, 3/4, 8 bars per thump, 96 bars", 160, 3)


def H_top(name):
    return CH[name][3]


# ================================================================ Topside

@piece("topside")
def topside():
    """106.67 bpm, 4/4: four bars to a thump, 48 bars. D major with room in it. The whole motif, right way up, as the tune."""
    b = Tune("topside", 16, 4, 12, .012)
    r = b.r
    form = ["D", "G", "D", "Asus"] + ["D", "Bm", "G", "A"] + ["D", "D", "G", "D/F#"] + ["G", "D", "Em", "A"] + ["D", "D", "Bm", "G"] + ["G", "D/F#", "A", "D"] \
        + ["Bm", "G", "D", "A"] + ["G", "D/F#", "Em", "A"] + ["Bm", "G", "D/F#", "G"] + ["A", "Bm", "G", "A"] + ["D", "G", "D", "Bm"] + ["G", "Em", "Asus", "A"]
    t1 = [(74, 3), (81, 5), (83, 2), (81, 2), (78, 4), (79, 3), (86, 5), (85, 2), (81, 2), (76, 4)]
    t2 = [(74, 3), (81, 5), (83, 2), (86, 2), (85, 1), (83, 1), (81, 2), (83, 3), (79, 1), (81, 3), (78, 1), (76, 3), (73, 1), (74, 4)]
    u1 = [(78, 2), (79, 2), (83, 4), (81, 2), (78, 2), (76, 4), (79, 2), (83, 2), (86, 4), (83, 2), (81, 2), (76, 4)]
    u2 = [(78, 2), (79, 2), (83, 4), (86, 3), (85, 1), (83, 4), (88, 3), (86, 1), (86, 4), (83, 2), (86, 2), (85, 4)]
    coda = [(74, 3), (81, 5), (83, 2), (81, 2), (78, 4), (_, 16)]
    A = Stage(b.sec)
    fl, wh, hn = with_(pipe, "flute", .55), with_(pipe, "whistle", .5), with_(brass, "horn", .5, attack=.09)
    wide = dict(hall=.3, cathedral=.12)
    strs = lambda r, m, s: bow(r, m, s * 1.12, .65, .006, .9, swell=(.18, .8), players=5)

    def ground(st, lvl):
        for bar, name in enumerate(form):
            ch, sec = CH[name], b.beat * 4
            c = bar // 4
            full = [.6, .8, .7, .8, .9, .9, 1, 1, 1, 1, .7, .55][c]
            if bar % 2 == 0 or form[bar - 1] != name:
                S_ = sec * (2.4 if bar + 1 < 48 and form[bar + 1] == name else 1.35)
                b.strings(st, ch[0] if ch[0] < 48 else ch[0] - 12, S_, b.at(bar) - .15, lvl - 1, .5, .003, .5, swell=(.3, .75), **wide)
                for k, m in enumerate(ch[1:]):
                    b.strings(st, m, S_, b.at(bar) - .1 + .03 * k, lvl - 5 - (1 - full) * 6, .45, .004, .6, swell=(.35, .75), width=.5 + .15 * k, **wide)
    ground(A, -28)
    for bar, name in enumerate(form):                                 # harp: light on water
        ch = CH[name]
        c = bar // 4
        up = [ch[0] if ch[0] >= 45 else ch[0] + 12, ch[1], ch[2], ch[3], ch[1] + 12, ch[2] + 12, ch[3] + 12, ch[2] + 24]
        pat = [0, 2, 3, 4, 5, 4, 3, 2] if bar % 2 else [0, 1, 3, 4, 6, 5, 4, 3]
        for i, k in enumerate(pat):
            if c in (0, 11) and i % 2 and r.random() < .6:
                continue
            A.hit(pluck(r, up[k], 2.6, .45 + .1 * (i == 0), "harp"), b.at(bar, i * .5), -29 + 2 * (i == 0) - 3 * (c in (0, 11)), .35 - .1 * k * .7, **wide)
        if c in (6, 7, 8, 9) and bar % 2 == 0:
            A.hit(bars(r, up[6] + 12, 4, .4, "bells"), b.at(bar), -34, -.3, hall=.5)
    b.play(A, 8, t1, fl, -23, .1, .97, **wide)
    b.play(A, 16, t2, fl, -23.5, .1, .97, **wide)
    b.play(A, 16, [(m - 12 if m else m, d) for m, d in t2], strs, -25.5, -.25, 1, **wide)
    b.play(A, 24, u1, strs, -23.5, -.2, 1, **wide)
    b.play(A, 24, [(m - 12, d) for m, d in u1], hn, -27, .3, .98, **wide)
    b.play(A, 32, u2, strs, -22.5, -.2, 1, **wide)
    b.play(A, 32, [(m, d) for m, d in u2], wh, -25.5, .15, .96, **wide)
    b.play(A, 32, [(62, 4), (67, 4), (66, 4), (67, 4), (69, 4), (66, 4), (67, 4), (64, 4)], hn, -27, .35, 1, **wide)
    b.play(A, 40, coda[:5], hn, -25, .3, .98, **wide)
    b.play(A, 0, [(_, 6), (81, 1), (83, 1), (81, 4), (_, 6), (78, 1), (79, 1), (76, 4)], wh, -28, -.2, .96, hall=.45, cathedral=.2)
    # wind over the grass, and gulls: bows sliding on their thinnest string
    n = n_(b.sec)
    for p in (-.8, .8):
        w = drift(n, .13, r, 0, 1, loop=True)
        x = np.tile(r.normal(0, .3, n), 2)
        x = sweep(x, np.tile(380 + 700 * w, 2), .9, "band")[n:]
        A.lay(x * (.25 + .75 * w ** 1.5), -40, p, hall=.2)
    for t0, k, p in ((3.5, 3, -.8), (7.2, 2, .7), (15.6, 2, .85), (27.3, 3, -.7), (62.5, 2, .8), (80.7, 3, .75), (95.0, 2, -.85), (99.6, 4, .6)):
        for j in range(k):
            m = r.choice([90, 93, 95])
            sec = r.uniform(.34, .5)
            nn = n_(sec)
            f = float(hz(m)) * 2 ** (curve([(0, -3), (.18, 1.6), (.5, 0), (1, -4.5)], nn) / 12)
            g = bowed(f, r, .5, .14, .13, .7, .3, .0)
            g = norm(hp(g, 700)) * curve([(0, 0), (.12, 1), (.6, .7), (1, 0)], nn)
            A.hit(g, t0 + j * (sec + .07), -38 - 1.5 * j, p, dry=.35, cathedral=.8, hall=.5)

    B = Stage(b.sec)
    for bar, name in enumerate(form):
        ch = CH[name]
        lo = ch[0] if ch[0] < 48 else ch[0] - 12
        for i, v in steps("9.565.65"):
            B.hit(chug(r, lo + 12, .19, .3 + .4 * v, .8), b.at(bar, i * .5), -27 + 10 * np.log10(v), -.35, hall=.14)
        for i, v in steps("..5..5.."):
            B.hit(chug(r, ch[2] + 12, .2, .3 + .4 * v, .9), b.at(bar, i * .5), -29, .4, hall=.16)
        if bar % 4 == 2:
            b.strings(B, ch[3] + 12, 5.2, b.at(bar), -31, .5, 0, .8, swell=(.7, .92), trem=8, hall=.35)
    b.bars(B, range(48), "7.....4.", lambda r, v: boom(r, 1, 46, 1.0), -28, 0, .5, hall=.25)
    b.bars(B, range(48), "..3.3.3.", lambda r, v: shaker(r, 1, .1), -37, .5, .5, hall=.1)
    b.bars(B, range(3, 48, 4), "....567 8".replace(" ", ""), lambda r, v: tom(r, 88), -28, -.3, .5, hall=.2)

    C = Stage(b.sec)
    kicks = "9..79..." "9..7.99."
    for bar, name in enumerate(form):
        ch = CH[name]
        lo = ch[0] if ch[0] < 48 else ch[0] - 12
        for i, v in steps("9676967696769686"):
            C.hit(chug(r, [lo, lo + 12, lo + 7, lo + 12][i % 4] + (12 if lo < 40 else 0), .13, .4 + .5 * v, 1), b.at(bar, i * .25), -26 + 10 * np.log10(v), .35 * (-1) ** i, hall=.12)
        if bar % 2 == 0:
            for q, d in ((0, 1.4), (1.5, 1.0), (3, .9)):
                for m in (lo, ch[1], ch[3]):
                    C.hit(brass(r, m, d * b.beat, .85, "trombone" if m > 48 else "tuba"), b.at(bar, q), -28, .25, hall=.2)
        for i, v in steps("7.57.57."):
            C.hit(brass(r, ch[2] + 12, .17, .6, "cornet"), b.at(bar, i * .5), -34 + 10 * np.log10(v), .45, hall=.15)
    for bar, t in ((0, t1), (8, t1), (16, t2), (24, u1), (32, u2), (40, t2)):
        t = [(m - 12 if m else m, d) for m, d in t]
        b.play(C, bar, t, with_(brass, "horn", .85), -23, -.15, .96, hall=.25)
        b.play(C, bar, [(m + 12 if m else m, d) for m, d in t], lambda r, m, s: bow(r, m, s * 1.1, .85, .007, 1.1, swell=(.1, .8), players=5), -25, .2, hall=.3)
    b.bars(C, range(0, 48, 2), kicks, lambda r, v: kick(r), -21.5, 0)
    b.bars(C, range(48), "....9.......9.35", lambda r, v: mix((side_drum(r), .8), (tom(r, 150), .5)), -22, .05, .25, hall=.12)
    b.bars(C, range(48), "9..6..8..6..7.67", lambda r, v: tom(r, r.choice([66, 80])), -24, -.25, .25, hall=.12)
    b.bars(C, range(48), "5.7.5.7.", lambda r, v: tambourine(r), -33, .45, .5, hall=.1)
    b.bars(C, range(7, 48, 8), "........68798899", lambda r, v: tom(r, r.choice([84, 100, 126])), -21.5, -.2, .25, hall=.15)
    b.bars(C, range(0, 48, 8), "9.......", lambda r, v: cymbal(r, 1, 3), -25, .3, .5, hall=.3)
    kd = [(bar * 4 + i * .5) * b.beat for bar in range(0, 48, 2) for i, _v in steps(kicks)]
    stems("topside", A.mix(), B.mix(), duck_by(C.mix(), kd, .10), {
        "calm": "Topside, sunrise. Harp, open strings, a flute, then everyone; wind and gulls are in the scoring. The whole motif the right way up as a tune: D A B A F sharp, G D C sharp A.",
        "tense": "The strings start to walk, a soft drum under them; still daylight.",
        "combat": "An adventure, not a horror: horns have the tune over running strings, toms and tambourine."}, "106.67 bpm, 4/4, 4 bars per thump, 48 bars", 106.667, 4)


# ================================================================ the Garden

def voice_of_her(r, m, sec, vel=.6):
    """The warden song and struck glass together: how the phrases sound when she says them."""
    x = song(r, [(sec * .8, m - 50, .95), (sec * .2, m - 50, 0)], .25, .05)
    g = glass(r, m + 12, sec + 2.5, .5)
    return mix((norm(x), .6), (norm(g), .7)) * vel


@piece("garden")
def garden():
    """80 bpm, 3/4: four slow bars to a thump, sixteen thumps. The harmony leans from D major to B flat, F and C and always comes home, so each of the five phrases fits where it falls."""
    b = Tune("garden", 12, 3, 16, .018)
    r = b.r
    # two chords to a thump
    form = [("D", "Gmaj"), ("D", "G6"), ("D", "Bb"), ("Gmaj", "D"), ("Bb", "F"), ("Gmaj", "D/F#"), ("F", "Gm"), ("G6", "D"), ("Em", "Gmaj"), ("C", "D7"), ("Gmaj", "A"), ("G6", "D"), ("Gm", "A"), ("D", "Gmaj"), ("D/F#", "G6"), ("Gmaj", "Asus")]
    say = {2: "hello", 4: "here", 6: "please", 9: "go", 13: "thanks"}
    A = Stage(b.sec)
    far = dict(hall=.25, cathedral=.45)
    for c, two in enumerate(form):
        for h, name in enumerate(two):
            ch, bar = CH[name], c * 4 + 2 * h
            t0 = b.at(bar)
            lo = ch[0] if ch[0] < 48 else ch[0] - 12
            b.strings(A, lo + 12, 6.4, t0 - .6, -36, .4, .003, .5, swell=(.4, .65), **far)
            A.hit(sub(lo - (12 if lo > 42 else 0), 4.9, .5, 1.6, 1.8), t0 - .2, -42)
            for k, m in enumerate(ch[1:]):
                A.hit(breath_pad(r, m + 12 * (k == 0 and m < 58), 6.8, .5, ["oo", "oh", "ah"][k], ["ah", "oo", "oh"][k], 4, .5), t0 - .9 + .25 * k, -34 - k, 0, dry=.45, **far)
            # soft wooden notes that go round and are never quite the same
            up = [m + 12 for m in ch[1:]] + [ch[1] + 24, ch[2] + 24]
            for q in range(12):
                if r.random() < .30 + .30 * np.sin(np.pi * ((c * 2 + h) % 8) / 8):
                    A.hit(bars(r, up[[0, 2, 1, 3, 2, 4][q % 6]], 2.4, .4, ["marimba", "kalimba"][q % 2]), b.at(bar + q // 6, (q % 6) * .5), -25.5 + r.uniform(-5, 1), r.uniform(-.7, .7), hall=.3, cathedral=.2)
            if r.random() < .8:
                A.hit(glass(r, up[r.integers(5)] + 12, 5, .4), b.at(bar + r.integers(2), r.integers(3)), -31, r.uniform(-.9, .9), dry=.4, **far)
            if h == 0 and c % 2 == 1:
                for j, m in enumerate(sorted(up)):
                    A.hit(pluck(r, m, 3.5, .4, "harp"), t0 + .09 * j, -27, -.5 + .2 * j, **far)
    for c, w in say.items():                                          # one phrase, a long wait, the next
        for (m, q, s) in zip(PHRASES[w], (0, 2, 4), (2.0, 2.0, 4.2)):
            late = 6 if w in ("hello", "please") else 0                # over the second chord
            A.hit(voice_of_her(r, m, s), b.at(c * 4, 0) + (late + q * (.75 if late else 1)) * b.beat, -23.5, 0, dry=.55, **far)
    # between them, a slow tune on high strings that does not hurry
    for c, notes in ((0, [(81, 6), (78, 3), (74, 3)]), (3, [(74, 3), (78, 3), (81, 6)]), (7, [(83, 6), (81, 3), (78, 3)]), (10, [(74, 3), (78, 3), (76, 6)]), (11, [(79, 3), (76, 3), (78, 6)]), (14, [(81, 3), (86, 3), (83, 6)]), (15, [(81, 6), (76, 6)])):
        b.play(A, c * 4, notes, lambda r, m, s: bow(r, m, s * 1.2, .45, .005, .7, swell=(.3, .75), players=5), -28, -.2, **far)
    for c in range(16):                                                    # ribbon fish: quick soft runs, far off
        if c % 3 == 1:
            up = sorted(m + 24 for m in CH[form[c][1]][1:])
            for j, m in enumerate(up + [u + 12 for u in up[:2]]):
                A.hit(pipe(r, m, .5, .35, "flute"), b.at(c * 4 + 3, 0) + .11 * j, -37 - j, .6 - .25 * j, dry=.3, **far)
    calm = level(A.mix(), -23)

    C = Stage(b.sec)
    pulse = "9.65.7" "9.65.7" "9.65.7" "9.6787"                  # in 3/4 eighths
    for c, two in enumerate(form):
        for h, name in enumerate(two):
            ch, bar = CH[name], c * 4 + 2 * h
            lo = ch[0] if ch[0] < 48 else ch[0] - 12
            for i, v in steps("967696" * 2 + "967698" * 2):
                C.hit(chug(r, ([ch[1], ch[2], ch[3]] * 2)[i % 6] + 12 * (i % 6 > 2), .16, .35 + .5 * v, .9), b.at(bar + i // 12, (i % 12) * .25), -27 + 10 * np.log10(v), .4 * (-1) ** i, hall=.2)
            for q in (0, 1.5, 3, 4.5):
                C.hit(chug(r, lo + (12 if lo < 40 else 0), .3, .9), b.at(bar + int(q // 3), q % 3), -25, -.1, hall=.2)
            C.hit(brass(r, lo + 12 if lo < 44 else lo, 4.2, .8, "horn", attack=.2), b.at(bar), -26, -.3, hall=.3)
            C.hit(brass(r, ch[2], 4.2, .8, "horn", attack=.25), b.at(bar), -27, .3, hall=.3)
    for c in range(0, 16, 4):                                           # she says HELLO, PLEASE, THANK YOU over the drums, loudly
        for k, w in enumerate((["hello", "here"], ["please", "please"], ["go", "go"], ["thanks", "thanks"])[c // 4]):
            cc = {0: (2, 2), 4: (4, 6), 8: (9, 9), 12: (13, 13)}[c][k]
            if k and cc == {0: 2, 4: 4, 8: 9, 12: 13}[c]:
                continue
            for m, q in zip(PHRASES[w], (0, 1.5, 3)):
                late = 6 if w in ("hello", "please") else 0
                C.hit(brass(r, m, (1.5 if q < 3 else 4) * b.beat, .9, "horn", attack=.06), b.at(cc * 4) + (late + q) * b.beat, -21.5, 0, hall=.35)
    b.bars(C, range(0, 64, 4), pulse, lambda r, v: tom(r, 70 if v > .8 else 92), -22, -.1, .5, hall=.18)
    b.bars(C, range(0, 64, 2), "9..7..9..7.8", lambda r, v: kick(r), -22, 0, .5)
    b.bars(C, range(64), "..4.5.", lambda r, v: bars(r, 74 + 12 * (v > .5), .4, .7, "marimba"), -28, .5, .5, hall=.2)
    b.bars(C, range(64), "...7..", lambda r, v: mix((snare(r), .4), (claps(r), .6)), -24, .1, .5, hall=.3)
    b.bars(C, range(0, 64, 8), "9.....", lambda r, v: boom(r, 1, 40), -21, 0, .5, hall=.3)
    fight = level(C.mix(), -20)
    tempo = "80 bpm, 3/4, 4 bars per thump, 64 bars"
    master("garden_calm", calm, -22.5, "The Garden: what she is like when she is well. Breath, glass, wooden bars, harp. She says the five phrases, one at a time, in the order they are learned, and the harmony comes home to D major on the last.", tempo, 80, 3, True, AIRY)
    master("garden_combat", calm * .40 + fight, -18, "For the one short fight at the end. The same garden, being defended: horns, skin drums, running bows, and her phrases over them.", tempo, 80, 3)
