# Research: pixel art and animation principles

Sources read on 2026-11-27 for the Orbit Defender art set. Each entry lists the
URL and the concrete rules taken from it. `STYLE.md` distills these into the
project's rules.

## How these were read (limits)

- **Web pages** were read with WebFetch. That tool returns an automated
  extraction of the page rather than the raw HTML, so a "quoted" line below is
  the wording the extraction reported. It may be lightly paraphrased.
- **Saint11 tutorials** are image infographics. I downloaded the GIFs from
  `https://saint11.art/img/pixel-tutorials/` and viewed them directly. Only the
  first frame of each GIF was visible, so these notes cover the infographic
  text and still examples, not the animated demos.
- **The Illusion of Life** (Thomas and Johnston, 1981) was not read directly.
  The 12 principles come from the Wikipedia article that cites it and from
  Jonathan Cooper's game-specific adaptation.
- **Snippet-only material** is listed separately at the end. I used none of it
  as a rule source.
- **Shared design library:** the user's library at
  `D:/Books/04 - Economics and Finance/UI-UX References/design-library` does
  not exist on this machine, so it was not consulted.

## Pixel art

### Derek Yu, "Pixel Art Tutorial"
URL: https://www.derekyu.com/makegames/pixelart.html

- **Lines:** keep lines 1 px thick. "The key to making nice pixel lines is
  reducing the number of jaggies." On curves, jaggies appear "when the length
  of the line segments don't grow or shrink in a consistent manner."
- **Outlines:** pure black outlines look cartoony and segment harshly. Selective
  outlining (selout) replaces the black with lighter colors: lightest where the
  light hits, dropped where the sprite meets empty space. Internal lines use
  dark shadow colors rather than black.
