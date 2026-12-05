// Reef Reaper -- "Neon Abyss", a combat theme (one of several to compare;
// the user's brief, 2026-11-29: fast-paced, vaguely futuristic; bioluminescent
// rainbow lights and a futuristic ocean). Darksynth: an octave-bouncing saw
// bass, gated chord stabs, a heroic lead through echo, sonar in the deep.
//
// E minor, 138 BPM, 32 cycles (one bar each, about 56 s):
//   intro 4   kick and bass, the filter opening, sonar
//   drive 8   gated chords and a rising arpeggio join
//   hook 8    the lead
//   deep 4    no kick: pads, shimmer, arpeggio, a riser into...
//   surge 8   everything, the lead an octave up
//
// Play: paste into https://strudel.cc and press Ctrl+Enter (Ctrl+. stops).
// Export: see audio/AUDIO.md (64 cycles; the tool keeps the second pass).
const master = 0.75

setcps(138 / 60 / 4)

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

// Em9 - Cmaj9 - Am9 - B7, one chord per bar.
const chords = "<[e3,b3,d4,f#4,g4] [c3,g3,b3,d4,e4] [a2,e3,g3,b3,c4] [b2,f#3,a3,d#4,f#4]>"
const high   = "<[b4,d5,f#5,g5] [g4,b4,d5,e5] [e4,g4,b4,c5] [f#4,a4,d#5,f#5]>"
const bassline = "<[e1 e2]*8 [c2 c3]*8 [a1 a2]*8 [b1 b2]*8>"

const kick  = bd("x*4").gain(0.62 * master).orbit(1)
const snare = sd("~ x ~ x").gain(0.3 * master).room(0.6).roomsize(4).orbit(1)
const hats  = hh("x*16")
  .gain(perlin.range(0.05, 0.13).mul(master)).pan(sine.range(0.3, 0.7).fast(2)).orbit(1)
const ohat  = oh("[~ x]*4").gain(0.13 * master).orbit(1)

const bass = (lp) => note(bassline).s("sawtooth").lpf(lp).lpq(8)
  .attack(0.003).decay(0.12).sustain(0).gain(0.3 * master).orbit(1)
// Gated chord stabs: the pad cut into a rhythm.
const stabs = note(chords).struct("[x ~ x x]*4").s("sawtooth")
  .attack(0.004).decay(0.11).sustain(0.35).release(0.05).lpf(2400).lpq(2)
  .room(0.45).gain(0.15 * master).orbit(2)
const pad = note(chords).s("sawtooth").attack(0.5).release(1.4)
  .lpf(sine.range(900, 2200).slow(8)).room(0.7).roomsize(6).gain(0.2 * master).orbit(2)
const arp = note(high).arp("0 1 2 3 2 1 3 2").fast(2).s("square")
  .attack(0.002).decay(0.09).sustain(0).lpf(sine.range(1800, 4200).slow(8))
  .delay(0.35).delaytime(0.326).delayfeedback(0.4)
  .pan(sine.range(0.2, 0.8).slow(2)).gain(0.17 * master).orbit(2)
const shimmer = note(high).s("triangle").attack(0.6).release(1.6).lpf(4500)
  .room(0.8).roomsize(7).gain(0.12 * master).orbit(2)

// The hook: two four-bar phrases over the progression.
const hook = "<[e5@3 g5@3 b5@2 a5@4 g5@4] [e5@3 g5@3 c6@2 b5@4 g5@4] [a5@3 c6@3 e6@2 d6@4 c6@4] [b5@8 d#6@4 f#6@4] [g6@6 f#6@2 e6@8] [e6@3 d6@3 c6@2 b5@4 g5@4] [a5@3 b5@3 c6@2 e6@4 d6@4] [b5@12 ~@4]>"
const hookUp = "<[e6@3 g6@3 b6@2 a6@4 g6@4] [e6@3 g6@3 c7@2 b6@4 g6@4] [a6@3 c7@3 e7@2 d7@4 c7@4] [b6@8 d#7@4 f#7@4] [g7@6 f#7@2 e7@8] [e7@3 d7@3 c7@2 b6@4 g6@4] [a6@3 b6@3 c7@2 e7@4 d7@4] [b6@12 ~@4]>"
const lead = (mel, lp) => note(mel).s("sawtooth").attack(0.015).decay(0.3).sustain(0.55).release(0.4)
  .lpf(lp).lpq(1).vib(5.5).vibmod(0.14)
  .delay(0.38).delaytime(0.326).delayfeedback(0.44)
  .room(0.55).roomsize(5).gain(0.18 * master).orbit(2)

// The deep: bubble blips and a sonar ping (Shallows' ocean texture).
const bubbles = note(rand.range(76, 100).segment(16)).s("sine").degradeBy(0.75)
  .attack(0.002).decay(rand.range(0.03, 0.09)).sustain(0)
  .pan(rand).gain(0.18 * master).room(0.7).orbit(3)
const sonar = note("<b6 ~ ~ ~>").s("sine").attack(0.005).decay(1.2).sustain(0)
  .delay(0.55).delaytime(0.435).delayfeedback(0.6).room(0.9).roomsize(8).gain(0.15 * master).orbit(3)
const riser = s("<~ ~ ~ white>").lpf(saw.range(300, 7000)).gain(saw.range(0, 0.15).mul(master)).room(0.4).orbit(3)
const roll  = sd("<~ ~ ~ [x*16]>").gain(saw.range(0.04, 0.28).mul(master)).orbit(1)
const crash = cr("<x ~ ~ ~>").gain(0.16 * master).orbit(1)

arrange(
  [4, stack(kick, bass(saw.range(300, 1400).slow(4)), sonar, bubbles, roll, crash)],
  [8, stack(kick, snare, hats, bass(1500), stabs, arp, bubbles, crash)],
  [8, stack(kick, snare, hats, ohat, bass(1700), stabs, arp, lead(hook, 2600), crash)],
  [4, stack(pad, shimmer, arp, sonar, bubbles, riser, roll)],
  [8, stack(kick, snare, hats, ohat, bass(1800), stabs, pad, shimmer, lead(hookUp, 3000), crash)],
)
