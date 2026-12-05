// Reef Reaper -- "Blood in the Water", the fight theme.
// The user asked (2026-11-29) for high intensity and triumphant, soaring
// vibes. An 8-bit render was too harsh ("it sounds better in the mellower
// Strudel sound"), so it is voiced in Shallows' palette: 909-style drums, a
// rolling filtered saw bass, soft saw pads, triangle arpeggios through echo,
// warm low-passed leads with vibrato.
//
// D minor, 140 BPM, 32 cycles (one bar each, about 55 s):
//   intro 4   a fanfare over the groove
//   verse 8   the driving melody; a snare roll and a riser in its last bar
//   chorus 8  four on the floor, the soaring lead with a harmony under it,
//             resolving to D major
//   bridge 4  half time, the bass climbing G-A-Bb-B
//   final 8   the chorus a whole step up (E), with a high shimmer
//
// Play: paste into https://strudel.cc and press Ctrl+Enter (Ctrl+. stops).
// Export: see audio/AUDIO.md (64 cycles; the tool keeps the second pass).
// Generated from note data (the harmony lines and the transposed chorus);
// edit freely here, this file is the source of truth.
const master = 0.75

setcps(140 / 60 / 4)

// Drums: synthesised from Strudel's own oscillators and noise, no samples (the
// TR-909 bank they replace has no licence; 2026-12-05), each voiced and
// level-matched after the 909 hit it stands for. Each takes a rhythm: "x" a
// hit, "~" a rest. Their song's .gain() sets the level as before. Each hit
// lasts long enough for its envelopes whatever the rhythm (.dur, in cycles),
// as a sample plays to its end. The same block is in every song.
const metal = "[205.3,304.4,369.6,522.7,540,800]"   // six detuned squares: a cymbal's ring
const bd = (r) => stack(
  s("sine").note("g1").penv(28.5).pdecay(0.85).pcurve(1).decay(0.1).velocity(4.2),
  s("white").hpf(1000).lpf(6000).decay(0.006).velocity(0.5)).struct(r).dur(1)
const sd = (r) => stack(
  s("triangle").note("a3").penv(7).pdecay(0.04).pcurve(1).decay(0.11).velocity(1),
  s("triangle").note("e4").penv(7).pdecay(0.04).pcurve(1).decay(0.07).velocity(0.7),
  s("sine").note("a2").penv(12).pdecay(0.03).pcurve(1).decay(0.06).velocity(0.2),
  s("white").hpf(2000).lpf(10000).decay(0.15).velocity(1),
  s("white").hpf(2000).lpf(10000).decay(0.26).velocity(0.25)).struct(r).dur(0.25)
const cp = (r) => stack(
  s("white").struct(r).bandf(1200).bandq(1.5).decay(0.012).velocity(7),
  s("white").struct(r).late(0.006).bandf(1200).bandq(1.5).decay(0.012).velocity(7),
  s("white").struct(r).late(0.012).bandf(1200).bandq(1.5).decay(0.012).velocity(7),
  s("white").struct(r).late(0.018).bandf(1200).bandq(1.2).decay(0.3).velocity(0.8)).dur(0.25)
const hh = (r) => stack(
  s("white").hpf(3000).lpf(9000).decay(0.04).velocity(1.8),
  s("white").hpf(3000).lpf(9000).decay(0.12).velocity(0.3),
  s("white").bandf(800).bandq(0.8).decay(0.01).velocity(3),
  s("square").freq(metal).hpf(7000).decay(0.04).velocity(0.3)).struct(r).dur(0.125)
const oh = (r) => stack(
  s("white").hpf(3000).lpf(11000).decay(0.26).velocity(1.23),
  s("white").hpf(4000).lpf(11000).decay(0.55).velocity(0.3),
  s("white").bandf(800).bandq(0.8).decay(0.03).velocity(2.55),
  s("square").freq(metal).hpf(6000).decay(0.3).velocity(0.26)).struct(r).dur(0.5)
const rd = (r) => stack(
  s("white").hpf(6000).lpf(14000).decay(0.5).velocity(1.27),
  s("white").bandf(700).bandq(0.8).decay(0.03).velocity(1.23),
  s("square").freq("[472.2,700.1,850.1,1202.2,1242,1840]").hpf(4000).decay(0.9).velocity(0.25)).struct(r).dur(0.75)
