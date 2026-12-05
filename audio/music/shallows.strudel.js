// Reef Reaper -- "Shallows", the combat loop for the first depth sector.
// Upbeat, dreamy, techno-underwater. 126 BPM, D major / B minor.
//
// Play: paste into https://strudel.cc and press Ctrl+Enter (Ctrl+. stops).
// Export: see audio/AUDIO.md. The arrangement is 32 cycles (about 61 s) and
// loops seamlessly once rendered.
//
// depth: 0 = shallows, 1 = twilight, 2 = abyss. Deeper is darker (lower
// filters) and roomier (more reverb), same song.
const depth = 0
const light = [1, 0.62, 0.38][depth]
const space = [0.55, 0.72, 0.88][depth]
const master = 0.75   // overall level; keeps the mix's peaks below full scale

setcps(126 / 60 / 4)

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

// Bm9 - Gmaj9 - Dmaj9 - A6/9, one chord per bar, open voicings.
const chords = "<[b2,f#3,a3,c#4,d4] [g2,d3,f#3,a3,b3] [d3,a3,c#4,e4,f#4] [a2,e3,f#3,b3,c#4]>"
const high   = "<[b3,d4,f#4,a4,c#5] [g3,b3,d4,f#4,a4] [d4,f#4,a4,c#5,e5] [a3,c#4,e4,f#4,b4]>"
const roots  = "<b1 g1 d2 a1>"

// Drums (the kit above), a small room on their own orbit.
const kick   = bd("x*4").gain(0.6 * master).orbit(1)
const clap   = cp("~ x ~ x").gain(0.22 * master).room(0.3).orbit(1)
const hats   = hh("[~ x]*4").gain(0.24 * master).orbit(1)
const hats16 = hh("x*16")
  .gain(perlin.range(0.03, 0.1).mul(master)).pan(sine.range(0.3, 0.7).fast(2)).orbit(1)
const ohat   = oh("[~ x]*4").gain(0.12 * master).orbit(1)

// Rolling 16th-note bass between the kicks; the filter breathes over 8 bars.
const bass = note(roots).struct("[~ x x x]*4")
  .s("sawtooth").lpf(sine.range(380, 1100).slow(8).mul(light)).lpq(7)
  .attack(0.004).decay(0.13).sustain(0).gain(0.3 * master).orbit(1)

// Pad: slow attack, wide reverb, filter drifting like light through water.
const pad = note(chords).s("sawtooth")
  .attack(0.4).release(1.4).lpf(sine.range(900, 2400).slow(16).mul(light)).lpq(2)
  .room(space).roomsize(6).gain(0.22 * master).orbit(2)
const shimmer = note(high).s("triangle")
  .attack(0.6).release(1.6).lpf(4200 * light)
  .room(space).roomsize(6).gain(0.1 * master).orbit(2)

// Arpeggio: bubbly triangle plucks with a dotted-eighth echo.
const arp = note(high).arp("0 [2 4] 1 [3 2] 0 [4 3] 2 [1 4]")
  .s("triangle").attack(0.002).decay(0.15).sustain(0).lpf(4200 * light)
  .delay(0.42).delaytime(0.357).delayfeedback(0.48)
  .pan(sine.range(0.25, 0.75).slow(4)).room(space).gain(0.34 * master).orbit(2)

// Hook: a soft square-wave melody with a little vibrato.
const lead = note("<[f#5 ~ e5 d5] [~ b4 ~ d5] [e5 ~ f#5 a5] [~ e5 c#5 ~]>")
  .s("square").attack(0.01).decay(0.25).sustain(0.35).release(0.35)
  .lpf(2200 * light).vib(5).vibmod(0.12)
  .delay(0.38).delaytime(0.357).delayfeedback(0.42)
  .room(space).gain(0.17 * master).orbit(2)

// Ocean texture: scattered bubble blips and a sonar ping every 8 bars.
const bubbles = note(rand.range(76, 100).segment(16)).s("sine").degradeBy(0.72)
  .attack(0.002).decay(rand.range(0.03, 0.09)).sustain(0)
  .pan(rand).gain(0.2 * master).room(0.7).orbit(3)
const sonar = note("<f#6 ~ ~ ~ ~ ~ ~ ~>").s("sine")
  .attack(0.005).decay(1.2).sustain(0)
  .delay(0.55).delaytime(0.476).delayfeedback(0.6)
  .room(0.9).roomsize(8).gain(0.16 * master).orbit(3)

// 32 cycles: groove, full, lift with the hook, then a hook-forward bridge.
arrange(
  [8, stack(kick, hats, bass, pad, bubbles, sonar)],
  [8, stack(kick, clap, hats, hats16, bass, pad, arp, bubbles)],
  [8, stack(kick, clap, hats, hats16, ohat, bass, pad, shimmer, arp, lead, bubbles)],
  [8, stack(kick, clap, hats16, ohat, bass, pad, shimmer, lead, bubbles, sonar)],
)
