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
- **Charted Waters**: dividers walk a passage off on the chart, one leg at a time ("ten different pubs, one bearing at a time").
- **Admiralty Chart**: the chart itself, rolled at both ends, with a four-point rose and rhumb lines running out of it inside a neat line.
- **Shore Leave**: a double bollard with a line made fast in a figure of eight. Tied up far from home port.
- **Long Haul**: a capstan with its bars shipped, for the long pull.
- **Boxing the Compass**: an eight-point rose with the cardinal points split half solid, half outline, the convention of the card's own rose and the north mark on the board.
- **All Weathers**: a sou'wester, back brim long to shed water, ties hanging, in the rain.
- **Crossing the Line**: the trident of the old line-crossing ceremony, standing over a double rule. Here the line is a border.
- **Northern Waters**: a saltire with a lozenge at the crossing.
- **Scapa Flow**: the Old Man of Hoy, Orkney's sandstone sea stack, with a low headland and the sea. It's drawn on one leg, as it stands today (old paintings show two, with an arch).
- **Sixty North**: a lighthouse on its rock with the parallel behind it. The north's lights are Stevenson towers, and the most northerly in Britain, Muckle Flugga, stands just past 60° N.
- **Blue Nose**: an ice crystal, six arms with two pairs of branches each. Blue Nose is the old name for having crossed the Arctic Circle by sea.
- **Sealed orders**: the app's namesake, a binnacle: the hood with its window, the two correcting spheres on their arms, and the pedestal. The anchor stays the rank's mark, so the seal and the rank don't share a picture.

Some of these facts are from general knowledge, not checked against a source: the Old Man of Hoy on one leg; Muckle Flugga as Britain's most northerly lighthouse, just past 60° N; "Blue Nose" for crossing the Arctic Circle by sea; the first watch ending at eight bells. Correct any that are wrong.

## What to avoid

- No crowns, royal cyphers, crowned or fouled anchors in laurel, or anything from a Royal Navy badge.
- No pirate imagery.
- **The rank's rope rim.** From Lieutenant (tier 7) up, the insignia's plain gilt rim becomes a laid rope of 40 strands. It echoes the rope frame round Royal Navy ships' badges (from general knowledge, not checked). It has no crown, and the insignia has no crossed anchors, chevrons, sleeve lace or stars. Check that the anchor roundel with its rope rim and studs is clear of any real rate, rank or ship's badge, and change it if it isn't. This is a design check, not a legal clearance.

## The pins

The form and enamel come from `BadgeID.pin` in `Binnacle/Design/Pins.swift`. Ribbon stripes are in millimetres of a 32 mm ribbon, left to right as seen.

| Pin | Form | Enamel | Finish | Emblem | Ribbon (mm of 32) |
|---|---|---|---|---|---|
| First Watch | roundel | navyLift `#1A273C` | gilt | a ship's bell under a crescent moon | navy 12 · ivory 8 · navy 12 |
| Charted Waters | shield | bottleGreen `#1E4636` | gilt | chart dividers | bottleGreen 7 · ivory 3 · bottleGreen 12 · ivory 3 · bottleGreen 7 |
| Admiralty Chart | shield | navy `#111C2E` | gilt | a chart on rollers, a rose and rhumb lines | navy 7 · brass 3 · navy 12 · brass 3 · navy 7 |
| Shore Leave | roundel | oxblood `#5E1A1A` | gilt | a quayside bollard, a line made fast | oxblood 12 · ivory 8 · oxblood 12 |
| Long Haul | lozenge | slate `#4A5560` | gilt | a capstan, its bars shipped | slate 13 · oxblood 6 · slate 13 |
| Boxing the Compass | star | ivory `#ECE3CE` | oxidised | an eight-point rose | ink 6 · ivory 6 · signal 8 · ivory 6 · ink 6 |
| All Weathers | roundel | storm `#2F3B45` | gilt | a sou'wester in the rain | ice 8 · bottleGreen 8 · brass 8 · oxblood 8 (winter, spring, summer, autumn) |
| Crossing the Line | roundel | bottleGreen | gilt | a trident over a double rule | saltire 11 · brass 10 · bottleGreen 11 |
| Northern Waters | shield | saltire `#1D4F91` | gilt | a saltire | saltire 12 · ivory 8 · saltire 12 |
| Scapa Flow | lozenge | saltire | gilt | the Old Man of Hoy | navy 6 · saltire 6 · ivory 8 · saltire 6 · navy 6 |
| Sixty North | star | navy | gilt | a lighthouse on its rock, the 60th parallel behind | navy 12 · ice 8 · navy 12 |
| Blue Nose | roundel | ice `#CFE2EC` | oxidised | an ice crystal | ice 12 · saltire 8 · ice 12 |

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