- **Palette:** constrain it. 16 and 32 colors are common sizes.
- **Light:** assume a single light source and shade forms as volumes ("like
  clay"), not as flat color.
- **Clusters:** a well-made sprite shows "a few large clusters of light and
  dark" when you squint. Details must not obscure the basic forms.
- **Anti-aliasing:** put in-between colors where line segments meet. Longer
  segments get longer AA. Don't anti-alias the outside of a game sprite,
  because it stands out against backgrounds you don't control.
- **Banding:** thick uniform bands make the eye read the band edges instead of
  the form.
- **Dithering:** use it sparingly, on large flat areas or rough textures.
- **Highlights:** add them last. Check the sprite flipped and desaturated.
- Pillow shading is not named on this page.

### Pedro Medeiros (Saint11), pixel-art tutorial infographics
Index: https://saint11.art/blog/pixel-art-tutorials/. Each image is at
`https://saint11.art/img/pixel-tutorials/<file>`.

- **Pixel Art Fundamentals 1** (`Fundamentals.gif`)
  - Prefer a few clean pixel clusters to many small ones. "Diagonal pixels
    don't connect very well."
  - Orphan pixels (pixels not in a chunk) add noise, and too many ruin an
    image. Use them only for strong details.
  - When animating, keep track of clusters and avoid breaking them.
  - Avoid dither unless you want texture. Repeating patterns and regular shapes
    are easier to read and look clean.
- **Pixel Art Fundamentals 2** (`Fundamentals2.gif`)
  - Regular straight lines: every step has the same pixel count. Irregular
    lines repeat a pattern of adjacent numbers (2,2,3,2,2,3).
  - Curves: each step is shorter than the previous one up to the "corner",
    then the steps grow again.
  - Bad corners: line steps should connect diagonally. A square corner creates
    a thick point.
  - Unintentional squares: adjacent same-color pixels form blocks. Lay colors
    in a brick-like pattern and look for "imaginary squares".
- **Outlines** (`Outlines.gif`)
  - Outlines take a lot of space, so avoid them where possible in very low-res
    work.
  - Use outlines to separate shapes: the outer border from the background, an
    inner border between parts (the inner one can be lighter).
  - Selective outlining: a dark color instead of black gives a softer line.
    Remove the outline in lighter areas, and use it to reinforce the shading.
  - Pixel-perfect cleanup: clean unwanted corners, fix 2 px lines, regularize
    irregular patterns. Square pixels make sharp, pointy edges easy.
- **Shading** (`Shading.gif`)
  - Hue shifting: when shading, change the hue, not just the brightness. Move
    the hue toward the darker or lighter areas of the color wheel.
  - Band compression: compress color bands so the steps are harder to see.
  - Faces: avoid gradients. A face is mostly one solid color.
  - Concepts to plan for: main light, highlight, terminator, bounce light.
    Projected shadows have hard edges, self-cast shadows soft ones.
- **Metals** (`Metal.gif`)
  - Order of work: shape, base light, base shadow, backlight and specular,
    reflection.
  - Metal ramp: light is usually colder and less saturated, dark usually warmer
    and more saturated.
  - Expect a strong back light. Metal is stiff: it doesn't stretch, so move its
    parts individually.
  - Easy reflections: several parallel lines of light and shadow.
- **Character Design 1: silhouette** (`Silhouette.gif`)
  - "The silhouette is the prologue", the first thing the viewer notices.
  - Snake-like shapes, long limbs, pointed edges, and complicated or sharp
    shapes convey danger.
  - Give the silhouette strong, recognizable elements (a flat head, treads).
  - Process: silhouette sketch, then details, then animation.
- **Spaceships** (`Spaceships.gif`)
  - "The silhouette is the most important aspect."
  - Functionality matters: aerodynamic wings are useless in space, each
    universe has its own rules, ships have different needs. Add contrast areas.
  - Render pass: add detail and shading, adjusting the silhouette as needed.
    Typical details are windows, bevels, antennae, repeated patterns, vents and
    engine exhaust.
- **Bullets** (`Bullets.gif`)
  - Ramp: the core is warmer and brighter, the borders cooler and darker.
  - Consider making bullets bigger so players can see them.
  - Dangerous bullets should draw more attention. Blinking is a good, cheap way.
  - Fast bullets need little detail or animation and are elongated in the
    direction of movement.
  - Muzzle flash and impact shrapnel are "very important": they tell the
    player where a bullet starts and ends.
- **Explosions Part 1** (`Explosion.gif`)
  - Think in layers: flash, blast, fire, smoke.
  - Order: (1) a dark contrast flash makes the following frames feel brighter;
    (2) a white flash, sometimes with shrapnel or light lines; (3) a sharp
    blast with sharp angles and no noise; (4+) the fade.
  - "Fire fades quickly, smoke fades slowly." This style needs at least 4
    frames.
  - Explosion fire is like bubbles, brighter and hotter at the center. Flying
    bits can follow. Several explosions extend the effect.
- **Impact** (`Impact-export.gif`)
  - Exaggerate with motion blur, smoke, shrapnel and gravity-affected debris.
  - Anatomy of an impact: idle, anticipation, motion, overshoot, rest.
  - Anticipation makes the motion feel stronger, and the target should react.
  - Cut the frames between rest and target for a faster, stronger move, and
    add motion blur.
  - Freeze time: pause one frame before the impact, not too long, and only for
    very exaggerated impacts.
- **Animation Easing** (`Easings.gif`)
  - "Easing is all about acceleration." Linear movement looks dull.
  - Slow in/out: accelerate and decelerate. He distorts the middle frame.
  - Back in/out means anticipation and overshoot, especially for attacks and
    other fast or strong moves. Sometimes the middle frame is skipped to make
    the move stronger.
  - "The distance between drawings gives us the feeling of acceleration." A
    trail helps fast movement.
- **Squash and Stretch** (`Squash.gif`)
  - "Mass never changes": when you change the width, change the height too.
  - Squash conveys movement. Stretching is a cheap way to smooth fast
    animations.
  - Anticipation squashes the object in the direction opposite the action.
  - Stiff materials deform less. Mix with motion blur, and add squash/stretch
    tweens in code.
- **Motion Blur** (`MotionBlur.gif`)
  - Blur makes movement more fluid, even slow movement.
  - Lighter colors "bleed" over darker ones, and darker colors are used for
    fading.
  - In very fast animations, flash colors so they mix.
  - The blur "smears" the image as if connecting it to the previous frame, a
    cheap way to convey complicated movement.
- **Character Idle** (`characterIdle.gif`)
  - A 2-frame idle moves the body by 1 px. A 3rd, middle frame makes the "fall
    down" slower and smooths transitions.
  - More frames allow secondary animation such as lagging hair. Vertical
    movement alone is boring, so compensate horizontally.
  - Move the contents (face, details) after the silhouette moves.
- **< 1 Pixel Movement** (`Subpixel.gif`)
  - Move one part first. Too many steps make the object look bent.
  - Move the interior before or after the silhouette, using dark colors near
    the borders.
  - Fade colors to fake sub-pixel motion, but too many colors blur the image.
  - Mostly move light and keep shapes still, so the silhouette barely changes.
- **UI 9-Slice** (`UI-9-Slice.gif`)
  - The sides must tile to the edges and to themselves.
  - Avoid too much detail in the middle and on the edges. Corners can carry
    more detail.
  - Stretching instead of tiling only works with very low detail.
  - Edges and centers can vary in code, boxes can animate, and headers and
    footers can be added. 3-slices suit bars and dividers.

### Raymond Schlitter (Slynyrd), "Pixelblog 1: Color Palettes"
URL: https://www.slynyrd.com/blog/2018/1/10/pixelblog-1-color-palettes

- **Hue shift:** shift the hue along a ramp. About 20° per swatch is his upper
  limit ("20 is about as high as I go"). A positive shift "usually results in
  more natural colors, warming as they become brighter". Straight ramps (value
  only) are discouraged unless you want a monochrome look.
