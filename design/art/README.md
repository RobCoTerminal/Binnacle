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
- **The mask's enamel outside the field.** `catalog.py` classes it as gilt on every pin and both insignia bases (`FIELD_ONLY`, Claude's default, 18 December: Boxing the Compass first, the rest the same day; "Into the app", step 1). It was the gilt's brightest highlights on the rims, and dark texels on the silhouette's edge, which the k-means put with the enamel; CI run 50236439048 showed them as dark specks on the rims under Increase Contrast; run 50274972688 showed none. Taking a piece out of `FIELD_ONLY` gives it back the mask the k-means made. Specks inside a field's outline, on an emblem's lit edges, are left as the k-means made them (up to about 70 texels at L), since the rule keeps whatever the field encloses so that windows in it stay enamel.
- **The cloison on the code-drawn pins.** Scapa Flow and the fallback pins still draw the cloison line, which no generated piece has (`unring` took Arctic Circle's out). Dropping it, for cohesion with the set, means changing `keepsakes.html`, `render-refs.js`, `Relief.Pin.cloison` and the Heights table in `docs/instrument.md` with it. Left in for now (Claude's default).

## Into the app

Built on 18 December 2026 and checked on Linux. Stage 1 was built and seen in CI run 50196529024 (`docs/log.md`, 18 December); stage 2 (below) tuned the three faults that run showed and was seen in run 50236439048, and the two faults that run showed were fixed, which run 50274972688 bore out but for the 68 pt insignia's anchor shank edge (below). The owner asked for the set to go in, "perfectly blended with the full system" (17 December). How it goes in is Claude's, and each choice below is Claude's default, which he can change (`docs/plan.md`, "Open to the owner").

The app draws the eleven pins, the two insignia bases, the seal and the paper as approved, and relights each piece per pixel from its normal map by the room light, so it takes the same sky as the compass. Under the studio light (share cards and previews) every piece is exactly as approved. The code-drawn pieces stay as the fallback: Scapa Flow's pin (held), any piece missing from the bundle (logged once, category `art`), and everything under `-art code` (demo only, for comparing shots). The insignia's studs, the ribbons, the pin's back in the reveal, the empty places, and the paper's rope, rules and words stay code-drawn.

| File | What it does |
|---|---|
| `tools/catalog.py` | Writes `Binnacle/Assets.xcassets/Keepsakes/` and the table the app reads it by, `Binnacle/Design/KeepsakeCatalog.swift`. Both are generated: change the script or the set, not them. |
| `Binnacle/Design/Keepsake.metal` | `keepsake`, the relight, and `keepsakeProbe`, the CI probe's swatches. |
| `BinnacleCore/Sources/BinnacleCore/KeepsakeRelight.swift` | Packs the room light and the studio light into the 23 values `keepsake` reads, turned as below. Platform-free, with 7 tests. |
| `Binnacle/Design/KeepsakeArt.swift` | The lookup, `ArtPiece` (a piece, relit, over its shadow) and `ArtShadow`. |
| `Binnacle/Screens/KeepsakeProbe.swift` | `-screen art-probe` (demo only): what CI reads to settle how SwiftUI hands the shader its colour and its normal map. |
| `tools/grain.py` | Not the set's: writes the share cards' grain tile (`Binnacle/Assets.xcassets/Cards/grain.imageset`, a folder of its own, since `catalog.py` clears `Keepsakes/`), the same every time; `--check` rebuilds it and compares. |

`PinView`, `WaxSeal`, `RankInsignia` and the promotion paper take the generated piece where there is one, and draw in code where there isn't.

**Rebuilding the catalog.** From the repo root:

```sh
python3 -I -B design/art/tools/catalog.py
```