### Admiralty Chart (`admiraltyChart`): a chart on rollers with a rose and rhumb lines

1. add rect x 17 y 21 w 66 h 58
2. add rounded rect x 11 y 14 w 78 h 10 r 5
3. add rounded rect x 11 y 76 w 78 h 10 r 5
4. cut stroke `M 13 19 L 87 19` width 1.4, round caps
5. cut stroke `M 13 81 L 87 81` width 1.4, round caps
6. cut stroke `M 22.5 29 L 77.5 29 L 77.5 71 L 22.5 71 Z` width 1.8, round caps
7. cut circle centre (38, 50) r 14
8. add polygon (38, 38) (41, 47) (50, 50) (41, 53) (38, 62) (35, 53) (26, 50) (35, 47)
9. cut stroke `M 52.5 50 L 73 50` width 1.8, round caps
10. cut stroke `M 50.5 42.5 L 73 33.5` width 1.8, round caps
11. cut stroke `M 50.5 57.5 L 73 66.5` width 1.8, round caps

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

### Long Haul (`longHaul`): a capstan with its bars shipped

1. add stroke `M 8 26 L 33 20` width 7, round caps
2. add stroke `M 92 26 L 67 20` width 7, round caps
3. add rounded rect x 26 y 11 w 48 h 19 r 5
4. cut rect x 26 y 18 w 48 h 2
5. add path `M 31 30 L 69 30 C 58 42 58 56 69 68 L 31 68 C 42 56 42 42 31 30 Z`
6. add rounded rect x 24 y 68 w 52 h 8 r 2
7. add rounded rect x 18 y 76 w 64 h 9 r 2.5
8. cut rect x 26 y 29.2 w 48 h 1.8
9. cut rect x 24 y 67.2 w 52 h 1.8
10. cut rect x 18 y 75.2 w 64 h 1.6
11. cut stroke `M 41 33 C 47 43 47 55 41 65` width 2, round caps
12. cut stroke `M 59 33 C 53 43 53 55 59 65` width 2, round caps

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

### Crossing the Line (`crossingTheLine`): a trident over a double rule

1. add rect x 5 y 60 w 90 h 4.6
2. add rect x 5 y 67.5 w 90 h 2
3. cut rect x 43.5 y 56 w 13 h 16
4. add rect x 47.5 y 15 w 5 h 70
5. add rounded rect x 45 y 84 w 10 h 8 r 2
6. add polygon (43, 19) (50, 4) (57, 19) (52.5, 16.5) (47.5, 16.5)
7. add stroke `M 25 39 Q 50 49 75 39` width 5, round caps
8. add stroke `M 26.5 39.5 Q 22.5 28 24.5 17` width 5, round caps
9. add polygon (18.5, 21) (24, 6) (30.5, 20) (26.5, 18.5) (22, 18.5)
10. add stroke `M 73.5 39.5 Q 77.5 28 75.5 17` width 5, round caps
11. add polygon (69.5, 20) (76, 6) (81.5, 21) (78, 18.5) (73.5, 18.5)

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

### Blue Nose (`blueNose`): an ice crystal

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