- **Saturation:** it "peaks around the middle and never fully goes to 100, or
  0". The middle swatch is the most vibrant.
- **Brightness:** it rises steadily across the ramp, in smaller steps near the
  top. "As the colors reach high brightness levels it's important to decrease
  saturation." Avoid high saturation combined with high brightness.
- **More ramps:** duplicate a finished ramp and rotate the whole selection's
  hue. Shared hue shifting harmonizes the ramps.
- **Grays:** desaturated copies of the middle swatches work as grays alongside
  the vivid colors.
- **Tuning:** "trusting the eyeballs" over formulas.

### Raymond Schlitter (Slynyrd), "Pixelblog 9: Melee Attacks"
URL: https://slynyrd.com/blog/2018/9/8/pixelblog-9-melee-attacks

- **Anticipation:** heavier actions get slower anticipation and recovery. "Too
  much anticipation will give a nasty feeling of input lag."
- **Smear:** "Usually a single smear frame can get the job done". A smear is "a
  non-keyframe that is blurred to emphasize the motion", following a natural
  path.
- **Holds:** hold the follow-through "a slight moment longer than the other
  frames" for weight. "Hold a pose for a few extra frames to add impact", but
  keep it subtle.
- **Overshoot:** after recovery, shift the pose 1 px for one frame. "The faster
  the object is moving the greater the overshoot."

### Raymond Schlitter (Slynyrd), "Pixelblog 53: Punches and Kicks"
URL: https://www.slynyrd.com/blog/2024/11/25/pixelblog-53-punches-and-kicks

- He times each frame in milliseconds, and the hit frame is "slightly longer to
  enhance the sense of impact". This supports per-frame ms durations with
  uneven holds.
- The smear sits at the strongest point of motion, followed by follow-through,
  recover and a 1 px overshoot snap-back.
- The actual ms values are inside GIFs that I could not read.

### Sam Keddy (skeddles), Lospec, "Pixel Art Outlines" and "Part 2: Using Color"
URLs: https://lospec.com/articles/pixel-art-outlines and
https://lospec.com/articles/pixel-art-outlines-part-2-using-color

- **Thickness:** 1 px is the thinnest fully connected line. Remove extra
  pixels so only the connected line remains.
- **Where:** "Not every part of your object needs to have an outline." Outline
  the exterior for background contrast, and drop the outline where objects
  touch. Partial internal lines can "suggest the separation".
- **Contrast:** "an outline should always increase contrast, and never decrease
  it." An outline should be darker than both the object and the background.
  Adjacent colors must be distinguishable at 1x.
- **Selective outlining:** darker outline colors where the sprite is dark,
  lighter where it is light. Lighter outline shades fail on dark backgrounds.
- **Internal lines:** use one shade darker than the section, break the line
  near shadows, or fade it at the ends. Between two parts, use the color of
  the part closer to the viewer.

### Pixel Parmesan, "Anti-Aliasing Fundamentals for Pixel Artists" (2020)
URL: https://pixelparmesan.com/anti-aliasing-fundamentals-for-pixel-artists

- **Value:** an AA pixel's value sits between the form and its surroundings.
  Value matters more than hue, and averaging two colors can look muddy.
- **Length:** "the longer the segment, the longer the AA." On long segments use
  a couple of shades in stacked runs.
- **Banding:** "Banding does not smooth shapes as anti-aliasing does."
  Consistent banding along a contour "can lead to pillow shading". Avoid
  tangents.
- **When not to:** be careful with AA on the outer edges of game art. "If a
  sprite is too small, AA might read as noise", and AA reads wrong over
  changing backgrounds. Ask "is this really necessary?"