const cr = (r) => stack(
  s("white").hpf(2000).lpf(7000).decay(0.85).velocity(1.5),
  s("white").hpf(2500).lpf(9000).decay(1.2).velocity(0.44),
  s("white").bandf(550).bandq(0.7).decay(0.3).velocity(4.4),
  s("square").freq(metal).hpf(3000).decay(1.0).velocity(0.26)).struct(r).dur(1)

// Drums (the kit above) on their own orbit.
const kick    = bd("x*4").gain(0.62 * master).orbit(1)
const kickIn  = bd("x ~ ~ ~ x ~ ~ ~").gain(0.6 * master).orbit(1)
const kickHalf = bd("x ~ ~ ~ ~ ~ x ~").gain(0.62 * master).orbit(1)
const clap    = cp("~ x ~ x").gain(0.26 * master).room(0.25).orbit(1)
const clapHalf = cp("~ ~ x ~").gain(0.28 * master).room(0.35).orbit(1)
const hats    = hh("[~ x]*4").gain(0.24 * master).orbit(1)
const hats16  = hh("x*16")
  .gain(perlin.range(0.04, 0.12).mul(master)).pan(sine.range(0.3, 0.7).fast(2)).orbit(1)
const ohat    = oh("[~ x]*4").gain(0.14 * master).orbit(1)


// Instruments as functions of a section's patterns.
const bassOf = (roots, lp) => note(roots).struct("[~ x x x]*4")
  .s("sawtooth").lpf(lp).lpq(6)
  .attack(0.004).decay(0.13).sustain(0).gain(0.32 * master).orbit(1)
const bassHalf = (roots) => note(roots).struct("x ~ ~ ~ x ~ x ~")
  .s("sawtooth").lpf(700).lpq(4).attack(0.004).decay(0.3).sustain(0.2).release(0.1)
  .gain(0.34 * master).orbit(1)
const padOf = (chords) => note(chords).s("sawtooth")
  .attack(0.25).release(1.0).lpf(sine.range(1100, 2600).slow(8)).lpq(2)
  .room(0.55).roomsize(5).gain(0.2 * master).orbit(2)
const shimmerOf = (high) => note(high).s("triangle")
  .attack(0.5).release(1.4).lpf(4400).room(0.6).roomsize(6).gain(0.11 * master).orbit(2)
const arpOf = (high, pat) => note(high).arp(pat)
  .s("triangle").attack(0.002).decay(0.14).sustain(0).lpf(4400)
  .delay(0.38).delaytime(0.321).delayfeedback(0.42)
  .pan(sine.range(0.25, 0.75).slow(4)).room(0.45).gain(0.32 * master).orbit(2)
// The verse lead: Shallows' soft square. The chorus lead: a warm saw,
// doubled an octave down, with a slow vibrato, echo and room: the soar.
const leadOf = (mel) => note(mel).s("square")
  .attack(0.01).decay(0.25).sustain(0.45).release(0.3)
  .lpf(2300).vib(5).vibmod(0.12)
  .delay(0.34).delaytime(0.321).delayfeedback(0.38)
  .room(0.45).gain(0.19 * master).orbit(2)
const soarOf = (mel, low) => stack(
  note(mel).s("sawtooth").attack(0.02).decay(0.3).sustain(0.6).release(0.45)
    .lpf(2900).lpq(1).vib(5.5).vibmod(0.16)
    .delay(0.36).delaytime(0.321).delayfeedback(0.42)
    .room(0.55).roomsize(5).gain(0.17 * master).orbit(2),
  note(low).s("square").attack(0.02).decay(0.3).sustain(0.5).release(0.4)
    .lpf(1500).room(0.4).gain(0.08 * master).orbit(2))
const harmOf = (mel) => note(mel).s("triangle")
  .attack(0.02).decay(0.3).sustain(0.55).release(0.4)
  .lpf(3200).vib(5).vibmod(0.1).pan(0.3)
  .room(0.5).gain(0.16 * master).orbit(2)
const rollOf = (pat) => sd(pat).gain(saw.range(0.04, 0.3).mul(master)).orbit(1)
const riserOf = (pat) => s(pat).lpf(saw.range(300, 7000)).gain(saw.range(0, 0.16).mul(master))
  .room(0.4).orbit(3)
const crashOf = (pat) => cr(pat).gain(0.16 * master).orbit(1)

