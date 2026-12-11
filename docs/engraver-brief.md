# The engraver's brief

Binnacle's compass card, pin emblems, rank insignia and the board's marks are drawn in code as stand-ins. This brief is for the human engraver or illustrator who replaces them. Nothing here is final artwork: the geometry below is a working drawing to improve on, not to trace.

## What's wanted

- the compass card: the rose, the graduations and the cardinal letters (`CompassCard` in `Binnacle/Design/CompassView.swift`);
- the twelve pin emblems (`Binnacle/Design/PinEmblems.swift`);
- the seal's binnacle, pressed into the wax of sealed orders (`sealMatrix`, same file);
- the rank anchor (`AnchorShape` in `Binnacle/Design/Emblems.swift`);
- the board's four marks: the pint, the north mark, the boots and the ship (`PintShape`, `NorthMarkShape`, `WellyShape`, `ShipShape`, same file);
- the app icon (drawn today by `design/render.js` from `design/mock.html`).

The stand-ins are shown together in the `specimens` CI shot (`-demo -screen specimens`: every pin at 76 and 44 pt, the seal, an empty place, the insignia at every tier and the full ribbon rack) and in `design/keepsakes.html?mode=pins`, which draws from the same geometry (`design/emblems.js`) in a browser.

## The grid

- Each mark is on a 100-unit square, y down, as one silhouette in one colour, with thin cuts where an engraver would cut a line. That's the board marks' convention, so the switches and the pins read as one hand.
- Lines no thinner than 2.6 units, cuts no thinner than 1.6.
- It must still read at 20 pt, which is the emblem on a 44 pt pin.
- The pin strikes the emblem in relief and lights its walls from the room's light, so a silhouette with clean cuts is all the app needs: no shading, no hatching, no second colour.

## Delivery

- SVG using only absolute M, L, Q, C and Z, with a space or comma between every letter and number (`M 30 34 C 30 24 …`, as in the steps below): no arcs, transforms or strokes, and one fill colour. `Prim.parse` in `PinEmblems.swift` reads that form; a small script can respace an export that runs letters and numbers together.
- A PNG reference sheet.

## The subjects

Northern Scottish and naval, never pirate dress-up.

- **First Watch**: the first watch runs 20:00 to midnight and ends at eight bells. A ship's bell says the watch, and the crescent moon says evening, which is when a visit counts.
- **Charted Waters**: dividers walk distances off on the chart, which suits a pin for pubs in five different towns.
- **Old Hand**: a sextant, the navigator's instrument, which takes years to use well. The pin is for five years of keeping the log.
- **Shore Leave**: a double bollard with a line made fast in a figure of eight. Tied up far from home port.
- **Overland**: a cairn on the brow of a hill and the path that winds up the hillside to it. Cairns mark hill paths and summits across Scotland, and the pin is for a walk of three kilometres or more.
- **Boxing the Compass**: an eight-point rose with the cardinal points split half solid, half outline, the convention of the card's own rose and the north mark on the board.
- **All Weathers**: a sou'wester, back brim long to shed water, ties hanging, in the rain.
- **Courtesy Flag**: a yacht side on, with a small flag hoisted close up under its starboard spreader and the mast's line behind it. A yacht in another country's waters flies that country's flag there, "a courtesy that acknowledges that the vessel will respect the laws and sovereignty of that country" (RYA, Flag etiquette).
- **Northern Waters**: a saltire with a lozenge at the crossing.
- **Scapa Flow**: the Old Man of Hoy, Orkney's sandstone sea stack, with a low headland and the sea. It's drawn on one leg, as it stands today (old paintings show two, with an arch).
- **Sixty North**: a lighthouse on its rock with the parallel behind it. The north's lights are Stevenson towers, and the most northerly in Britain, Muckle Flugga, stands just past 60° N.
- **Arctic Circle**: an ice crystal, six arms with two pairs of branches each.
- **Sealed orders**: the app's namesake, a binnacle: the hood with its window, the two correcting spheres on their arms, and the pedestal. The anchor stays the rank's mark, so the seal and the rank don't share a picture.

Checked against sources on 11 December 2026: the Old Man of Hoy has stood on one leg since a storm in the early 19th century took the other; Muckle Flugga, at about 60.855° N, is Britain's most northerly lighthouse, built by Thomas and David Stevenson and first lit on 1 January 1858; the courtesy flag goes at the starboard spreader (RYA). Checked only against secondary sources: the first watch ending at eight bells. From general knowledge, not checked: cairns as waymarks on Scottish hill paths. Correct any that are wrong.