## Animation principles

### Wikipedia, "Twelve basic principles of animation"
URL: https://en.wikipedia.org/wiki/Twelve_basic_principles_of_animation
(cites Thomas and Johnston, *The Illusion of Life: Disney Animation*, 1981,
pp. 47-69)

- **Squash and stretch:** "an object's volume does not change when squashed or
  stretched."
- **Anticipation** prepares the audience for an action.
- **Staging** presents an idea "so that it is completely and unmistakably
  clear".
- **Follow through and overlapping action:** loose parts keep moving after the
  body stops, and different parts move at different rates.
- **Slow in and slow out:** more drawings near the start and end of a motion,
  fewer in the middle.
- **Arcs:** natural motion follows arcs. Mechanical motion may move in straight
  lines.
- **Secondary action:** supports the main action and is dropped if it
  distracts.
- **Timing:** the number of frames sets the speed. Lighter objects react
  faster.
- **Exaggeration** must be balanced across elements.
- **Solid drawing:** avoid "twins" (mirror-identical sides).
- **Appeal:** characters need not be likable, only "real and interesting".
  Hard-to-read designs lack appeal.

### Jonathan Cooper, "The 12 principles of animation in video games"
URL: https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games
(excerpt from *Game Anim: Video Game Animation Explained*)

- **Anticipation and responsiveness:** player moves need short anticipation:
  "Too long and the move will feel unresponsive". Enemy anticipation
  (telegraphing) "is desirably longer", and stronger attacks get longer
  anticipation (risk versus reward).
- **Overlap:** "A common mistake most junior animators make is to have all
  elements of a character start or arrive at the same time." Follow-through
  sells weight.
- **Slow in/out:** "Objects that burst into full speed immediately can look
  weightless". Weight can be added in the follow-through instead.
- **Timing:** "The faster a move, the less weight, and vice versa." Held poses
  give actions room to read.
- **Exaggeration:** "Real life never looks real enough." Keep exaggeration
  consistent across the project.
- **Readability:** "Simplicity in visual design and posing on the animator's
  part help the readability of a move." Secondary actions "must support and
  not muddy" the primary one.

### Wikipedia, "Smear frame"
URL: https://en.wikipedia.org/wiki/Smear_frame

- A smear frame simulates motion blur "in between key frames".
- Techniques:
  - elongated inbetweens: the subject is distorted over 1-2 frames
  - multiples: the subject is duplicated along the path without distortion
  - motion lines
- Smears were also a cheap substitute for other blur techniques.

## Coverage of the brief's required topics

| Topic | Sources |
|---|---|
| Palette ramps, hue shifting | Slynyrd 1; Saint11 Shading, Metals |
| Clusters, avoiding noise | Saint11 Fundamentals 1; Derek Yu |
| Jaggies, banding, pillow shading | Derek Yu; Saint11 Fundamentals 2; Pixel Parmesan |
| Selective outlining, readability on dark | Lospec (skeddles) 1 and 2; Saint11 Outlines; Derek Yu |
| Silhouette | Saint11 Character Design 1, Spaceships |
| Consistent light direction | Derek Yu; Saint11 Shading |
| Manual anti-aliasing | Pixel Parmesan; Derek Yu |
| Timing, spacing, uneven holds | Cooper; Wikipedia 12 principles; Slynyrd 9 and 53; Saint11 Easing, Character Idle |
| Anticipation, follow-through, overlap | Cooper; Wikipedia; Saint11 Impact, Squash; Slynyrd 9 |
| Squash and stretch | Saint11 Squash; Wikipedia; Cooper |
| Smear frames | Wikipedia Smear frame; Slynyrd 9; Saint11 Motion Blur |
| Ease-in/out for effects | Saint11 Easing, Explosions; Wikipedia slow in/out |
| Bullet and VFX readability | Saint11 Bullets, Explosions, Impact |
| 9-slice UI | Saint11 UI 9-Slice |

## Seen only as search snippets (not used as rule sources)

- **Pixel Grimoire,** "How to start making pixel art #4/#5" (medium.com):
  WebFetch returned HTTP 403. The snippet defined banding and pillow shading
  similarly to Pixel Parmesan.
- **Christopher Totten,** "12 principles for game animation" (gamedeveloper.com):
  not opened.
- **UFMG paper:** the snippet said enemies usually get long anticipations in
  games. Not opened. The same point is covered by Cooper, which I did read.