// intro (4 bars)
const intro_chords = "<[d3,a3,c4,e4,f4] [bb2,f3,a3,c4,d4] [c3,g3,d4,e4,g4] [d3,a3,c4,e4,f4]>"
const intro_high = "<[a4,c5,e5,f5] [f4,a4,c5,d5] [g4,d5,e5,g5] [a4,c5,e5,f5]>"
const intro_roots = "<d2 bb1 c2 d2>"
const intro_lead = "<[d5@2 d5 d5 a5@4 f5@2 g5@2 a5@4] [bb5@6 a5@2 g5@4 f5@4] [g5@2 g5 g5 c6@4 bb5@2 a5@2 g5@4] [a5@12 ~@4]>"

// verse (8 bars)
const verse_chords = "<[d3,a3,c4,e4,f4] [bb2,f3,a3,c4,d4] [f2,c3,e3,a3,c4] [c3,g3,d4,e4,g4] [d3,a3,c4,e4,f4] [bb2,f3,a3,c4,d4] [c3,g3,d4,e4,g4] [c3,g3,d4,e4,g4]>"
const verse_high = "<[a4,c5,e5,f5] [f4,a4,c5,d5] [c4,e4,a4,c5] [g4,d5,e5,g5] [a4,c5,e5,f5] [f4,a4,c5,d5] [g4,d5,e5,g5] [g4,d5,e5,g5]>"
const verse_roots = "<d2 bb1 f2 c2 d2 bb1 c2 c2>"
const verse_lead = "<[d5@3 f5@3 a5@2 g5@2 f5@2 e5@2 f5@2] [d5@3 f5@3 bb5@2 a5@4 f5@4] [c5@3 f5@3 a5@2 c6@4 a5@4] [g5@6 e5@2 c5@4 e5@4] [d5@3 f5@3 a5@2 d6@4 c6@2 a5@2] [bb5@3 a5@3 g5@2 f5@4 d5@4] [e5@3 g5@3 c6@2 bb5@2 a5@2 g5@2 e5@2] [g5@8 a5@4 c6@4]>"

// chorus (8 bars)
const chorus_chords = "<[bb2,f3,a3,c4,d4] [c3,g3,d4,e4,g4] [d3,a3,c4,e4,f4] [d3,a3,c4,e4,f4] [bb2,f3,a3,c4,d4] [c3,g3,d4,e4,g4] [d3,a3,e4,f#4,a4] [d3,a3,e4,f#4,a4]>"
const chorus_high = "<[f4,a4,c5,d5] [g4,d5,e5,g5] [a4,c5,e5,f5] [a4,c5,e5,f5] [f4,a4,c5,d5] [g4,d5,e5,g5] [a4,e5,f#5,a5] [a4,e5,f#5,a5]>"
const chorus_roots = "<bb1 c2 d2 d2 bb1 c2 d2 d2>"
const chorus_lead = "<[d6@8 c6@4 bb5@4] [c6@6 d6@2 e6@8] [f6@12 e6@2 d6@2] [a5@8 d6@4 f6@4] [g6@8 f6@4 d6@4] [e6@6 f6@2 g6@8] [f#6@16] [a6@8 f#6@4 d6@4]>"
const chorus_low = "<[d5@8 c5@4 bb4@4] [c5@6 d5@2 e5@8] [f5@12 e5@2 d5@2] [a4@8 d5@4 f5@4] [g5@8 f5@4 d5@4] [e5@6 f5@2 g5@8] [f#5@16] [a5@8 f#5@4 d5@4]>"
const chorus_harm = "<[bb5@8 f5@4 f5@4] [g5@6 g5@2 c6@8] [d6@12 a5@2 a5@2] [f5@8 a5@4 d6@4] [d6@8 d6@4 bb5@4] [c6@6 c6@2 e6@8] [d6@16] [f#6@8 d6@4 a5@4]>"

// bridge (4 bars)
const bridge_chords = "<[g2,d3,f3,a3,bb3] [a2,e3,g3,c#4,e4] [bb2,f3,a3,c4,d4] [b2,f#3,a3,eb4,f#4]>"
const bridge_high = "<[d4,f4,a4,bb4] [e4,g4,c#5,e5] [f4,a4,c5,d5] [f#4,a4,eb5,f#5]>"
const bridge_roots = "<g2 a1 bb1 b1>"
const bridge_lead = "<[g5@2 bb5@2 d6@2 g6@2 f6@2 d6@2 bb5@2 d6@2] [a5@2 c#6@2 e6@2 a6@2 g6@2 e6@2 c#6@2 e6@2] [bb5@2 d6@2 f6@2 bb6@2 a6@2 f6@2 d6@2 f6@2] [b5@2 eb6@2 f#6@2 b6@2 a6@4 f#6@4]>"