It needs Python 3 with NumPy and Pillow. It clears the catalog folder, writes it and the Swift table again, and reads back what it wrote, in about 80 seconds; its last line before "wrote" is "checked 79 image sets". Run it again after changing any piece, normal map or the paper, and commit both outputs. For each piece it:
1. Sorts the pixels into materials by k-means in Lab, weighted toward chroma, from `finish.py`'s targets: enamel, gilt, and on Arctic Circle and Boxing the Compass oxidised brass. Boxing the Compass's rose comes out oxidised, so the shader has three material slots. Its star does not come out all gilt. The mask classes the shaded face of each outer ray as oxidised, about half the rays' pixels (52% at L, 54% at M), with specks on the ring. So since stage 1 those faces take the oxidised brass's relighting constants (`OXIDE` in `Keepsake.metal`), and only the lit faces take the gilt's. On Arctic Circle a thin ring on the rim's inner step, and patches at its outer edge, are classed oxidised the same way. This is a known property of the shipped mask, not a choice; changing it means a new mask and a new catalog, not tried.
   The k-means also put the gilt's brightest highlights with the enamel: they are as pale as an ivory or ice enamel (Boxing the Compass, Arctic Circle), or, near-white with a cool cast, closer in colour to a dark enamel than to the warm gilt, since the k-means weighs colour above lightness (the tops of the rims on All Weathers, Courtesy Flag, Charted Waters, Old Hand and Overland). The dark texels on the silhouette's edge went with a dark enamel too. On Boxing the Compass at L that was a 2 px stripe down the north ray's ridge, the upper edges of the north-west and north-east rays, dots on the east and west ridges, the top of the ring's outer edge and a stretch of its inner lip at the bottom right: 511 px of B = 0 on the rays (1.5% of their pixels) and 397 px at 0.50–0.58 of the radius. At M they were partial weights (73 px with B under 128). Under Increase Contrast the line followed them, and under every light but the studio's they took the enamel's relighting constants. On the other pieces CI run 50236439048 showed them as dark specks on the rims (on All Weathers, a dashed line along its top rim's highlight). Fixed on 18 December, Claude's default and the owner's to change: on every pin and both insignia bases (`FIELD_ONLY` in `catalog.py`; Boxing the Compass first, the rest the same day), any enamel outside the field's outline is gilt. The field is the largest patch of opaque enamel (alpha over 0.5), since the k-means often puts the clear surround with a dark enamel, and among all the enamel the surround would be the largest patch. The outline is the field with whatever it encloses, so windows in it stay enamel: the rose's open halves and hub, Sixty North's lighthouse, Courtesy Flag's sail, Old Hand's sextant, the gap between Shore Leave's bollards. Texels with B under 128 outside the outline, at L, M and S, went from Charted Waters 972, 85, 22; Old Hand 909, 125, 51; Courtesy Flag 683, 38, 0; All Weathers 521, 39, 5; Northern Waters 472, 100, 29 (all on the silhouette's edge); Overland 411, 21, 1; Arctic Circle 215, 2, 0; and 5 or fewer at L on First Watch, Shore Leave, Sixty North and the ratings' insignia, to none. On Boxing the Compass at S the texels on the ring's inner lip, which also cover the edge of the field, read 128–206. The enamel's dome no longer tilts what was moved (normals moved by up to 6.6°), and the gilt fit leaves it out as painted light. The fit still moves a little, since the normals it reads near those pixels lost the dome too: each value by under 0.004, the fitted diffuse by under 0.6 levels. Inside the fields a few specks on the emblems' lit edges are still classed enamel (282 px at 1024 px on Boxing the Compass; up to about 70 texels at L on the others). `check()` asserts, for each piece in `FIELD_ONLY` at every size class, that no texel with B under 128 lies outside the field's outline, as that map has it or as the piece's largest map has it, scaled down (Overland's hill cuts its field in two at S). So a later edit can't bring the specks back unseen: without the rule it fails on every piece but the officers' insignia, which had none.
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
- **Increase Contrast** darkens a line where enamel meets metal, read from the enamel's weight wE = saturate(1 − 2B), the one the shader mixes the materials by. It takes the difference of wE one texel either side, not halved: gx = wE(right) − wE(left) and gy = wE(below) − wE(above), and the light is × (1 − 0.7·smoothstep(0.1, 0.5, √(gx² + gy²))). That's a readout of the piece's materials, not painted light. wE is 1 on enamel and 0 on oxidised brass and gilt alike, so the line skips the steps between the two metals and the oxidised faces the mask leaves on gilt (step 1 above). The seal is one material, its wax, and doesn't change. Stage 1 darkened the relief's steep walls instead (below, "Stage 2"). The one-line alternative is still to give no piece under Increase Contrast, so the code-drawn pins show with their own outlines.

Taking the painted light off (X) is for the gilt only: on the wax it left ghost blotches. So on the enamel, the oxidised brass and the wax the painted gloss is scaled by R where the room's light doesn't reach it, but it stays where it was painted.

| | k | p | ks | R range | Painted highlight | New highlight |
|---|---|---|---|---|---|---|
| Enamel | .45 | 384 (stage 1: 48) | .05 | .70–1.5 | scaled | grey |
| Oxidised brass | .60 | 10 | .06 | .60–1.8 | scaled | the key's colour × (0.91, 0.78, 0.47) |
| Gilt | .85 | 24 | .32 | .55–2.2 | found and moved | the key's colour × (0.91, 0.78, 0.47) |
| Wax (the seal) | .80 | 32 | .16 | .50–2.0 | scaled | grey |

k is the key's share of a facet's light, p the highlight's exponent (a softer light widens it: p / (1 + 3·softness)), and ks the new highlight's strength. They were tuned on the masters under the demo's day, night and dusk lights; the enamel's p was raised in stage 2. Where B is filtered between materials, at an edge, the constants mix: linearly, but the exponent in log space. B runs from enamel through oxide to gilt, so an edge texel with enamel in it mixes the enamel's 384 with the oxide's 10, never the gilt's: half enamel (B 64), it takes 62, where a linear mix gave 197. Mixed linearly, those enamel-side texels lost their highlight under the day light and read as 1 px dark lines along the edges in CI run 50236439048. Run 50274972688 bore it out on most edges (the probe's day tile's darkened edge texels went from 54 to 4), but not where a texel is about half enamel: there the mixed exponent is still about 50 to 100, the day light's highlight stays near nothing, and the 68 pt insignia's anchor shank edge didn't move. The shader's Python port had predicted more (65 texels to 11 on the officer's insignia at L). None of these texels is darker than both its neighbours: each is a step from gilt to enamel pushed darker, a thinner gilt edge.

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

