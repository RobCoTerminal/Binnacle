# The generated set: pins, insignia, seal and paper

Route A of `design/art-tests/README.md`, run on 12 December 2026 with the owner's yes ("Continue with route A. I want to see the badges and art pieces stand out unique, tasteful, beautiful and blended well together. I don't want to see typical AI slop generations. Proceed with finesse and aesthetic attention."). These are the finished masters. The app draws them from an asset catalog that `tools/catalog.py` writes, relit by the room light, with its own code-drawn pins (`PinEmblems.swift`) kept as the fallback. That's built and checked on Linux, and waits on its first CI run: "Into the app", at the end.

## What's here

| Path | What |
|---|---|
| `pins/` | 14 pieces at 1024 px, transparent: the 11 pins, the two rank insignia bases, and the seal. Each fills 86% of the frame, as the working drawings do. |
| `normals/` | A normal map for each, aligned pixel for pixel, for lighting them with the compass's light. Encoding: R = (1 − nx)/2, G = (1 + ny)/2, B = (1 + nz)/2, with x to the right and y up; flat is (128, 128, 255). |
| `paper.png` | The certificate paper, 1752 × 2336 (3:4), cotton laid. One stock serves all three documents; `keepsakes.html` changes only their words. |
| `preview/` | `set.jpg` (the set large on navy), `set-small.png` (at 132 px, 44 pt at 3×, the logbook's size), `relit.gif` (the light going round five pieces). |
| `prompts.json` | The prompt that made each finished piece, and the seal's, the paper's and the normal maps'. Models and settings only: no job IDs or links. |
| `masks/` | The four forms (roundel, shield, lozenge, star) at 2048 px, drawn from the mock-up's own form paths. |
| `tools/` | The finishing scripts, below. `tools/fixes/` holds three one-off retouches, each written for one piece. `tools/catalog.py` writes the set into the app ("Into the app"). |

**Scapa Flow** (the Old Man of Hoy) isn't in the set yet. It's waiting on the owner.

## The set

| Piece | Form | Enamel | Metal | Made in | Retouched with |
|---|---|---|---|---|---|
| First Watch | roundel | navy lift #1A273C | gilt | master | `reseat --parts 2` |
| Sixty North | star | navy #111C2E | gilt | master | |
| Charted Waters | shield | bottle green #1E4636 | gilt | round 3 | |
| Old Hand | shield | navy #111C2E | gilt | round 3 | |
| Northern Waters | shield | saltire blue #1D4F91 | gilt | round 3 | `fixes/northernWaters.py` (the rim) |
| Shore Leave | roundel | oxblood #5E1A1A | gilt | round 3 | `reseat` |
| All Weathers | roundel | storm #2F3B45 | gilt | redo (round 4) | |
| Courtesy Flag | roundel | bottle green #1E4636 | gilt | round 3 | `reseat` |
| Arctic Circle | roundel | ice #CFE2EC | oxidised | redo (round 5) | `unring` |
| Overland | lozenge | slate #4A5560 | gilt | redo (round 5) | `fixes/overland.py` (the path's head, the relief) |
| Boxing the Compass | star | ivory #ECE3CE | oxidised | round 3 | `reseat`, `fixes/boxingTheCompass.py` (the rose's centre and arms) |
| Insignia, ratings | roundel | navy #111C2E | gilt | round 3 | `share` (the officers' anchor) |
| Insignia, officers | roundel | navy #111C2E | gilt | round 3 | `reseat`, `retile` |
| Seal | wax | red wax | | round 2 | `heal` |
| Paper | | ivory | | round 2 | `despeck` |

Every piece but the paper (which has no transparency) then takes `opaque`, last of all.

The insignia are bases: the eleven studs that count promotions stay code-drawn on top, because they're a readout that changes.

## How it was made

**Generation.** GPT Image 2.6 at xhigh, 2K, with a transparent background, 3.5 credits a piece. Each pin prompt gave every reference image one job, in words:
- a crop of the app's own compass, for the brass only;
- the working drawing of that pin (`design/art-tests/refs/`, rendered from `keepsakes.html` by `tools/render-refs.js`), for its form, enamel, emblem and placement;
- for every piece after the two masters, the approved First Watch master, for the rim, the relief, the flush enamel, the light and the camera. The masters themselves (First Watch and Sixty North) had a bell there instead, for how fully the relief is sculpted and the enamel's finish.

Three pieces added a fourth reference: Sixty North for Boxing the Compass's star and medallion ring, and, in the two round-5 redos, Boxing the Compass for Arctic Circle's oxidised relief and Charted Waters for Overland's flatness. The seal (a compass rose) and the paper came from round 2. Each piece's normal map is Nano Banana 3 at 2K (0.75 credits) from the generated piece itself.

**Choosing.** Every round was judged on navy at full size and at 132 px. That meant critics looking for faults and blind readers saying what each emblem is. Redos were made only where a piece failed: All Weathers (round 4: a softer oilskin hat and finer rain), Arctic Circle and Overland (round 5: the emblem at the drawing's size, flat relief, no scratches). Courtesy Flag and Old Hand kept their round-3 pieces, after a critic found the redos no better.

**Finishing** (`tools/finish.py`, the piece and its normal map together, so the two stay aligned):
1. Crop to the piece and scale it into its form's box. The box's proportions come from the form's mask, so a piece drawn a little narrow (the shields came back 7% narrow) returns to the drawing's proportions.
2. True up the roundels: measure the outline's radius all the way round and scale the piece onto a true circle, angle by angle. The generated roundels were 2–4.5% out of round.
3. Trim the outline with the form's mask. The stars skip this: their rays follow the approved star, not the drawing.
4. Grade in Lab: the enamel to the palette's hex, the gilt to the compass's brass (#9F8259), and the oxidised brass to #4E3B28, each keeping its own spread of light and dark.
5. Even out the turned rims' baked sheen (`--sheen`), so the light the app adds isn't fighting one painted in the same place.

**Retouching** (`tools/post.py`, again the piece and its normal map together):
- `reseat` lifts an emblem off the enamel, fills the enamel behind it, and sets it back at the working drawing's size and centre. The emblems had come back 1.2–1.3 times too big.
- `share` gives the ratings' insignia the officers' anchor, so both ranks carry one anchor.
- `unring` takes out a thin gilt ring inside Arctic Circle's enamel, with its light and shadow. That ring is the drawing's cloison line, which no other piece in the set has. The band is filled with the piece's own enamel from either side, set on the level the enamel has where it lands.
- `retile` re-cuts the officers' degree ring. The generated ring had 70 marks drifting up to 2° off a 5° grid, with two missing near north. Every mark is lifted (the brass behind it is filled from half a mark away), then each 5° place takes the nearest real mark of its length, turned about the ring's own centre. So there are 72 marks: long every 30°, middle every 10°, short between, as on the compass card. The brushing and the cut of the marks are the piece's own.
- `heal` takes out the seal's ten air bubbles (round pits; the wax's own creases stay). The level comes from round each pit, the fine texture from the wax a little way round the rim.
- `despeck` takes the paper's five foxing specks out and keeps its mottling and laid lines.
- `opaque` is the last step for every pin, insignia base and the seal. The generator's alpha stops at 252–254, so a face laid over the app's navy would let it through by a percent. The ramp is stretched so the face is fully opaque and the antialiased edge keeps its shape, and the faint haze round a piece is cleared: the seal's black haze (about 97,000 pixels at alpha 1–3), faint specks at alpha 1 round the three shields (73 to 463 pixels each) and one pixel on Overland. Only alpha changes where a piece shows; under fully clear pixels the colour is set to black. Run it once: a second pass would stretch the edges again.

**One-off retouches** (`tools/fixes/`, after a second critic's pass, below). Each is written for its piece as it stood before the fix: its measurements and starting points are that piece's, so a regenerated piece needs the script re-measured. Each works on the piece and its normal map together and copies alpha unchanged. With `opaque` after it, each rebuilds the files in `pins/` and `normals/` byte for byte from the pieces before it.
- `boxingTheCompass.py` sets the rose on the dial's centre. It sat about 9 px right and 6 px high, and its south and west points were 8–10 px longer than north and east (about 186–188 px from the hub against 177–178). The dial's inner disc moves by whole pixels, so the move resamples nothing. South and west are then shortened along their own length only (an 8% squeeze along each arm, never across it), to about 177 px like the others.
- `overland.py` recuts the path's last steps. The generator cast them as two raised eyelets above a wide rounded head; the drawing has two plain dots above a narrow tip. The eyelets are healed into the hill and the dots and narrower walls are cut with the path's own edge, measured from the path. It also flattens the normals of the stones' and the hill's tops beyond the 3–4 px chamfer at their edges: the colour shows them flat, but the normal map had them faceted and domed, so they lit as shapes the colour doesn't have.
- `northernWaters.py` brings the shield's rim from about 77 px to its sisters' 64. The cross-section is remapped through its own landmarks (the bevel's middle, the bead's flanks, the enamel's edge) onto the mean of Charted Waters' and Old Hand's. The brushed face isn't squeezed, which would make its brushing finer than theirs: its brushing is carried in whole-pixel copies from either side, and a strip is left out. (The first pass resampled the brushing, which took about a quarter off its finest detail and left a seam on the lower flanks; its reviewer sent it back.)

**The seal** was framed by the round-2 sheet method (crop to the wax, pad to a square it fills 86% of), not by `finish.py`. `tools/frame_normal.py --seal` framed its normal map to match.

## Rebuilding

The generated originals aren't in the repo: they are 2K files, about 7 MB a piece with its normal map, and they stay in the owner's Higgsfield history. With them in `raw/`, their normal maps in `normals-raw/`, the framed seal and its normal map as `seal.png` and `seal-n.png` (below), and, in bash (zsh doesn't split `$T` and `$P` into words), `T="python3 -I -B design/art/tools/finish.py"`, `P="python3 -I -B design/art/tools/post.py"`, `REF=design/art-tests/refs`:

```sh
mkdir -p v2 v3 v4
$T raw/firstWatch.png roundel '#1A273C' gilt v2/firstWatch.png --normal normals-raw/firstWatch.png --normal-out v2/firstWatch-n.png --sheen 0.7
$T raw/shoreLeave.png roundel '#5E1A1A' gilt v2/shoreLeave.png --normal normals-raw/shoreLeave.png --normal-out v2/shoreLeave-n.png --sheen 0.7
$T raw/allWeathers.png roundel '#2F3B45' gilt v2/allWeathers.png --normal normals-raw/allWeathers.png --normal-out v2/allWeathers-n.png --sheen 0.7
$T raw/courtesyFlag.png roundel '#1E4636' gilt v2/courtesyFlag.png --normal normals-raw/courtesyFlag.png --normal-out v2/courtesyFlag-n.png --sheen 0.7
$T raw/arcticCircle.png roundel '#CFE2EC' oxidised v2/arcticCircle.png --normal normals-raw/arcticCircle.png --normal-out v2/arcticCircle-n.png --sheen 0.7
$T raw/chartedWaters.png shield '#1E4636' gilt v2/chartedWaters.png --normal normals-raw/chartedWaters.png --normal-out v2/chartedWaters-n.png
$T raw/oldHand.png shield '#111C2E' gilt v2/oldHand.png --normal normals-raw/oldHand.png --normal-out v2/oldHand-n.png
$T raw/northernWaters.png shield '#1D4F91' gilt v2/northernWaters.png --normal normals-raw/northernWaters.png --normal-out v2/northernWaters-n.png
$T raw/overland.png lozenge '#4A5560' gilt v2/overland.png --normal normals-raw/overland.png --normal-out v2/overland-n.png
$T raw/sixtyNorth.png star '#111C2E' gilt v2/sixtyNorth.png --normal normals-raw/sixtyNorth.png --normal-out v2/sixtyNorth-n.png --trim off
$T raw/boxingTheCompass.png star '#ECE3CE' oxidised v2/boxingTheCompass.png --normal normals-raw/boxingTheCompass.png --normal-out v2/boxingTheCompass-n.png --trim off --oxide-dark 0.92 --oxide-quiet 0.85
$T raw/insigniaRating.png roundel '#111C2E' gilt v2/insigniaRating.png --normal normals-raw/insigniaRating.png --normal-out v2/insigniaRating-n.png --sheen 0.7
$T raw/insigniaOfficer.png roundel '#111C2E' gilt v2/insigniaOfficer.png --normal normals-raw/insigniaOfficer.png --normal-out v2/insigniaOfficer-n.png

$P reseat v2/shoreLeave.png v2/shoreLeave-n.png $REF/shoreLeave.png v3/shoreLeave.png v3/shoreLeave-n.png --enamel '#5E1A1A'
$P reseat v2/firstWatch.png v2/firstWatch-n.png $REF/firstWatch.png v3/firstWatch.png v3/firstWatch-n.png --enamel '#1A273C' --parts 2
$P reseat v2/courtesyFlag.png v2/courtesyFlag-n.png $REF/courtesyFlag.png v3/courtesyFlag.png v3/courtesyFlag-n.png --enamel '#1E4636'
$P reseat v2/boxingTheCompass.png v2/boxingTheCompass-n.png $REF/boxingTheCompass.png v3/boxingTheCompass.png v3/boxingTheCompass-n.png --enamel '#ECE3CE'
$P reseat v2/insigniaOfficer.png v2/insigniaOfficer-n.png $REF/insigniaOfficer.png v3/officerReseat.png v3/officerReseat-n.png --enamel '#111C2E'
$P share v2/insigniaRating.png v2/insigniaRating-n.png v2/insigniaOfficer.png v2/insigniaOfficer-n.png $REF/insigniaRating.png v3/insigniaRating.png v3/insigniaRating-n.png --enamel '#111C2E'
$P retile v3/officerReseat.png v3/officerReseat-n.png v3/insigniaOfficer.png v3/insigniaOfficer-n.png --enamel '#111C2E'
$P unring v2/arcticCircle.png v2/arcticCircle-n.png v3/arcticCircle.png v3/arcticCircle-n.png --enamel '#CFE2EC'
$P heal seal.png seal-n.png v3/seal.png v3/seal-n.png
$P despeck raw/paper.png design/art/paper.png

F=design/art/tools/fixes
python3 -I -B $F/boxingTheCompass.py v3/boxingTheCompass.png v3/boxingTheCompass-n.png v4/boxingTheCompass.png v4/boxingTheCompass-n.png
python3 -I -B $F/overland.py v2/overland.png v2/overland-n.png v4/overland.png v4/overland-n.png
python3 -I -B $F/northernWaters.py v2/northernWaters.png v2/northernWaters-n.png v4/northernWaters.png v4/northernWaters-n.png

# last, once: the newest version of each piece into the set
for k in firstWatch sixtyNorth chartedWaters oldHand northernWaters shoreLeave allWeathers courtesyFlag \
         arcticCircle overland boxingTheCompass insigniaRating insigniaOfficer seal; do
  for d in v4 v3 v2; do [ -f $d/$k.png ] && break; done
  $P opaque $d/$k.png design/art/pins/$k.png && cp $d/$k-n.png design/art/normals/$k.png
done
python3 -I -B design/art/tools/sheet.py design/art design/art/preview
```

The scripts need Python 3 with NumPy and Pillow. `render-refs.js` and `render-masks.js` need Node with Playwright.

## Checks

- **Blind reading at 132 px.** Fresh agents with no context named all 14 emblems. Least certain: Northern Waters' saltire (0.35, which could read as a "cancel" cross), Overland (0.55), All Weathers (0.60) and Shore Leave (0.70).
- **Critics** at full size found the problems the retouching fixed: emblems too big, roundels out of round, the brass split by form, baked rim sheen, two different anchors on the insignia, the 70-mark ring and the seal's pinholes.
- **Retouching was checked at 3–8×**, with contrast stretched, and relit from two sides. No seams, halos, ghosts or flat patches showed. Each `retile` patch was also measured: none moves the brass's low-frequency brightness by more than 8 levels.
- **A second critic** went over the finished set at full size, relit, and against the drawings, and raised 11 points, some with more than one part. Each was checked again by an agent that hadn't raised it, measuring for itself:
  - Four were judged real faults. Two are fixed in `tools/fixes/`, each by one agent and passed by another that hadn't made the fix, at 3–12×, contrast stretched, relit from four to eight directions: Boxing the Compass's off-centre rose and Northern Waters' wide rim (two passes). The third, the alpha, is the `opaque` step, checked by measurement: every face is now at 255 from 3 px inside its edge, and `opaque` changes no colour wherever a piece shows.
  - The fourth, a notch in the bevel at the foot of Old Hand's index arm, turned out not to be one. A fix was made, and its reviewer rejected it: the drawing and `emblems.js` end the arm in a round cap that stands below the clamp's lower edge, and the notch is where the cap leaves that edge. The foot is left as it was.
  - Overland's path and cairn were judged by design, but the check found where the pin departs from the drawing: the path's last steps cast as raised eyelets above a wide head, and a normal map that lights the stones and hill as faceted and domed where the colour is flat. That retouch was optional; Claude made it, and its reviewer passed it the same way as the two fixes above.
  - By design, and left: Arctic Circle and Boxing the Compass oxidised (`keepsakes.html`), Northern Waters' colour and saltire, Overland's size, Sixty North's parallel line (but see its gap, below), All Weathers' rain, First Watch's lighter navy, and Boxing the Compass's split points.
- **Lighting.** Relit with their normal maps (`preview/relit.gif`), the highlights move over the relief, the rims and the grooves as the light goes round. The re-cut marks' normals turn with the marks.

## Credits

Route A spent **88.5 credits** of the 135 approved (965.81 after round 2, 877.31 after): 21 GPT Image pieces at 3.5, redos included, 5 Nano Banana 3 comparison pieces at 0.75, and 15 normal maps at 0.75. With round 2's 34.5 the night's total is 123. The retouching, the one-off fixes and `opaque` are pixel work and spent nothing.

## Open questions for the owner

- **The seal's device** is the compass rose, Claude's lean after the blind test (the binnacle read as a "diving helmet" or a "fire hydrant" at seal size). It can be switched to the binnacle.
- **Scapa Flow** is held: its reference import wasn't approved.
- **Northern Waters' saltire** is the least legible emblem at 132 px.
- **Overland's light.** The tops of its hill and stones now light flat, as their colour shows them; only their edges catch the light. Before the fix they lit domed and faceted, with more relief but not matching the colour. The earlier normal map is in commit e0425a1 if that relief is wanted.
- **Boxing the Compass's outer star.** Its diagonal rays reach about 400–409 px from the centre at their tips (384–390 along the exact diagonals, since they sit 2–3° off them), against Sixty North's 375–384 and the drawing's 369. Noted, not changed.
- **Sixty North's parallel line** runs into the lighthouse; the drawing stops it about 12 px short on each side. That fix was optional and Claude left it, because Sixty North is the approved master. It can be cut back.
- **The shields' emblems** measure larger than their drawings, by three agents' measurements, which agree: Charted Waters and Old Hand about 1.2–1.3×, Northern Waters about 1.1×. `reseat` set the reseated pieces at 1.05× by its own measure. All three were named in the blind reading at 132 px, so the question is how heavy they look beside the reseated pins.
- **The seal's rose** has eight even points; Boxing the Compass's rose is split, light and dark. They could be made to match, or kept different on purpose.
- **Turn or re-bake.** In the app every light is turned 26° about the face's normal, so the approved look is kept exactly and a piece's highlights sit a steady 26° clockwise of the room's light (Claude's default, built). Re-baking the masters to the studio light instead would take the offset away and move the approved look ("Into the app", below).
- **The code-drawn seal's device.** The fallback seal, drawn in code, still bears the binnacle, where the generated seal is the rose. Changing it means changing `keepsakes.html`, `emblems.js`, `PinEmblems.swift` and `engraver-brief.md` together.
- **Scapa Flow, a hybrid.** Besides a generated piece, there's a middle way: Overland's generated lozenge, its enamel graded from slate to saltire blue, with the Old Man of Hoy drawn in code over it and lit by the same shader. It would be generated art in a held pin, so it waits for the owner's yes.
- **The ribbons, the pin's back and the empty places** stay code-drawn (Claude's default). A woven texture for the ribbons, and the back and the empty places drawn from the art's own outline, are options.
- **Lossy images for the pieces.** HEIF could roughly halve the pieces' 5.4 MB of PNGs. The normal maps stay lossless: JPEG and AVIF measured 11–31° of error at the 99th percentile.
- **The cloison on the code-drawn pins.** Scapa Flow and the fallback pins still draw the cloison line, which no generated piece has (`unring` took Arctic Circle's out). Dropping it, for cohesion with the set, means changing `keepsakes.html`, `render-refs.js`, `Relief.Pin.cloison` and the Heights table in `docs/instrument.md` with it. Left in for now (Claude's default).

## Into the app

Built on 18 December 2026 and checked on Linux. Nothing here has been built by Xcode or seen on a simulator or a phone yet: the next CI run is the first (`docs/log.md`, 18 December, says what its shots should show). The owner asked for the set to go in, "perfectly blended with the full system" (17 December). How it goes in is Claude's, and each choice below is Claude's default, which he can change (`docs/plan.md`, "Open to the owner").

The app draws the eleven pins, the two insignia bases, the seal and the paper as approved, and relights each piece per pixel from its normal map by the room light, so it takes the same sky as the compass. Under the studio light (share cards and previews) every piece is exactly as approved. The code-drawn pieces stay as the fallback: Scapa Flow's pin (held), any piece missing from the bundle (logged once, category `art`), and everything under `-art code` (demo only, for comparing shots). The insignia's studs, the ribbons, the pin's back in the reveal, the empty places, and the paper's rope, rules and words stay code-drawn.

| File | What it does |
|---|---|
| `tools/catalog.py` | Writes `Binnacle/Assets.xcassets/Keepsakes/` and the table the app reads it by, `Binnacle/Design/KeepsakeCatalog.swift`. Both are generated: change the script or the set, not them. |
| `Binnacle/Design/Keepsake.metal` | `keepsake`, the relight, and `keepsakeProbe`, the CI probe's swatches. |
| `BinnacleCore/Sources/BinnacleCore/KeepsakeRelight.swift` | Packs the room light and the studio light into the 23 values `keepsake` reads, turned as below. Platform-free, with 7 tests. |
| `Binnacle/Design/KeepsakeArt.swift` | The lookup, `ArtPiece` (a piece, relit, over its shadow) and `ArtShadow`. |
| `Binnacle/Screens/KeepsakeProbe.swift` | `-screen art-probe` (demo only): what CI reads to settle how SwiftUI hands the shader its colour and its normal map. |

`PinView`, `WaxSeal`, `RankInsignia` and the promotion paper take the generated piece where there is one, and draw in code where there isn't.

**Rebuilding the catalog.** From the repo root:

```sh
python3 -I -B design/art/tools/catalog.py
```

It needs Python 3 with NumPy and Pillow. It clears the catalog folder, writes it and the Swift table again, and reads back what it wrote, in about 35 seconds; its last line before "wrote" is "checked 79 image sets". Run it again after changing any piece, normal map or the paper, and commit both outputs. For each piece it:
1. Sorts the pixels into materials by k-means in Lab, weighted toward chroma, from `finish.py`'s targets: enamel, gilt, and on Arctic Circle and Boxing the Compass oxidised brass. Boxing the Compass's star comes out gilt and its rose oxidised, so the shader has three material slots.
2. Decodes the normals and smooths them by σ = 2 px at 1024, weighted by coverage. With the raw normals the highlight glittered on thin beads and the enamel looked like orange peel.
3. Gives the enamel a slight dome (0.25), as the code-drawn gloss assumes. The enamel's texture stays in its colour.
4. Fits the gilt's diffuse, D = a + b·max(0, N·L), per channel in linear light, over the gilt outside its painted highlight, under the light the set was painted in (below). That's each entry's `giltFit`.
5. Resamples to each size class: the piece premultiplied, with Lanczos, in float, then back to straight alpha (not through Pillow's RGBA resize, which premultiplies by itself: doing both left a pale fringe round every piece, caught in review); the normals averaged over each pixel's area, weighted by coverage, and renormalised; the materials averaged the same way, weighted by coverage, so the clear surround's class doesn't bleed into the rim's edge.
6. Writes `<name>-<class>`, the piece as approved and only resampled (RGBA), and `<name>-<class>-n` (RGB, opaque): R = (1 − nx)/2 and G = (1 + ny)/2, the set's own encoding, and B the material: 0 enamel, 0.5 oxidised brass, 1 gilt, or on the seal its wax. The shader rebuilds z. The clear surround is exactly (128, 128, 255), and the shader relies on that.

Every image set is 3x only, lossless, its template-rendering intent original, and the folder provides the namespace `Keepsakes/`. With 3x only, a piece's natural size stays its pixels ÷ 3 and a 2x phone gets the same file, so a card rendered at 3x there stays sharp. With 2x and 3x slots, app thinning would give a 2x phone only the 2x file. `check()` reads all of this back: the namespace, the exact list of sets and nothing else in the folder, one 3x entry in each set, every piece RGBA and every normal map RGB at its class's size, each normal map's texel (1, 1) at (128, 128, 255), and the paper at 990 × 1290 px RGB.

**Size classes.** Each class is written at the frame of its largest use: the span ÷ 0.86 × 3.

| Piece | Classes: frame, used for | Uses (pt) |
|---|---|---|
| Pins | L 684 px, 100 pt and up; M 266, 50 and up; S 154, under 50 | 196, 150, 140; 76; 44 |
| Insignia | L 238, 50 and up; S 154, under 50 | 68, 56 (51 and 49: the 56 on the promotion cards); 44, 38 |
| Seal | L 534, 100 and up; M 224, under 100 | 153, 120, 109; 64, 62, 58, 56 |
| Paper | 990 × 1290 px | one |

In the app's own uses a piece is drawn at most about 1.4 times smaller than its file on a 3x phone (the 140 pt pin and the 109 pt seal, from L), and about 2.1 times on a 2x phone (the SE, and the iPhone 11, the owner's floor). No mipmaps are assumed. The SE's probe decides whether a 2x phone should choose the class by pixels instead. In all, 79 image sets and 9.4 MB of PNGs: pieces 5.4 MB, normal maps 2.2 MB, the paper 1.7 MB. `Assets.car` may come out larger.

**The paper.** Its painted light is taken out by dividing linear light by a broad blur of its luminance: the centre goes from L* 91.4 to 90.0, the corners from about 86.5–89 to 89.5–90.3. Its mean, (235, 226, 207), is within about a level of `Palette.ivory` (#ECE3CE). It's cropped from 3:4 to 330 × 430 pt (990 × 1290 px), `PromotionPaper`'s width and least height, so at the default size it's drawn 1:1. The band between the 150 pt caps wraps into itself (a 36 px cross-fade), and the bottom cap starts as the band does, so a taller sheet (larger text) repeats the band rather than stretching it. A whole number of bands leaves no seam; a part band leaves one faint line.

**The light.** Every piece was painted under one light, at azimuth 346° clockwise from up, fitted on all 14 masters (SD 6.6°) and confirmed by the half-vectors of the painted highlights. The fit put its height at 40°; the shader and the gilt fit take it at 44°, the studio light's own height. Every light is turned clockwise about the face's normal by a fixed 26°, the angle that takes the studio light (`PinLight.studio`, 320° clockwise from up and 44° up) onto 346°. Each light keeps its true height, and a light straight overhead stays overhead. So:
- under the studio light every term below is exactly neutral, and the piece comes back unchanged;
- in the room, a piece's highlights sit a steady 26° clockwise of the room's light. That shows most in the 38 pt insignia in the compass screen's header, beside a compass lit by the true light, and on the service-record card, where the compass is lit at 320° and the pins as painted.

Shadows fall by the true room light, from each piece's own outline (`ArtShadow`, by `DropShadow`'s rule).

`keepsake` then works, per pixel, in linear light:
- **R, the shape.** How much more or less the facet faces the room's light than the painted one: shape(n, l, k) = (1 − k) + k·max(0, n·l) / max(l.z, 0.25), the room's over the painted. Its key share k scales with the code's shadow rule, so a soft sky flattens the relief as the code's walls do. The 0.25 floors stop a grazing light from blowing up, and R stays inside each material's range: brass never goes matte and never blows out.
- **X, the painted highlight, on the gilt only.** About half of the gilt's brightness pattern is painted highlight. X is what stands above the gilt's diffuse fit inside the painted light's lobe, weighted by smoothstep(0.15, 0.6) of that lobe. T keeps the share of it the room's light also puts there, capped by the room key's strength and colour.
- **E, a new highlight**, only where the room light's lobe is stronger than the painted one's. It's grey on enamel and wax, where a coloured one turned them lilac at dusk.
- **Tint.** The room's brass level over the studio's (`Relief.tint`'s rule: never below 0.9), held at 1 or below. So a piece is never lit brighter than approved, as `Color(rgb:)` already holds every code-drawn pin's tint.
- The result is ((I − X)·R + X·T + E)·tint, where I is the approved piece.
- **Increase Contrast** darkens the relief's steep walls, read from the normal map: × (1 − 0.55·(1 − smoothstep(0.6, 0.92, n.z))). That's a readout of the shape, not painted light. On navy enamel it may outline more than it separates: judge it on `increase-contrast/specimens`. The one-line alternative is to give no piece under Increase Contrast, so the code-drawn pins show with their own outlines.

Taking the painted light off (X) is for the gilt only: on the wax it left ghost blotches. So on the enamel, the oxidised brass and the wax the painted gloss is scaled by R where the room's light doesn't reach it, but it stays where it was painted.

| | k | p | ks | R range | Painted highlight | New highlight |
|---|---|---|---|---|---|---|
| Enamel | .45 | 48 | .05 | .70–1.5 | scaled | grey |
| Oxidised brass | .60 | 10 | .06 | .60–1.8 | scaled | the key's colour × (0.91, 0.78, 0.47) |
| Gilt | .85 | 24 | .32 | .55–2.2 | found and moved | the key's colour × (0.91, 0.78, 0.47) |
| Wax (the seal) | .80 | 32 | .16 | .50–2.0 | scaled | grey |

k is the key's share of a facet's light, p the highlight's exponent (a softer light widens it: p / (1 + 3·softness)), and ks the new highlight's strength. They were tuned on the masters under the demo's day, night and dusk lights. Where B is filtered between materials, at an edge, the constants mix.

**How the normal map arrives.** Apple's documentation doesn't say whether an image passed to a shader is decoded to linear or colour-converted. Texel (1, 1) of every normal map is the flat (128, 128, 255), so the shader reads it: if its red arrives under 0.35 (the flat texel decoded to linear reads about 0.22), the map arrived decoded, and the shader encodes it back. The probe records which way CI got it. If blue arrives under 255, the map was colour-converted, and the fallback is its raw bytes passed with `Shader.Argument.data(_:)` and sampled in the shader (not built).

**Cards and previews.** Under the studio light the model gives the master back exactly (R = 1, T = 1, E = 0, tint = 1), so `ArtPiece` doesn't run the shader there. A card draws the approved PNG, its shadow from its alpha and, for the insignia, the code-drawn studs. Nothing is baked, and whether `ImageRenderer` can render a shader with an image argument stops mattering. Cards ignore Increase Contrast, as they ignore Bold Text: a card is the same picture for everyone.

**The insignia's studs** are drawn in code over the generated base from 44 pt up, where the code put them: 0.355 of the span out on the ratings', 0.345 on the officers', inside navy fields that reach 0.407 and 0.380. Their domes are the generated gilt, measured on the bases: #E0D8B0 (L* 86) at the centre, #A08158 (L* 56) at 0.6 and #55442D (L* 30) at the rim, where the code's #FBF0CC, brass and dark brass would read as bright beads. Their highlights take the turned light the base is lit by, and they take its tint. Tier 0 stays at 0.55 opacity, applied to the insignia as one layer, so its shadow doesn't show through the base.

**The seal** is the generated rose everywhere: the award's halves, sealed orders in the logbook, the detail sheet, the paper's foot and the specimens. Its rose is raised, where the code-drawn seal's device is pressed in.

**The paper** is the stock, flat, lit only by the room's level. The rope and rules are drawn over it, and the two are made one layer before the shadow, so only the sheet casts one.

**The reveal** is as before: the wax cracks, the pin turns over, the haptic. The generated pin's face takes the turned light every frame, and past 90° the code-drawn back shows, swapped edge-on. `KeepsakeArt.warmUp()` compiles the shader at launch, so the seal's first frame doesn't wait on it.

**Turn or re-bake** (the owner's call):
- Turn, built: the approved look is kept exactly, and the highlights sit a steady 26° clockwise of the room's light.
- Re-bake: the masters relit once, offline, to the true studio light, and then no turn. The approved look moves by ΔE 2.7–3.7 (mean) on the gilt pieces and 7.6 on the seal, so it needs his sign-off. It would be a `--rebake` flag in `catalog.py`, not written.

Shadows use the true light either way.

**Checked, on Linux**, with Claude's scratch scripts (not in the repo):
- `catalog.py`'s own check, above.
- The shader ported to Python line for line and run on the shipped files, against the model it was cut down from (Claude's relighting study of 17 December, model D: run on the 1024 px masters, with the sharp normals for the diffuse and smoothed ones for the highlight, its materials from a separate mask and a 3 px fade at the edge). At display size, under the demo's day, night and dusk lights: on eight pieces at L, ΔE mean 0.35–0.98 and p95 1.86–5.07 (the worst, the officers' insignia by day); at M and S, on seven, mean 0.74–1.33 and p95 2.82–5.73 (the highest p95, First Watch at S by day). Under the studio light, 0.000 levels in all 15 cases.
- `Keepsake.metal` compiled as C++ against stand-ins for Metal and run on five of the shipped pieces: within 0.025 levels of the port (float32 against the port's float64); under the studio light its premultiplied output equals its input; a normal map handed over decoded to linear comes out within 0.012 levels of the same map as stored.
- `KeepsakeRelight`'s 7 tests. The Swift packing and the port's agree within 5 × 10⁻⁷.
- The app's type-check against the stand-ins, in the Swift 6 language mode (`scripts/check.sh`).

Not checked yet: Xcode's build; Metal's own rules (address spaces, the project's fast math, `constant` materials passed by value); everything on SwiftUI's side; and the look, which only the shots and a phone can show. In the port, a light near the face's normal (the probe's light 80° up) turns First Watch's dark enamel an even milky veil, where the code-drawn gloss is a spot: by the ring, from (23, 37, 61) to (49, 58, 76). Nothing is tuned until a shot shows it; raising the enamel's exponent is the fix.

`tools/relight.py`, which made `preview/relit.gif`, is a preview only: a simpler model, not exact under the studio light. The app's model is `Keepsake.metal`.