// final (8 bars)
const final_chords = "<[c3,g3,b3,d4,e4] [d3,a3,e4,f#4,a4] [e3,b3,d4,f#4,g4] [e3,b3,d4,f#4,g4] [c3,g3,b3,d4,e4] [d3,a3,e4,f#4,a4] [e3,b3,f#4,ab4,b4] [e3,b3,f#4,ab4,b4]>"
const final_high = "<[g4,b4,d5,e5] [a4,e5,f#5,a5] [b4,d5,f#5,g5] [b4,d5,f#5,g5] [g4,b4,d5,e5] [a4,e5,f#5,a5] [b4,f#5,ab5,b5] [b4,f#5,ab5,b5]>"
const final_roots = "<c2 d2 e2 e2 c2 d2 e2 e2>"
const final_lead = "<[e6@8 d6@4 c6@4] [d6@6 e6@2 f#6@8] [g6@12 f#6@2 e6@2] [b5@8 e6@4 g6@4] [a6@8 g6@4 e6@4] [f#6@6 g6@2 a6@8] [ab6@8 f#6@4 ab6@4] [b6@12 ~@4]>"
const final_low = "<[e5@8 d5@4 c5@4] [d5@6 e5@2 f#5@8] [g5@12 f#5@2 e5@2] [b4@8 e5@4 g5@4] [a5@8 g5@4 e5@4] [f#5@6 g5@2 a5@8] [ab5@8 f#5@4 ab5@4] [b5@12 ~@4]>"
const final_harm = "<[c6@8 g5@4 g5@4] [a5@6 a5@2 d6@8] [e6@12 b5@2 b5@2] [g5@8 b5@4 e6@4] [e6@8 e6@4 c6@4] [d6@6 d6@2 f#6@8] [e6@8 b5@4 e6@4] [ab6@12 ~@4]>"

// 32 cycles. Each section's patterns start from its own first bar.
arrange(
  [4, stack(kickIn, hats, bassOf(intro_roots, 700), padOf(intro_chords), leadOf(intro_lead),
            rollOf("<~ ~ ~ [x*16]>"), riserOf("<~ ~ ~ white>"), crashOf("<x ~ ~ ~>"))],
  [8, stack(kick, clap, hats, hats16, bassOf(verse_roots, sine.range(500, 1300).slow(8)),
            padOf(verse_chords), arpOf(verse_high, "0 [2 4] 1 [3 2] 0 [4 3] 2 [1 4]"), leadOf(verse_lead),
            rollOf("<~ ~ ~ ~ ~ ~ ~ [x*16]>"), riserOf("<~ ~ ~ ~ ~ ~ ~ white>"), crashOf("<x ~ ~ ~ ~ ~ ~ ~>"))],
  [8, stack(kick, clap, hats16, ohat, bassOf(chorus_roots, sine.range(800, 1800).slow(4)),
            padOf(chorus_chords), arpOf(chorus_high, "0 2 4 2 1 3 4 3"), soarOf(chorus_lead, chorus_low),
            harmOf(chorus_harm), rollOf("<~ ~ ~ ~ ~ ~ ~ [x*16]>"), riserOf("<~ ~ ~ ~ ~ ~ ~ white>"), crashOf("<x ~ ~ ~>"))],
  [4, stack(kickHalf, clapHalf, hats, bassHalf(bridge_roots), padOf(bridge_chords),
            arpOf(bridge_high, "0 [2 4] 1 [3 2] 0 [4 3] 2 [1 4]"), leadOf(bridge_lead),
            rollOf("<~ ~ ~ [x*16]>"), riserOf("<~ ~ ~ white>"), crashOf("<x ~ ~ ~>"))],
  [8, stack(kick, clap, hats16, ohat, bassOf(final_roots, sine.range(900, 2000).slow(4)),
            padOf(final_chords), shimmerOf(final_high), arpOf(final_high, "0 2 4 2 1 3 4 3"),
            soarOf(final_lead, final_low), harmOf(final_harm), rollOf("<~ ~ ~ ~ ~ ~ ~ [x*16]>"), riserOf("<~ ~ ~ ~ ~ ~ ~ white>"), crashOf("<x ~ ~ ~>"))],
)