## What to avoid

- No crowns, royal cyphers, crowned or fouled anchors in laurel, or anything from a Royal Navy badge.
- No pirate imagery.
- **A rope rim on the rank's insignia.** A gold rope round a navy roundel with an anchor is a Royal Navy ship's badge without its crown: from 1919 the badges sit in a gold rope frame under the Naval Crown, and from 1940 new ships got the round frame. So from Lieutenant (tier 7) up, the insignia's gilt rim carries the compass card's own degree marks instead: 72 marks, every 5°, longer every 10°, longest every 30°, cut into the gilt. The insignia has no crown, crossed anchors, chevrons, sleeve lace or stars. Check that the anchor roundel with its graduated rim and studs is clear of any real rate, rank or ship's badge, and change it if it isn't. This is a design check, not a legal clearance.

## The pins

The form and enamel come from `BadgeID.pin` in `Binnacle/Design/Pins.swift`. Ribbon stripes are in millimetres of a 32 mm ribbon, left to right as seen.

| Pin | Form | Enamel | Finish | Emblem | Ribbon (mm of 32) |
|---|---|---|---|---|---|
| First Watch | roundel | navyLift `#1A273C` | gilt | a ship's bell under a crescent moon | navy 12 · ivory 8 · navy 12 |
| Charted Waters | shield | bottleGreen `#1E4636` | gilt | chart dividers | bottleGreen 7 · ivory 3 · bottleGreen 12 · ivory 3 · bottleGreen 7 |
| Old Hand | shield | navy `#111C2E` | gilt | a sextant | navy 7 · brass 3 · navy 12 · brass 3 · navy 7 |
| Shore Leave | roundel | oxblood `#5E1A1A` | gilt | a quayside bollard, a line made fast | oxblood 12 · ivory 8 · oxblood 12 |
| Overland | lozenge | slate `#4A5560` | gilt | a cairn beside a hill path | slate 13 · oxblood 6 · slate 13 |
| Boxing the Compass | star | ivory `#ECE3CE` | oxidised | an eight-point rose | ink 6 · ivory 6 · signal 8 · ivory 6 · ink 6 |
| All Weathers | roundel | storm `#2F3B45` | gilt | a sou'wester in the rain | ice 8 · bottleGreen 8 · brass 8 · oxblood 8 (winter, spring, summer, autumn) |
| Courtesy Flag | roundel | bottleGreen | gilt | a small flag under a spreader | saltire 11 · brass 10 · bottleGreen 11 |
| Northern Waters | shield | saltire `#1D4F91` | gilt | a saltire | saltire 12 · ivory 8 · saltire 12 |
| Scapa Flow | lozenge | saltire | gilt | the Old Man of Hoy | navy 6 · saltire 6 · ivory 8 · saltire 6 · navy 6 |
| Sixty North | star | navy | gilt | a lighthouse on its rock, the 60th parallel behind | navy 12 · ice 8 · navy 12 |
| Arctic Circle | roundel | ice `#CFE2EC` | oxidised | an ice crystal | ice 12 · saltire 8 · ice 12 |

Emblem placement, as fractions of the pin's width (the emblem's 100-unit box is this wide, centred):

| Form | Box | Vertical offset |
|---|---|---|
| roundel | 0.58 | 0 |
| shield | 0.52 | −0.03 (up) |
| lozenge | 0.46 | 0 |
| star | 0.42 (inside the medallion) | 0 |

**Ribbons.** The stripe patterns were made up for this app and haven't been checked against real medal ribbons. Check each against UK and Commonwealth medal ribbon charts and change any that match a real ribbon. A short row of the rack goes on top, centred (believed to be UK and US practice, not checked against a regulation).

## The emblems, step by step

Every emblem is on the 100 × 100 grid, y down. In `PinEmblems.swift` each is built once on the bare grid and scaled to fit, 100 units to the shorter side, centred, as `Grid` fits the board's marks:

- steps apply in order to one silhouette;
- **add** is `union`, **cut** is `subtracting`;
- **path** data uses only absolute M, L, Q and C (`move`, `addLine`, `addQuadCurve(to:control:)` with the control point first in SVG order, `addCurve(to:control1:control2:)`) and Z (`closeSubpath`);
- **stroke** is that path's `strokedPath(StrokeStyle(lineWidth: w, lineCap:, lineJoin: .round))`, in grid units;
- **rounded rect** is `Path(roundedRect:cornerRadius:style: .circular)`;
- **polygon** is a closed path through the points.

