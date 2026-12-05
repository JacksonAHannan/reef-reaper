// Reef Reaper -- "Lumen Drift", a combat theme (one of several to compare;
// the user's brief, 2026-11-29: fast-paced, vaguely futuristic; bioluminescent
// rainbow lights and a futuristic ocean). Liquid drum & bass: a rolling
// breakbeat, a deep sub, lush major-seventh pads, glassy bells through echo,
// a floating lead.
//
// D minor / F major, 172 BPM, 32 cycles (one bar each, about 45 s):
//   glow 4    pads, bells and hats, no kick; a riser into...
//   drop 8    the break, the sub and the bells
//   float 8   the lead
//   still 4   the beat drops out: pads, sonar, the lead's echo
//   drop 8    everything, with shimmer
//
// Play: paste into https://strudel.cc and press Ctrl+Enter (Ctrl+. stops).
// Export: see audio/AUDIO.md (64 cycles; the tool keeps the second pass).
const master = 0.75

setcps(172 / 60 / 4)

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

// Bbmaj9 - C6/9 - Am7 - Dm9, one chord per bar.
const chords = "<[bb2,f3,a3,c4,d4] [c3,g3,a3,d4,e4] [a2,e3,g3,c4,e4] [d3,a3,c4,e4,f4]>"
const high   = "<[f4,a4,c5,d5] [g4,a4,d5,e5] [e4,g4,c5,e5] [a4,c5,e5,f5]>"
const roots  = "<bb1 c2 a1 d2>"
const rootsUp = "<bb2 c3 a2 d3>"

// The break: kick on 1 and the and-of-3, snare on 2 and 4, ghost notes.
const kick   = bd("x ~ ~ ~ ~ ~ ~ ~ ~ ~ x ~ ~ ~ ~ ~").gain(0.6 * master).orbit(1)
const snare  = sd("~ ~ ~ ~ x ~ ~ ~ ~ ~ ~ ~ x ~ ~ ~").gain(0.32 * master)
  .room(0.35).orbit(1)
const ghost  = sd("~ ~ ~ ~ ~ ~ ~ x ~ x ~ ~ ~ ~ ~ x").gain(0.09 * master).orbit(1)
const hats   = hh("x*8").gain("[0.2 0.12]*4").pan(0.6).orbit(1)
const shaker = hh("x*16").gain(perlin.range(0.03, 0.08).mul(master)).pan(0.4).orbit(1)
const ride   = rd("[~ x]*4").gain(0.08 * master).orbit(1)

// A sine sub under a breathing saw an octave up.
const sub  = note(roots).struct("x ~ ~ ~ ~ ~ x ~ ~ ~ x ~ ~ ~ ~ ~").s("sine")
  .attack(0.005).decay(0.5).sustain(0.6).release(0.2).gain(0.42 * master).orbit(1)
const reese = note(rootsUp).struct("x ~ ~ ~ ~ ~ x ~ ~ ~ x ~ ~ ~ ~ ~").s("sawtooth")
  .attack(0.01).decay(0.4).sustain(0.4).release(0.2).lpf(sine.range(250, 900).slow(2)).lpq(5)
  .gain(0.16 * master).orbit(1)

const pad = note(chords).s("sawtooth").attack(0.6).release(1.5)
  .lpf(sine.range(1000, 2600).slow(8)).room(0.75).roomsize(7).gain(0.2 * master).orbit(2)
const bells = note(high).arp("0 2 1 3 2 0 3 1").s("triangle")
  .attack(0.002).decay(0.25).sustain(0).lpf(5200)
  .delay(0.45).delaytime(0.262).delayfeedback(0.5)
  .pan(sine.range(0.2, 0.8).slow(4)).room(0.6).gain(0.26 * master).orbit(2)
const shimmer = note(high).s("triangle").attack(0.8).release(1.8).lpf(5000)
  .room(0.85).roomsize(8).gain(0.12 * master).orbit(2)

const melody = "<[d6@8 c6@4 a5@4] [g5@8 a5@4 c6@4] [e6@12 d6@4] [c6@6 a5@2 f5@8] [f6@8 e6@4 d6@4] [e6@6 d6@2 c6@8] [a5@4 c6@4 e6@4 g6@4] [f6@12 ~@4]>"
const lead = note(melody).s("square").attack(0.03).decay(0.4).sustain(0.5).release(0.6)
  .lpf(2200).vib(5).vibmod(0.13)
  .delay(0.42).delaytime(0.262).delayfeedback(0.5)
  .room(0.65).roomsize(6).gain(0.17 * master).orbit(2)

const bubbles = note(rand.range(76, 100).segment(16)).s("sine").degradeBy(0.75)
  .attack(0.002).decay(rand.range(0.03, 0.09)).sustain(0)
  .pan(rand).gain(0.18 * master).room(0.7).orbit(3)
const sonar = note("<a6 ~ ~ ~>").s("sine").attack(0.005).decay(1.2).sustain(0)
  .delay(0.55).delaytime(0.349).delayfeedback(0.6).room(0.9).roomsize(8).gain(0.15 * master).orbit(3)
const riser = s("<~ ~ ~ white>").lpf(saw.range(300, 7000)).gain(saw.range(0, 0.15).mul(master)).room(0.4).orbit(3)
const crash = cr("<x ~ ~ ~>").gain(0.15 * master).orbit(1)

arrange(
  [4, stack(pad, bells, hats, bubbles, riser)],
  [8, stack(kick, snare, ghost, hats, shaker, sub, reese, pad, bells, bubbles, crash)],
  [8, stack(kick, snare, ghost, hats, shaker, ride, sub, reese, pad, bells, lead, crash)],
  [4, stack(pad, shimmer, sonar, lead, bubbles, riser)],
  [8, stack(kick, snare, ghost, hats, shaker, ride, sub, reese, pad, shimmer, bells, lead, crash)],
)