**Stage 2** (18 December 2026), from CI run 50196529024's shots. Each choice here is Claude's default, the owner's to change. The run settled the transport: the output is gamma-encoded (swatch 0 reads 128), the normal map arrives as stored (128, 129, 254) and at its own 684 px on both phones, and plain and relit match under the studio light (median 0.5 levels, no bias). By day, dusk and night the phone matched the port at the M class within about 0.5 L*, and the normal map's y is read the right way round. It showed three faults, and stage 2 changes three things. All measures are Claude's scratch scripts (not in the repo); ΔE is CIE76 unless named.

*The enamel's sheen.* Under the probe's day sky 80° up, First Watch's enamel took an even milky veil, +13 L* in its middle and (49, 58, 75) by the ring against (23, 37, 61) plain, as the port predicted. With the view straight on everywhere (`lobe` takes h = normalize(l + (0, 0, 1))), every flat pixel of a glossy field gets the same highlight, so a light near the normal lights all of it at once. Four ways were tried in the port, on First Watch at M under that light, in L* over the plain piece: the enamel's mean rise, its rise by the ring (the outer fifth of its radius) and its peak (its brightest tenth); and, against stage 1, the worst mean ΔE of any piece at any class under the probe's day, night and dusk and the demo's day, night and dusk:

| Tried | Mean | By the ring | Peak | Worst mean ΔE, other lights |
|---|---|---|---|---|
| Stage 1 (exponent 48) | +10.5 | +9.2 | +15.4 | — |
| (a) exponent 192 | +6.2 | +4.5 | +16.0 | 0.63 |
| (a) exponent 256 | +5.0 | +3.5 | +15.5 | 0.61 |
| **(a) exponent 384, chosen** | **+3.6** | **+2.3** | **+14.5** | **0.58** |
| (b) an eye 3 radii above the centre, on the enamel | +5.0 | +2.9 | +13.7 | 0.57 |
| (b) the same eye, on every material | +5.0 | +2.9 | +13.7 | 1.27 |
| (b) an eye 1.5 radii up, on the enamel | +2.2 | +0.7 | +10.9 | 0.88 |
| (c) an eye 3 radii up and exponent 192 | +1.5 | +0.2 | +10.5 | 0.89 |
| (c) an eye 2 radii up and exponent 192 | +0.7 | −0.1 | +7.4 | 1.01 |
| (d) the enamel's ks 0.025 (was 0.05) | +6.0 | +5.2 | +9.1 | 0.26 |