The same data is in machine-readable form in `design/emblems.js`.

### First Watch (`firstWatch`): a ship's bell under a crescent moon

1. add rounded rect x 38.5 y 9 w 11 h 12 r 4
2. cut circle centre (44, 14.5) r 2.4
3. add path `M 30 34 C 30 24 36 19 44 19 C 52 19 58 24 58 34 L 59.5 56 C 60.5 64 64 69 70 71 L 70 77 L 18 77 L 18 71 C 24 69 27.5 64 28.5 56 Z`
4. add circle centre (44, 84) r 5
5. cut rect x 16 y 36 w 46 h 2.6
6. cut rect x 16 y 65 w 58 h 2.6
7. add circle centre (77, 22) r 12.5
8. cut circle centre (83, 17.5) r 11

### Charted Waters (`chartedWaters`): a pair of chart dividers

1. add polygon (39.5, 16) (53.5, 21) (27.5, 84) (24, 93) (22.5, 84)
2. add polygon (60.5, 16) (46.5, 21) (72.5, 84) (76, 93) (77.5, 84)
3. add circle centre (50, 15) r 10
4. cut circle centre (50, 15) r 3.4
5. cut stroke `M 45 27 L 30 66` width 2, round caps
6. cut stroke `M 55 27 L 70 66` width 2, round caps
7. cut rect x 18 y 75 w 64 h 2.4

### Old Hand (`oldHand`): a sextant

A sextant face on, arc down: the frame with its graduated arc, the index arm from the pivot down to the arc with its clamp, the index mirror standing over the pivot, the horizon mirror on the frame's left leg, and the telescope across the frame looking into it. At 44 pt the arc, the legs, the arm and the telescope all read. At 20 pt it holds as a fan with a block at its head and a bar across it. Keep the frame open between its legs: filled in, it reads as a slice of pie. Leave off the handle, the shades and any maker's name, and check it's clear of any navy's branch badge that shows a sextant (not checked).

