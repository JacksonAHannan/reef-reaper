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

// Bbmaj9 - C6/9 - Am7 - Dm9, one chord per bar.
const chords = "<[bb2,f3,a3,c4,d4] [c3,g3,a3,d4,e4] [a2,e3,g3,c4,e4] [d3,a3,c4,e4,f4]>"
const high   = "<[f4,a4,c5,d5] [g4,a4,d5,e5] [e4,g4,c5,e5] [a4,c5,e5,f5]>"
const roots  = "<bb1 c2 a1 d2>"
const rootsUp = "<bb2 c3 a2 d3>"

// The break: kick on 1 and the and-of-3, snare on 2 and 4, ghost notes.
const kick   = s("bd ~ ~ ~ ~ ~ ~ ~ ~ ~ bd ~ ~ ~ ~ ~").bank("RolandTR909").gain(0.6 * master).orbit(1)
const snare  = s("~ ~ ~ ~ sd ~ ~ ~ ~ ~ ~ ~ sd ~ ~ ~").bank("RolandTR909").gain(0.32 * master)
  .room(0.35).orbit(1)
const ghost  = s("~ ~ ~ ~ ~ ~ ~ sd ~ sd ~ ~ ~ ~ ~ sd").bank("RolandTR909").gain(0.09 * master).orbit(1)
const hats   = s("hh*8").bank("RolandTR909").gain("[0.2 0.12]*4").pan(0.6).orbit(1)
const shaker = s("hh*16").bank("RolandTR909").gain(perlin.range(0.03, 0.08).mul(master)).pan(0.4).orbit(1)
const ride   = s("[~ rd]*4").bank("RolandTR909").gain(0.08 * master).orbit(1)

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
const crash = s("<cr ~ ~ ~>").bank("RolandTR909").gain(0.15 * master).orbit(1)

arrange(
  [4, stack(pad, bells, hats, bubbles, riser)],
  [8, stack(kick, snare, ghost, hats, shaker, sub, reese, pad, bells, bubbles, crash)],
  [8, stack(kick, snare, ghost, hats, shaker, ride, sub, reese, pad, bells, lead, crash)],
  [4, stack(pad, shimmer, sonar, lead, bubbles, riser)],
  [8, stack(kick, snare, ghost, hats, shaker, ride, sub, reese, pad, shimmer, bells, lead, crash)],
)
