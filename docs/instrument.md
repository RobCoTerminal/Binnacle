# The instrument: how the compass moves and how it's lit

The compass should feel like a real object in your hand. That comes from one rule: everything it shows is driven by a physical value: the heading, the tilt, the sun or moon overhead, the compass's own lamp, its wear. Nothing moves on a loop, and no light is painted on.

The physics and the light are worked out in `BinnacleCore` (`Instrument.swift`, `Lighting.swift`, `Sky.swift`, `Attitude.swift`). It's plain arithmetic, so it's tested on Linux. The app reads the sensors, steps the instrument once a frame, and draws the pose that comes back.

## Principles

1. **Driven, never decorative.** Every movement and highlight is a readout of a real quantity. If a value isn't known (no compass in the Simulator, no position yet), the instrument holds still under a fixed studio light.
2. **One light in the world.** The key light is the real sky over you: the sun by day, its afterglow at dusk, the moon at night, and a faint glow from overhead. It's fixed in the world. Turn round or tilt the phone, and the highlights slide and the shadows swing the way they would on brass on a chart table. The binnacle lamp is the exception. It's fixed to the instrument and lights the card once the sun is 6° below the horizon. A real binnacle's lamp did the same job.
3. **Height decides shadow.** Each part has a height. Its shadow's offset and softness come from that height and the one light. Print on the card casts nothing; the pointer casts a tight shadow on the card; the card a softer one on the bowl; the whole instrument a broad one on the wool.
4. **Motion comes from mechanics.** The card is a magnetised disc in liquid. Its swing is set by a natural frequency and a damping ratio, its restoring torque goes as the sine of the error, and part of the liquid's drag follows the bowl. The pointer is a spring on the card. The card rocks on its pivot when the bowl tips. An air bubble rises to the top of the domed glass, which makes it a spirit level. The constants live in `Instrument.Tuning`, with the reason for each.
5. **Liquid Glass only where Apple means it.** Apple's guidance is "Don't use Liquid Glass in the content layer." The two floating buttons (logbook and settings) take system glass, in one `GlassEffectContainer`, untinted. Sheets and navigation bars take it from the system. The compass crystal is content, so it is our own glass, built from the same vocabulary: lensing at the rim, a specular highlight from a light in the world, Fresnel reflection of the sky.
6. **Texture below noticing.** Lathe rings, brushing and twill stay under the threshold where you'd see them as a pattern.
7. **Light changes like eyes adapt.** Changes of light take about a second when it's getting darker and half a second when it's getting brighter.
8. **Calm and legible.** Under Reduce Motion the card is critically damped, the card doesn't rock, there's no parallax, and the light follows only the slow resting pose. The card is never lit below 62 % of full, so it stays readable at night. Papers, like the card, are never lit below 62 %.

## Pace

A ship's binnacle compass is tuned slow on purpose, so the roll of the ship doesn't throw the card about: its card takes something like 15 s to a minute to settle. A hand-bearing compass settles in a couple of seconds. Binnacle keeps the hand compass's pace (natural frequency 3.4 rad/s, damping ratio 0.55: about 13 % overshoot, settled in about 2 s), because you carry it while walking, not steering. The look is the binnacle; the timing is the hand compass.

## Wear

A bubble in a real compass is a fault: the liquid has shrunk or seeped out over the years. So a new Binnacle has none. The bubble appears once the patina passes 0.12 and grows with it (`Instrument.bubbleRadius(patina:)`).

## Heights

As fractions of the compass's radius *r* (half its full width):

| Part | Height | Over |
|---|---|---|
| The instrument | 0.10 | the wool |
| The nameplate | 0.05 | the wool |
| The switchboard | 0.02 | the wool |
| A switch's shoe | 0.02 | the board |
| A switch's slot | −0.012 | the board |
| The card | 0.04 | the bowl floor |
| The crown: its top, its bead, its skirt's foot | 0.083, 0.053, 0.021 | the card |
| The pointer | 0.018 | the card |
| The painted centre cap (pictures without shaders) | 0.03 | the card |