1. add path `M 10.3 74.9 C 34.3 91 65.7 91 89.7 74.9 L 83.3 65.3 C 63.2 78.9 36.8 78.9 16.7 65.3 Z` (the arc)
2. add stroke `M 50 16 L 16.2 68` width 6.4, round caps (the left leg)
3. add stroke `M 50 16 L 83.8 68` width 6.4, round caps (the right leg)
4. add stroke `M 29.3 47.9 C 41.9 56 58.1 56 70.7 47.9` width 4, round caps (the frame's brace)
5. cut stroke `M 16 72.6 C 36.9 85.1 63.1 85.1 84 72.6` width 1.6, round caps (the scale's inner rule)
6. cut stroke `M 20.8 76.2 L 19.4 78.6 M 31.4 81.2 L 30.6 83.8 M 42.6 83.4 L 42.3 86.2 M 57.4 83.4 L 57.7 86.2 M 68.6 81.2 L 69.4 83.8 M 79.2 76.2 L 80.6 78.6` width 1.6, round caps (the graduations)
7. add stroke `M 50 16 L 65.2 87.4` width 5.4, round caps (the index arm)
8. add polygon (58.5, 72.9) (65.4, 71.4) (69.9, 87.8) (61, 89.7) (its clamp on the arc)
9. add circle centre (50, 16) r 7 (the pivot)
10. cut circle centre (50, 16) r 2.6
11. add rounded rect x 41 y 1.5 w 18 h 8.5 r 1.5 (the index mirror)
12. cut rounded rect x 38.5 y 32.5 w 50 h 16 r 3 (a gap round the telescope)
13. add rounded rect x 42 y 36 w 34 h 9 r 2.5 (the telescope)
14. add rounded rect x 74.5 y 34 w 11 h 13 r 2.5 (its eyepiece)
15. add rounded rect x 28.5 y 30.5 w 8 h 20 r 1.5 (the horizon mirror)
16. cut stroke `M 32.5 34 L 32.5 47` width 1.6, round caps (its glass)

(The arc's edges are circles of radius 71 and 59.5 about the pivot, 34° either side of the vertical, each drawn as one cubic; the legs run 33° either side and the arm 12° to the right. The graduations are radial, at 6°, 16° and 26° either side, from the scale's rule out through the arc's edge.)

### Shore Leave (`shoreLeave`): a quayside bollard with a line made fast

1. add rounded rect x 14 y 73 w 72 h 9 r 2
2. add rect x 25 y 38 w 14 h 35
3. add rounded rect x 22 y 31 w 20 h 8 r 3.5
4. add rect x 61 y 38 w 14 h 35
5. add rounded rect x 58 y 31 w 20 h 8 r 3.5
6. cut rect x 14 y 71.6 w 72 h 1.6
7. cut stroke `M 39 47 L 61 60` width 9, butt caps
8. add stroke `M 39 47 L 61 60` width 5, butt caps
9. cut stroke `M 6 80 Q 9 62 24 60 L 39 60 L 61 47 L 76 47` width 9, round caps
10. add stroke `M 6 80 Q 9 62 24 60 L 39 60 L 61 47 L 76 47` width 5, round caps

(Steps 7–10 make the line that runs over the other carry a 2-unit gap round it, so the crossing reads.)

### Overland (`overland`): a cairn beside a hill path

A cairn of rough stones laid dry on the brow of a hill, and a footpath winding up the hillside to it, wide in the foreground, narrowing as it climbs and breaking into two dots below the cairn's foot. The stones are of different sizes and laid as they come, not in courses, so the heap's outline is rough; it's broader at its foot than it is tall. At 44 pt the separate stones, the hill and the path read. At 20 pt it holds as a rough cone on a mound with a dark line winding up it. Keep the heap broad at its foot and the stones rough: a tall coursed stack reads as a chimney or a beehive, a stack of rounded pebbles as a wellness logo, and a heap of round stones as cannonballs. The path starts inside the hill and stops short of the skyline, so the hill stays one piece; run it off the hill's edge and it reads as a crack. Keep it clear of Scapa Flow, the pin it could be mistaken for: no horizontal banding in the heap and no wavy line under the hill. No walker, boots or signpost.

1. add path `M 3 84 C 8 72 16 58 26 53.6 C 36 50.6 54 50.6 66 54 C 78 57.5 89 65 95 76 C 97.5 80.5 97 84.5 94 85.5 C 66 89.5 30 89.5 6 88 C 3.5 87.7 2.5 86 3 84 Z` (the hill)
2. cut path `M 36.5 85.3 C 44 84.2 51.5 83.5 58.8 81.5 C 64.3 80 71.6 78.1 73.3 72.7 C 74.6 68.7 66.2 67.8 63.2 64.8 C 62.3 63.9 61.9 62.5 61.4 61.2 Q 60.1 60.2 59.6 61.8 C 60.1 63.6 59.5 65.9 60.8 67.2 C 62.9 69.3 69.6 68.4 68.7 71.3 C 67.5 75.2 61.1 74.4 57.2 75.5 C 50.2 77.4 42.7 76.8 35.5 77.7 Q 39.6 80.8 36.5 85.3 Z` (the path)
3. cut circle centre (61.2, 58.2) r 0.9
4. cut circle centre (62.4, 55.4) r 0.9 (the path's last steps)
5. cut stroke `M 19 52.2 L 74 52.2` width 2.4, butt caps (the gap under the cairn)
6. add path `M 21.6 49.8 Q 21 47.2 23.5 46 Q 24.1 44.9 25.3 44.7 L 28.5 44.1 Q 29.8 43.9 29.8 45.2 L 30.1 49.7 Q 30.2 51 28.9 51 L 22.3 51 Q 21 51 21.6 49.8 Z`
7. add path `M 31.7 49.7 L 31.4 44.5 Q 31.3 43.2 32 42.1 L 33.7 39.4 Q 34.4 38.4 35.7 38.5 L 41 39.1 Q 42.3 39.2 42.5 40.5 L 44 49.7 Q 44.2 51 42.9 51 L 33.1 51 Q 31.8 51 31.7 49.7 Z`
8. add path `M 45.6 49.7 L 44.3 41.3 Q 44 40 45.2 40.6 L 47.8 42 Q 48.9 42.6 49.6 43.7 L 53.4 49.9 Q 54.1 51 52.8 51 L 47.1 51 Q 45.8 51 45.6 49.7 Z`
9. add path `M 55.3 49.9 L 51.5 43.7 Q 50.8 42.6 52.1 42.3 L 58.7 41.1 Q 59.9 40.8 61.2 41.3 L 67.7 43.6 Q 68.9 44 69.5 45.2 Q 72 46.8 71.5 49.8 Q 72 51 70.7 51 L 57.2 51 Q 55.9 51 55.3 49.9 Z`
10. add path `M 25.6 42 Q 25.3 38.9 28 37.4 Q 28.6 36.2 29.8 36.7 L 31.6 37.4 Q 32.8 37.9 32.1 39 L 30.7 41.2 Q 30 42.3 28.7 42.5 L 26.3 42.9 Q 25 43.1 25.6 42 Z`
11. add path `M 44.2 36.8 L 44.8 33.8 Q 45.1 32.5 46.4 32.8 L 54.3 34.9 Q 55.5 35.2 56.3 36.3 L 57.8 38.4 Q 58.6 39.5 57.3 39.7 L 50.9 40.9 Q 49.6 41.2 48.5 40.5 L 45.1 38.7 Q 43.9 38.1 44.2 36.8 Z`
12. add path `M 59.7 38.3 L 58.4 36.4 Q 57.6 35.4 58.9 35.5 L 63.6 35.7 Q 64.9 35.8 65.5 37 Q 68 38.1 67.4 40.8 Q 68 42 66.8 41.5 L 61.7 39.8 Q 60.5 39.3 59.7 38.3 Z`
13. add path `M 30 33.6 Q 29.7 30.6 32.4 29.1 Q 33 28 34.2 27.6 L 38.4 26.3 Q 39.7 25.9 40.4 27 L 42.9 30.6 Q 43.6 31.7 43.4 32.9 L 42.6 36.4 Q 42.4 37.6 41.1 37.5 L 35.5 36.9 Q 34.2 36.7 33 36.2 L 30.6 35.3 Q 29.4 34.8 30 33.6 Z`
14. add path `M 44.2 29.7 L 42.2 26.7 Q 41.4 25.7 42.7 25.5 L 48 25 Q 49.3 24.8 50.4 25.5 L 53.6 27.3 Q 54.7 28 54.8 29.3 L 55 32.1 Q 55.1 33.4 53.9 33.1 L 46.2 31.1 Q 45 30.8 44.2 29.7 Z`
15. add path `M 56.7 32.4 L 56.4 29.5 Q 56.4 28.2 57.6 28.1 L 59.6 27.9 Q 60.9 27.8 61.5 28.9 Q 64 30.2 63.5 33 Q 64.1 34.2 62.8 34.1 L 58 33.8 Q 56.7 33.7 56.7 32.4 Z`
16. add path `M 34.8 24.9 Q 34.3 22.3 36.8 21.5 Q 37.5 20.4 38.8 20.2 L 43.4 19.5 Q 44.7 19.4 45.5 20.4 L 47.1 22.4 Q 47.9 23.4 46.6 23.5 L 41.1 24.1 Q 39.8 24.2 38.6 24.6 L 35.4 25.6 Q 34.1 26 34.8 24.9 Z`
17. add path `M 49.2 22.4 L 47.7 20.5 Q 46.8 19.5 48.1 19.6 L 54.8 20.2 Q 56.1 20.4 56.8 21.4 Q 59.4 22.4 59.3 25.2 Q 60 26.2 58.7 26.4 L 57 26.5 Q 55.7 26.7 54.6 26 L 51.2 24 Q 50 23.4 49.2 22.4 Z`
18. add path `M 39.3 17.5 Q 38.9 15.1 41.3 14.6 Q 42 13.5 43.3 13.3 Q 45.8 11.3 48.7 12.7 Q 50 12.5 50.8 13.5 Q 53.7 14.5 54 17.6 Q 54.8 18.6 53.5 18.5 L 46.3 17.8 Q 45 17.7 43.7 17.9 L 39.9 18.4 Q 38.6 18.6 39.3 17.5 Z`

(Steps 6–18 are the stones, from the foot of the heap up: thirteen of different sizes, each a rounded, irregular shape with a 1.6 gap round it, its outer face bowed out where it's on the heap's edge. They were drawn as a tiling of the heap, with each stone then drawn 0.8 in from its neighbours.)

### Boxing the Compass (`boxingTheCompass`): an eight-point compass rose

Centre (50, 50), angles clockwise from north; a point at angle `a` and radius `r` is `(50 + r sin a, 50 − r cos a)`.

1. Intercardinal points (45°, 135°, 225°, 315°): add a kite through the centre, radius 8 at `a − 45°`, radius 31 at `a`, radius 8 at `a + 45°`.
2. For each cardinal point (0°, 90°, 180°, 270°), in order:
   - cut a kite through the centre, radius 13.5 at `a − 45°`, radius 49 at `a`, radius 13.5 at `a + 45°`. This is the gap that lifts it off the intercardinals;
   - add the left half solid: the triangle centre, radius 11 at `a − 45°`, radius 46 at `a`;
   - add the right half in outline: the triangle centre, radius 11 at `a + 45°`, radius 46 at `a`, closed and stroked 2.6 wide, round joins.
3. Add a circle r 6.5 at the centre, then cut a circle r 2.6.

### All Weathers (`allWeathers`): a sou'wester in the rain

1. add path `M 30 59 C 29 45 37 35 50 35 C 63 35 71 45 70 59 Z`
2. add path `M 7 67 C 11 61 22 58 34 58 L 66 58 C 78 58 86 63 92 71 C 96 77 97 85 96 93 C 89 85 80 79 69 75 C 54 70 30 69 17 70 C 12 70.5 8.5 69.5 7 67 Z`
3. cut stroke `M 28 60 C 40 57 60 57 72 60` width 2.4, round caps
4. cut stroke `M 50 38 L 50 56` width 1.8, round caps
5. add stroke `M 38 71 Q 41 80 37 90` width 2.8, round caps
6. add stroke `M 46 71.5 Q 50 81 47 91` width 2.8, round caps
7. add stroke `M 18 18 L 13 31` width 3.4, round caps
8. add stroke `M 29 10 L 24 23` width 3.4, round caps
9. add stroke `M 78 14 L 73 27` width 3.4, round caps
10. add stroke `M 89 24 L 84 37` width 3.4, round caps

### Courtesy Flag (`courtesyFlag`): a small flag flown under a spreader

A yacht side on, bow to the right, so it's seen from starboard: the hull with a strake cut along it, the mast, the forestay from the masthead to the stemhead, and the spreaders across the mast, seen a little from ahead. A small flag is hoisted close up under the starboard spreader's end, its hoist a little forward of the mast, and it flies aft across the mast's line, so the mast stands behind it: the gap round the flag breaks the mast above and below it. At 44 pt the hull, the mast, the forestay, the spreaders and the wave in the flag read. At 20 pt it holds as a boat with a mast and a flag. The flag is plain, with no stripes, crosses or stars, so it's no country's flag in particular. Keep it a flag, not a sail: small, wider than tall, with a wave in it, and clear of the forestay. Avoid anything that reads as a gallows or a crane, such as a single arm off a post with the flag hung from its end, or uprights standing on the bottom of the frame: the mast stands on the boat. No sails, no ensign at the stern, and no trident or anything else from the line-crossing ceremony.

1. add path `M 4 74 C 30 78.5 66 78.5 96 70.5 L 87 88 C 64 91.5 34 91.5 15 89.5 C 10 89 6.5 83 4 74 Z` (the hull)
2. cut stroke `M 9 80.5 C 32 84.2 66 84 90.5 77.5` width 1.6, round caps (the strake)
3. add polygon (45.5, 79) (51.5, 79) (50.7, 7) (46.3, 7) (the mast, its foot inside the hull)
4. add rounded rect x 45.3 y 4 w 6.4 h 4 r 1.2 (the masthead)
5. add stroke `M 49 6 L 94 71.5` width 2.6, round caps (the forestay)
6. add stroke `M 41.5 34 L 56 30.8` width 3.2, round caps (the spreaders)
7. cut stroke `M 54 37.5 C 49 33 43 41.5 37.5 37.5 C 33 34.5 28.5 35 24 37.5 L 24 51.5 C 28.5 49 33 48.5 37.5 51.5 C 43 55.5 49 47 54 51.5 Z` width 4.4, round caps (a gap round the flag)
8. add path `M 54 37.5 C 49 33 43 41.5 37.5 37.5 C 33 34.5 28.5 35 24 37.5 L 24 51.5 C 28.5 49 33 48.5 37.5 51.5 C 43 55.5 49 47 54 51.5 Z` (the flag)

### Northern Waters (`northernWaters`): a saltire

1. add polygon (17, 6) (94, 83) (83, 94) (6, 17)
2. add polygon (83, 6) (94, 17) (17, 94) (6, 83)
3. cut polygon (50, 38) (62, 50) (50, 62) (38, 50)
4. add polygon (50, 43) (57, 50) (50, 57) (43, 50)

### Scapa Flow (`scapaFlow`): the Old Man of Hoy, a sea stack

1. add path `M 2 82 L 2 56 Q 8 52 14 54 L 20 62 L 23 72 L 27 82 Z` (the headland)
2. add path `M 40 82 L 38.5 62 C 37.5 50 40 38 42 27 L 43.5 16 C 45 11.5 53 11.5 55 16 L 57 30 C 59 42 61 54 60.5 66 L 62 82 Z` (the stack)
3. cut stroke `M 41.5 28.5 L 57 29.5` width 1.6, round caps
4. cut stroke `M 39 41 L 59 42` width 1.6, round caps
5. cut stroke `M 38.5 53 L 60.5 54.5` width 1.6, round caps
6. cut stroke `M 38.5 65 L 61 66` width 1.6, round caps
7. cut stroke `M 3 68 L 22 70` width 1.6, round caps
8. add stroke `M 4 89 C 14 84 22 84 32 89 C 42 94 50 94 60 89 C 70 84 80 84 96 89` width 4.6, round caps (the sea)

(Cuts 3–7 are the sandstone's bedding.)

### Sixty North (`sixtyNorth`): a lighthouse on a rock, the sixtieth parallel behind it

1. add rect x 3 y 51 w 94 h 2.6 (the parallel)
2. cut path `M 37.5 33 L 62.5 33 L 66.5 79 L 33.5 79 Z` (a gap round the tower)
3. add path `M 41 33 L 59 33 L 63 78 L 37 78 Z` (the tower)
4. add rect x 37.5 y 29 w 25 h 4.5 (the gallery)
5. add rect x 42.5 y 18 w 15 h 11 (the lantern)
6. add path `M 42.5 18.5 Q 50 8 57.5 18.5 Z` (its dome)
7. add rect x 49 y 6 w 2 h 5
8. cut rect x 44.8 y 20.2 w 4.4 h 6.6
9. cut rect x 50.8 y 20.2 w 4.4 h 6.6
10. cut rounded rect x 47 y 67 w 6 h 11.5 r 3 (the door)
11. cut rect x 48.5 y 43 w 3 h 5 (a window)
12. add path `M 12 93 L 22 81 L 33 77.5 L 67 77.5 L 79 81 L 89 93 Z` (the rock)
13. cut rect x 30 y 76.4 w 40 h 1.6

### Arctic Circle (`arcticCircle`): an ice crystal

Centre (50, 50), angles clockwise from north, as for the rose.

1. Six arms at `k × 60°`: add a line from the centre to radius 44, stroked 6 wide, round caps.
2. On each arm, at radius 22 and at radius 34: add two branches at the arm's angle ±55°, 14 long (at 22) and 10 long (at 34), stroked 4.5 wide, round caps.
3. Add a hexagon of circumradius 11, its vertices at `30° + k × 60°`; cut a hexagon of circumradius 5.5.

### Sealed orders (`sealMatrix`): a binnacle, pressed into the wax

1. add circle centre (50, 18.5) r 3.2 (the finial)
2. add path `M 32 44 C 32 30 40 21 50 21 C 60 21 68 30 68 44 Z` (the hood)
3. cut rounded rect x 44 y 29 w 12 h 8 r 2 (its window)
4. add rounded rect x 28.5 y 43 w 43 h 7.5 r 1.5
5. add rect x 21 y 45 w 10 h 3.8
6. add rect x 69 y 45 w 10 h 3.8
7. add circle centre (14.5, 46.9) r 9 (a correcting sphere)
8. add circle centre (85.5, 46.9) r 9
9. add path `M 38.5 50.5 L 61.5 50.5 L 58.5 58 C 56 66 56 72 60 80 L 40 80 C 44 72 44 66 41.5 58 Z` (the pedestal)
10. add rounded rect x 27 y 80 w 46 h 8.5 r 2 (the foot)
11. cut rect x 28.5 y 49.6 w 43 h 1.6
12. cut rect x 27 y 79.2 w 46 h 1.6

The rank's anchor is `AnchorShape` in `Binnacle/Design/Emblems.swift`, unchanged.