The criteria were Claude's: a mean rise of about +6 or less, the peak at least twice the rise by the ring, every piece within mean ΔE 1 of stage 1 under the other six lights, and the studio identity exact. Exponent 384 meets them with one constant. The enamel's slight dome (0.25, step 3 above) already makes the field a curved mirror, the same dome the code-drawn gloss assumes; at 384 its reflection of a light near the normal is a soft spot toward the light, half as bright about 0.3 radii from its centre, where the code-drawn gloss (`Strike.gloss`: a radial fade from 0.20 of the key's colour to nothing at 0.34 of the field's width) is half as bright at 0.28 radii. Under the other lights it only takes off the faint sheen the field had at night and dusk. A finite eye put a new spot on the field under the moon and the low sun (3 radii up, by night First Watch's brightest tenth +6.8 against +3.8; 1 radius up, by day +9.5 against +1.5) and, on every material, moved the gilt's painted lobe (ΔE up to 2.2); a lower ks dims the veil but leaves it even. Other pieces at 80°, exponent 384: Shore Leave +3.0 mean, +1.6 by the ring, +12.6 peak; Old Hand +5.8, +5.8, +18.9; Sixty North +7.5, +6.9, +20.3, its field small enough that the spot reaches its ring (stage 1: +15.4, +14.9, +19.0). Glitter (pixels 15 L* above their 5 px median, summed over every M and S piece) is unchanged: under the 80° light 11 323 before, 11 407 after.

*Increase Contrast.* In `increase-contrast/specimens` the generated pieces barely changed, where code-drawn Scapa Flow took a clear dark outline (`Palette.engraving` round its emblem, `brassDeep` round its field). The walls term shaded the emblem's own curved sides more than it parted it from the enamel. Measured on the shots for the reference and in the port at M under the demo's night light (the specimens' own; the port reproduces the shot's darkening, 7.8% of First Watch's pixels by more than 8 levels against the shot's 6.7%, the two maps correlated 0.93): the share of the edge band (within 2 px of both enamel and metal) darkened by more than 8 levels of luma; the share of the rest of the piece; and the step across the emblem's edge, luma 3–5 px inside the emblem less the darkest luma within 2 px outside it. Steps are for the five gilt emblems on dark enamel (First Watch, Old Hand, Northern Waters, Shore Leave, Sixty North); on Arctic Circle and Boxing the Compass, dark on pale, the step doesn't apply. The table's other ranges are over seven pins: those five, Arctic Circle and Boxing the Compass. "Within 2 px" counts diagonals (a 5 × 5 square).

| Tried | Edge band darkened | Elsewhere | Step across the emblem's edge |
|---|---|---|---|
| Scapa Flow, code-drawn: the reference | 43% | 1% | 79 → 94 (+15) |
| Stage 1: walls 0.55, n.z 0.6–0.92 | 14–24% | 2–38% | −13 to 0 (First Watch 78 → 66) |
| Walls 0.8, band n.z 0.75–0.97 | 30–35% | 3–51% | −30 to +3 |
| The line on raw B, 0.5 | 41–54% | 0–14% | +7 to +18 |
| The line on raw B, 0.7, as first written | 42–57% | 0–16% | +10 to +28, mean +16 |
| The line on raw B, 0.85 | 44–58% | 0–16% | +13 to +39 |
| Walls 0.3 and the line on raw B, 0.7 | 45–58% | 4–36% | +8 to +28 |
| **The line on the enamel's weight, 0.7, chosen** | **39–49%** | **0–0.2%** | **+11 to +28, mean +16** |
| The line on the enamel's weight, 0.8 | 39–50% | 0–0.2% | +13 to +35, mean +20 |
| The line on the enamel's weight, 0.85 | 39–50% | 0–0.2% | +14 to +39, mean +22 |

The line first went in on raw B, and review found it tracing noise in the material mask. The mask classes the shaded face of each of Boxing the Compass's outer rays as oxidised (step 1 above), so B's steps drew a dark line down every ray's ridge and silhouette, with scribbles on the ring: 16% of the rest of that piece darkened. Arctic Circle took the same along its rim's oxidised ring (4%). The line now reads the enamel's weight, wE = saturate(1 − 2B), which the shader already mixes the materials by: 1 on enamel, 0 on any metal. It keeps the line wherever enamel meets oxidised brass or gilt, skips the steps between the two metals, and adds no threshold. At 0.7 it parts the emblem and the rims from the enamel about as the reference does: its mean step +16 against the reference's +15 (Northern Waters, on Scapa Flow's own enamel, +28), the edge band 39–49% against 43%. A stronger line leaves the band where it is and takes the step past the reference, so 0.7 stays (Claude's default, the owner's to change). Measured the same way on all eleven generated pins at M and on both insignia bases at S and L: the edge band 39–49% on the pins (42–43% on Charted Waters, Courtesy Flag, Overland and All Weathers) and 41–43% on the bases; the rest of each piece darkened by more than 8 levels on at most 0.3% of its pixels (Charted Waters 0.27%, Boxing the Compass 0.03%, the bases 0.03% or less). It stays within 0.3% under the demo's day and dusk lights, and within 0.6% on the pins at L and S (Old Hand at S 0.6%, every pin at L 0.04% or less; Arctic Circle 0.22% at L counted the way the next paragraph counts, see the open questions). On raw B those four pins had 0.9–1.9% elsewhere and Old Hand 1.2%. The line is 2–2.5 px wide on screen at 76 pt (counted where it takes off more than 35% of the light; 2–3 px on raw B), where the code-drawn outline is 0.012 of the span (2.7 px), and about 2 px at 196 pt, where the code's grows to 7. The shader reads B at ±1 texel with the sampler it already has, only when Increase Contrast is on.

That measure builds its edge band from the same mask the line reads, so it can't see a line drawn along the mask's own mistakes: it counts that line as edge band. Review found one. On Boxing the Compass the mask classed the gilt's brightest highlights as enamel (step 1 of "Rebuilding the catalog", above), and the line drew down the north ray's ridge and in short dashes round the top of the ring's outside. Counted with those pixels as metal, the line darkened 1.96% of the rest of the piece at L, 0.79% at M and 0.02% at S under the demo's night light, and the same under its day and dusk. The measure had given 0.01%, 0.57% and 0.02%. Since `catalog.py` classes those pixels as gilt, the same count gives 0.00% at L and S and 0.03% at M (5 px, on the rose) under all three lights, with no darkened pixel on the ring's outside or on the rays. Boxing the Compass's edge band is now 44% at L (46% before, counted the same way), 49% at M and 51% at S. The table's rows on raw B were measured on the mask as it was.

*The code-drawn gilt.* In `default/specimens` (night light, default text size) Scapa Flow's gilt read as another metal beside the set: its median L\*a\*b\* 61.2, 2.5, 30.1 against the nine generated pins with gilt emblems on enamel, pooled, 55.0, 4.8, 25.2 (ΔE 8.2, ΔE2000 6.4). The mask: hue 55–95°, b\* > 20, L\* > 40, which gives the run's own figure for Scapa Flow (61.3, 2.5, 29.9) within 0.3. Scapa Flow's gilt pixels are its bevel (45%), its body (32%), its emblem (18%) and the cloison line (5%), so `Strike.Metal.gilt` (the emblem's face and lit walls) can't move the median far enough alone: graded straight onto the set it leaves ΔE 5.1. Grading the body and the emblem but not the bevel lands the median (ΔE 0.7) only by darkening them past the set (the body 52.1, 7.3, 24.9) beside a bevel left at 61.5, 1.5, 25.9: two metals in one pin. Chosen: every light colour of the code-drawn gilt takes one factor per channel in linear light, (0.774, 0.717, 0.782), fitted to the shot's pixels (scaled in linear light, the median iterated): predicted 54.9, 5.3, 26.4, ΔE 1.3 (ΔE2000 0.7) from the set; the hue 78.7° against the set's 79.3° (it was 85.2°), the chroma 27.0 against 25.7. The dark ends are kept. It doesn't touch `Palette`'s brass, so the compass, its plates and the buttons are as they were. The fit is a prediction from one shot under one light: only a CI shot can confirm it.

| Code-drawn gilt (`Strike.Gilt`, `Strike.Metal.gilt` in `Pins.swift`; `GILT` in `keepsakes.html`) | Was | Now |
|---|---|---|
| The body, lit end to far end (`Strike.gilt`) | #E2C98F, #C6A468, #9F7A46 | #CAAD80, #B18D5D, #8D683E |
| The relief's face (`Metal.gilt`) | #DEC58C to #9F7E49 | #C6AA7D to #8D6C41 |
| The relief's lit walls; the reverse's letters' lit edge | #F4E4B4 | #DAC5A1 |
| The bevel's polish; the star's rays' middle | #B89458 (`Palette.brass`) | #A47F4E |
| The bevel's and the cloison's shine; the rays' brightest | #EAD59D (`Palette.brassLight`) | #D1B88C |
| The reverse's letters | #C6A468 | #B18D5D |
| The dark ends: walls, the bevel's far end, the rays' darkest | `Palette.brassDeep` (#3D2B16) | kept |

Where the grade reaches: Scapa Flow's pin everywhere it shows (`specimens`, `logbook`, the keepsake sheet and its cards, `cards/*-pin`, `cards/*-pin-named`); the pin's back in the reveal (`PinReverse`: body, bevel, letters); every pin drawn in code as the fallback (a missing image, `-art code`: body, bevel, cloison, the star's rays and medallion, the emblem); the code-drawn insignia fallback (`RankInsignia.strike`: body, bevel, the anchor); and `design/keepsakes.html`, whose relief, body, bevel, rays and cloison now take `GILT` (its keepsakes' bevel only: a plate's keeps `P.brass`). Not reached: the code-drawn insignia's studs (`RankInsignia.codeGilt`) and degree marks, the studs over the generated insignia (`generatedGilt`, measured on the bases), the recesses' hairlines, and `Brass.relief(toward:)` in `Theme.swift`, which nothing calls and which keeps the old face.

| Stage 2's constants | Where | Stage 1 | Stage 2 |
|---|---|---|---|
| The enamel's exponent | `ENAMEL` in `Keepsake.metal` | 48 | 384 |
| Increase Contrast | `keepsake` in `Keepsake.metal`; `KeepsakeArt.contrastWalls` | × (1 − 0.55·(1 − smoothstep(0.6, 0.92, n.z))) | × (1 − 0.7·smoothstep(0.1, 0.5, √(gx² + gy²))), gx and gy the differences of wE = saturate(1 − 2B) one texel either side, not halved |
| The code-drawn gilt | `Strike.Gilt`, `Strike.Metal.gilt`; `GILT` | the colours above | × (0.774, 0.717, 0.782) in linear light |

The 23 values `KeepsakeRelight` packs are unchanged (value 15 is now how dark the line goes; its parameter keeps stage 1's name, `walls`).

**Checked, on Linux**, with Claude's scratch scripts (not in the repo), on stage 2:
- `catalog.py`'s own check, above. Stage 2 itself didn't change the catalog. The later fix to Boxing the Compass's mask (step 1 of "Rebuilding the catalog") changed its three normal maps and its gilt fit, and nothing else: a full rebuild matches every other file byte for byte. Taking the rule to the other pins and the insignia changed their normal maps (34 files) and ten gilt fits, and nothing else: every piece's image, the paper and Boxing the Compass's and the seal's normal maps match byte for byte. The shader's port and its C++ build weren't rerun on those maps.
- The shader ported to Python line for line and run on the shipped files, against the model it was cut down from (Claude's relighting study of 17 December, model D: run on the 1024 px masters, with the sharp normals for the diffuse and smoothed ones for the highlight, its materials from a separate mask and a 3 px fade at the edge). At display size, under the demo's day, night and dusk lights: on eight pieces at L, ΔE mean 0.52–1.20 and p95 2.10–5.11; at M and S, on seven, mean 0.78–1.40 and p95 2.82–5.70. Under the studio light, 0.000 levels in all 15 cases. Stage 1's port on the same cases: L 0.51–1.08 and p95 1.90–5.07, M and S 0.72–1.32 and 2.75–5.64. The rise is at night and dusk on the navy pieces (First Watch at L by night 0.61 → 1.00): model D keeps the old exponent, so it keeps the faint sheen stage 2 takes off. After the fix to Boxing the Compass's mask, M and S read mean 0.78–1.56 and p95 2.82–5.99, the top of both Boxing the Compass at M (it was 1.18–1.32), and Boxing the Compass at L 0.86–1.12 (was 0.69–0.82), inside the L range. Model D's own mask still classes the gilt's brightest highlights as enamel (1164 of the 1213 moved pixels at L), so D keeps their painted brightness where the port now relights them as gilt. Away from them its distance from D is unchanged (by day at L, mean 0.650 before and 0.649 after), and under the studio light it is still exact.
- `Keepsake.metal` compiled as C++ against stand-ins for Metal (Metal's own `float2` + and − added to them) and run on six of the shipped pieces under the studio light, the demo's three and the probe's night and 80° lights, with Increase Contrast on under three: within 0.011 levels of the port (float32 against the port's float64); under the studio light its premultiplied output equals its input; a normal map handed over decoded to linear comes out within 0.026 levels of the same map as stored (0.022 on raw B: wE doubles the step between enamel and oxidised brass). Rerun after the line moved to wE. Rerun on Boxing the Compass's rebuilt maps at S, M and L: within 0.015 levels of the port, the studio light's output its input, and a decoded map within 0.071 levels at L with the line on, the same as its maps before the fix gave.
- `KeepsakeRelight`'s 7 tests, unchanged. The Swift packing and the port's agree within 5 × 10⁻⁷.
- The app's type-check against the stand-ins, in the Swift 6 language mode (`scripts/check.sh`); `keepsakes.html`'s script parsed by Node.

Checked since in CI: Metal compiled stage 2's lines with no warning, and run 50236439048's shots showed the spot on the probe's 80° tile, the line in `increase-contrast/specimens` and Scapa Flow's gilt beside the set in `specimens` (`docs/log.md`, "Seen in run 50236439048"). The phone is still to come.

`tools/relight.py`, which made `preview/relit.gif`, is a preview only: a simpler model, not exact under the studio light. The app's model is `Keepsake.metal`.