Pins are not at the compass's scale, so their heights are fractions of the pin's own width (`Relief.Pin`):

| Part | Height | Over |
|---|---|---|
| The pin | 0.04 | the wool |
| The star's medallion | 0.012 | the rays |
| The emblem | 0.02 | the enamel |
| The cloison | 0.006 | the enamel |
| The enamel's cell wall (a depth) | −0.008 | the gilt |
| The seal | 0.03 | the wool or the paper |

`Instrument.Pose.shadow(height:)` turns a height into a shadow offset. `Pose.shadowStrength` says how dark shadows are: strong under one bright light, faint under a sky that lights everything. The crown casts one shadow, swept from its skirt's disc to its bead's, each moved for its own height.

## Brass

The bezel, the crown over the pivot, the pointer and the lubber mark on the bezel are brass, lit per pixel by `Binnacle/Design/Brass.metal`. `docs/metal-spec.md` is the full model, with what was checked and what's still open. `design/instrument.html` is the same metal in the browser.

- **Turned, not brushed.** A round instrument ring is finished on a lathe, so its tool marks are fine concentric grooves. They show as two opposed wedges of light that follow the light round, not the phone.
- **A heavy crown.** The centre is a stepped, turned crown: a polished dome, a cove, a bead, a knurled skirt, a round foot and a garnet jewel. It stands 0.083 r over the card, casts a crisp shadow, and when you tilt the phone its dome slides against the card.
- **One environment, from the pose.** Bare metal has no diffuse light of its own: it mirrors what's round it, tinted by its colour. Everything the brass mirrors comes from the pose: the sky over a horizon, your head, the dark room below, the wool beside it, the lit card under the liquid, and the sun or moon and the lamp as small sharp shapes. So highlights stay brass-yellow and never go plastic white.
- **Wear.** Patina tarnishes the brass, most in the hollows; the crest and the outer lip are wiped bright. Verdigris grows only on an old bezel, and only where water stands: the seam at the glass, the throat's foot and the step's corner. The crown sits in the sealed bowl, so it tarnishes evenly and never greens. Each serial weathers its own way. One fault is still open: in sun and lamplight a heavily worn ring reads lighter, not darker (see the end of the spec's section 13).
- **Pictures without shaders** keep the painted brass. Share cards draw the compass with its shaders, as the app does, but without the sender's Increase Contrast and Reduce Transparency (`CompassView.forPicture`), since run 50236439048 showed `ImageRenderer` draws them; the painted brass is their fallback (`CardLayout.compassShaders`).
- **Pins and the rank insignia** are the generated set, relit in the app by `Keepsake.metal` (not this brass model) and exactly as approved on cards ("Keepsakes", below). Scapa Flow's pin is painted in code.
- **Increase Contrast** lays the engraving in solid ink over the brass and outlines the lubber mark.

## Inside the glass

The glass is a spherical dome whose radius of curvature is 1.8 times the glass's own radius (`Tuning.domeRatio`), about as curved as a marine dome compass.

- **The glint** is the key light's reflection. It sits where the dome faces halfway between the light and your eye.
- **The rim catch** is a low light that misses the dome's face and catches its edge instead, as a bright arc on the light's side.
- **The bubble** rests at the dome's highest point. Lying flat, that's the middle; held up to read, it rides against the rim at twelve o'clock.
- **Parallax.** The card sits 0.05 below the glass and the bowl floor 0.10. When you change your grip they appear to slide toward your eye, the way a coin in a cup moves with your head against the rim, and the shift fades over about 2.5 s as the resting pose catches up. iOS's wallpaper parallax uses the same idea. Only a real gravity reading becomes the remembered grip, so the view doesn't slide at launch.

## Sky and lamp

`Lighting.sky(at:coordinate:)` works out the sun and moon from the standard low-precision almanac formulas (`Sky`). Their position, colour and strength are summed into one key light, plus an ambient fill and the lamp:

| Phase | Sun altitude | Key light | Lamp |
|---|---|---|---|
| Day | 12° and up | the sun, warm white | out |
| Low sun | −1° to 12° | the sun, reddening toward the horizon | out |
| Twilight | −6° to −1° | afterglow low on the sun's side, cool violet | coming on |
| Night | below −6° | the moon, brighter the fuller it is, plus the faint sky | lit |

`Lighting.studio` is a fixed light from the upper left, for still pictures: share cards, the icon, and anywhere the sky isn't known.

The app's demo mode lights the compass as Leith at 21:41 on 23 December 2026: a full moon 52° up in the south-east, with the lamp lit. `-sky day` (an equinox noon, the sun 34° up in the south) and `-sky dusk` (the sun 3° below the horizon) give the other two looks.

## Touch

Tapping the glass is a knock, like tapping a barometer. The pivot frees, the card jumps a little and rocks toward where you pressed, and the bubble is pushed away from your finger. A double tap still takes a fresh bearing.

## In the app

`InstrumentDriver` (`Binnacle/Model`) owns the loop. A display link steps the instrument once a frame: up to 120 Hz while the card moves, 60 Hz while it only drifts (under 3°/s), and 30 Hz or less once it has been still for 0.75 s. Low Power Mode or a hot phone caps it at 60. It reads gravity and rotation from Core Motion, heading from Core Motion's north-referenced attitude (true north when location is allowed), and recomputes the sky every 15 seconds and whenever it restarts. On a cold start it waits up to half a second for the first motion sample rather than draw a guessed pose. Only the small views that move read the per-frame pose. The nameplate reads a copy of the light that's republished only when it visibly changes, and the wool reads a slower, smoothed one.

The pointer's target is `model.pointerBearing`: the chosen pub's true bearing, or 0 in north mode, on the same spring.

`CompassView` draws a pose; `LiveCompass` draws the driver's pose and handles taps. Share cards draw a still pose under the studio light, with the shaders (the painted brass as the fallback). The crystal and the lens are Metal shaders in `Binnacle/Design/Materials.metal`; the brass is in `Binnacle/Design/Brass.metal`, and its views are in `Binnacle/Design/TurnedBrass.swift`.

Demo mode drives the same loop with a hand-held sway (`Demo.gravity(at:)`) and a fixed sky. `-tour` adds two knocks and two target changes on a timer, then opens the board and throws the needle to north, for the CI video.

### North mode

With the needle switch on N, Binnacle is a plain compass. The pointer's target is 0, so the same pointer spring (6 rad/s, damping 0.75; 1 under Reduce Motion) lays it on the card's north point, covering the red ray as a real pointer would. The plate reads the card under the lubber line, not the raw sensor: `InstrumentDriver.lubber` is `normalize(−pose.card)` in whole degrees, republished only when it changes and at most ten times a second, with the point name from `CompassPoint.Reader` (1.5° of hysteresis). It says true when the heading is true north (Core Motion's true north, or magnetic plus the location's declination), magnetic otherwise. There is no course to be on, so there's no on-course glow or haptic. The cardinal detents still tick.

### The board

The switchboard is flat wool lifted 6 % and 0.02 r off the room, lit by `room` like the nameplate, with a brass hairline on its top edge. Its spring is 13 rad/s, damping 0.82 (1 under Reduce Motion). Its landing haptic is timed and weighted by `BoardThrow.settle`. The switches' shoes are flat brass on `room`, in engraved slots 0.012 r deep. The over-centre detent (gives way at half travel, returns at 0.35, give 0.55, rebound 1.5 %) is `ThrowSwitch`. Nothing on the board moves unless a finger, VoiceOver or the tour moves it.

### Keepsakes

Pins, papers and seals are lit by `room`, like the wool and the board; on cards and in previews, by the studio light. A pin is struck once and doesn't wear: wear is the compass's readout.

The pins (all but Scapa Flow), the two insignia bases, the seal and the paper are the generated set (`design/art/`, "Into the app"). Each piece was painted under one light, so `Binnacle/Design/Keepsake.metal` relights it per pixel from its normal map: it works out how much more or less each facet faces the room's light than the painted one, takes the gilt's painted highlight off where the room's light doesn't put one, and adds a highlight where the room's light is stronger. A little painted light stays: on the enamel, the oxidised brass and the wax, the painted gloss is scaled by how the room's light reaches it, but not moved. Every light is first turned 26° clockwise about the face's normal, which takes the studio light (320° clockwise from up, 44° up) onto the light the set was painted in (346°, at the same height). So under the studio light each piece is exactly as approved, and the shader isn't run there: cards show the approved art. In the room a piece's highlights sit a steady 26° clockwise of the room's light, at its true height. That turn is Claude's default; re-baking the masters to the studio light is the owner's call. A generated piece is never lit brighter than approved (Claude's default too), and its shadow falls from its own outline by the true room light. The insignia's studs are struck in code over the generated base, in its gilt and its turned light. The paper is flat, lit only by the room's level. The generated seal's rose is raised.

The enamel's sheen is the light's reflection in its slight dome, so it shows only where the dome faces halfway between the light and the eye: with the light near the face's normal, a soft spot toward the light, about as wide as the code-drawn gloss, and the rest of the field dark; with the light low, none on the enamel. Its exponent (384) is Claude's default from stage 2. At stage 1's 48 a light near the normal lit every flat pixel of the field at once, an even milky veil out to the ring (CI run 50196529024; `design/art/README.md`, "Into the app").

Under Increase Contrast a generated piece takes a dark line where its enamel meets its metal, so the emblem and the rims stand out from the enamel as the code-drawn pins' outlines do. It's read from the enamel's weight in the normal map's material channel, so oxidised brass and gilt count as the same metal: steps between them, such as the oxidised faces the mask leaves on Boxing the Compass's gilt rays, take no line. How dark it goes (0.7, `KeepsakeArt.contrastWalls`) is Claude's default. The seal is one material, so it doesn't change, as the code-drawn seal doesn't. Cards ignore Increase Contrast.

Scapa Flow's pin is struck in code, and so is any piece missing from the app (and everything under `-art code`, in the demo). On those no highlight is drawn where the light doesn't put it: the enamel's gloss sits where its slight dome faces halfway between the light and the eye, the emblem's walls catch the light on the side facing it, and the code-drawn seal's wax is a hollow, lit on its far wall. The code-drawn gilt (the body, the bevel, the cloison, the star's rays, the relief and the reverse's letters, in `Strike.Gilt` and `Strike.Metal.gilt`) is graded onto the generated set's gilt, so Scapa Flow and the pin's back in the reveal read as the same metal as the pieces beside them. That grade is Claude's default from stage 2, fitted on CI's specimens shot; it doesn't touch `Palette`'s brass, so the compass and its plates are as they were.

The one motion is the reveal when something is earned. The wax cracks and the pin turns over, lit by the room light turned into the pin's own frame, so the bevel's light, the walls and the gloss sweep across it as it turns; the generated face takes the turned light every frame. Past edge-on its back shows, which is drawn in code. It plays once. Under Reduce Motion the seal fades out and the pin fades in, lit, without turning.

`PinLight` (`Binnacle/Design/Pins.swift`) is the room light reduced to what a pin reads, its direction rounded to 2° and its levels to 0.02, so a case of pins redraws only when the change would show. For the generated set, `KeepsakeRelight` (`BinnacleCore`) packs it, with the studio light, into the 23 values `Keepsake.metal` reads, both turned into the frame the set was painted in.

## What this can't do

Nothing outside the app can show a live compass. Widgets are archived snapshots refreshed a few dozen times a day. Lock Screen widgets are monochrome. Live Activities update in discrete steps and can't read location or heading. Leaving widgets out was a default of Claude's, and the owner has asked for the compass as a Lock Screen or home-screen piece: see "Open to the owner" in `plan.md` for what can be built.
