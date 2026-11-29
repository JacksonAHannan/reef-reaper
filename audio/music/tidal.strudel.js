// Reef Reaper -- "Tidal Rave", a combat theme (one of several to compare;
// the user's brief, 2026-11-29: fast-paced, vaguely futuristic; bioluminescent
// rainbow lights and a futuristic ocean). Euphoric trance: an offbeat bass,
// pumping saw chords, rolling plucks, an anthem lead that climbs.
//
// A minor, 140 BPM, 32 cycles (one bar each, about 55 s):
//   pulse 4   kick, offbeat bass, plucks opening up
//   build 8   pumping chords, clap and hats join
//   breathe 4 the beat drops out: pads and the lead, a riser into...
//   drop 8    everything, the lead in full
//   peak 8    the lead doubled an octave under, shimmer on top
//
// Play: paste into https://strudel.cc and press Ctrl+Enter (Ctrl+. stops).
// Export: see audio/AUDIO.md (64 cycles; the tool keeps the second pass).
const master = 0.75

setcps(140 / 60 / 4)

// Am - F - C - G, one chord per bar.
const chords = "<[a2,e3,a3,c4,e4] [f2,c3,a3,c4,f4] [c3,g3,c4,e4,g4] [g2,d3,b3,d4,g4]>"
const high   = "<[e4,a4,c5,e5] [c4,f4,a4,c5] [e4,g4,c5,e5] [d4,g4,b4,d5]>"
const roots  = "<a1 f1 c2 g1>"

const kick  = s("bd*4").bank("RolandTR909").gain(0.62 * master).orbit(1)
const clap  = s("~ cp ~ cp").bank("RolandTR909").gain(0.26 * master).room(0.3).orbit(1)
const hats  = s("[~ hh]*4").bank("RolandTR909").gain(0.24 * master).orbit(1)
const hats16 = s("hh*16").bank("RolandTR909")
  .gain(perlin.range(0.04, 0.11).mul(master)).pan(sine.range(0.3, 0.7).fast(2)).orbit(1)
const ohat  = s("[~ oh]*4").bank("RolandTR909").gain(0.14 * master).orbit(1)

// The offbeat bass: a filtered saw and a sine under it.
const bass = (lp) => stack(
  note(roots).struct("[~ x]*4").s("sawtooth").lpf(lp).lpq(5)
    .attack(0.003).decay(0.16).sustain(0).gain(0.26 * master).orbit(1),
  note(roots).struct("[~ x]*4").s("sine").attack(0.003).decay(0.18).sustain(0).gain(0.3 * master).orbit(1))
// Pumping chords: the pad retriggered in sixteenths, swelling after each kick.
const pump = note(chords).struct("x*16").s("sawtooth")
  .attack(0.004).decay(0.08).sustain(0.7).release(0.05).lpf(sine.range(1400, 3000).slow(8))
  .gain("[0.02 0.06 0.1 0.12]*4").room(0.4).orbit(2)
const pad = note(chords).s("sawtooth").attack(0.7).release(1.6)
  .lpf(2000).room(0.8).roomsize(7).gain(0.2 * master).orbit(2)
const pluck = (lp) => note(high).arp("0 1 2 3 2 1 2 3").fast(2).s("sawtooth")
  .attack(0.002).decay(0.1).sustain(0).lpf(lp)
  .delay(0.3).delaytime(0.321).delayfeedback(0.38)
  .pan(sine.range(0.25, 0.75).slow(4)).gain(0.17 * master).orbit(2)
const shimmer = note(high).s("triangle").attack(0.6).release(1.6).lpf(5000)
  .room(0.8).roomsize(7).gain(0.12 * master).orbit(2)

const anthem = "<[e5@2 a5@2 c6@2 e6@4 d6@2 c6@2 b5@2] [c6@6 a5@2 f5@8] [e5@2 g5@2 c6@2 e6@4 d6@2 c6@2 d6@2] [d6@8 b5@4 g5@4] [a6@6 g6@2 e6@8] [f6@6 e6@2 c6@8] [e6@4 g6@4 c7@4 b6@4] [g6@8 b6@8]>"
const anthemLow = "<[e4@2 a4@2 c5@2 e5@4 d5@2 c5@2 b4@2] [c5@6 a4@2 f4@8] [e4@2 g4@2 c5@2 e5@4 d5@2 c5@2 d5@2] [d5@8 b4@4 g4@4] [a5@6 g5@2 e5@8] [f5@6 e5@2 c5@8] [e5@4 g5@4 c6@4 b5@4] [g5@8 b5@8]>"
const lead = (mel, g) => note(mel).s("sawtooth").attack(0.01).decay(0.25).sustain(0.6).release(0.35)
  .lpf(2800).lpq(1).vib(5.5).vibmod(0.12)
  .delay(0.36).delaytime(0.321).delayfeedback(0.42)
  .room(0.55).roomsize(5).gain(g * master).orbit(2)

const bubbles = note(rand.range(76, 100).segment(16)).s("sine").degradeBy(0.75)
  .attack(0.002).decay(rand.range(0.03, 0.09)).sustain(0)
  .pan(rand).gain(0.18 * master).room(0.7).orbit(3)
const riser = s("<~ ~ ~ white>").lpf(saw.range(300, 8000)).gain(saw.range(0, 0.16).mul(master)).room(0.4).orbit(3)
const roll  = s("<~ ~ ~ ~ ~ ~ ~ [sd*16]>").bank("RolandTR909").gain(saw.range(0.04, 0.28).mul(master)).orbit(1)
const crash = s("<cr ~ ~ ~>").bank("RolandTR909").gain(0.16 * master).orbit(1)

arrange(
  [4, stack(kick, bass(600), pluck(saw.range(600, 2400).slow(4)), bubbles, crash)],
  [8, stack(kick, clap, hats, bass(900), pump, pluck(3000), bubbles, roll, crash)],
  [4, stack(pad, lead(anthemLow, 0.15), bubbles, riser)],
  [8, stack(kick, clap, hats, hats16, ohat, bass(1000), pump, pluck(3400), lead(anthem, 0.17), crash)],
  [8, stack(kick, clap, hats, hats16, ohat, bass(1100), pump, pluck(3800), shimmer, lead(anthem, 0.17),
            lead(anthemLow, 0.08), crash)],
)
