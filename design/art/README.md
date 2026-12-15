# The generated set: pins, insignia, seal and paper

Route A of `design/art-tests/README.md`, run on 12 December 2026 with the owner's yes ("Continue with route A. I want to see the badges and art pieces stand out unique, tasteful, beautiful and blended well together. I don't want to see typical AI slop generations. Proceed with finesse and aesthetic attention."). These are the finished masters. The app doesn't use them yet: it still draws its own pins (`PinEmblems.swift`), and those stay as the fallback until the pieces are wired in. How to wire them in is a proposal at the end.

## What's here

| Path | What |
|---|---|
| `pins/` | 14 pieces at 1024 px, transparent: the 11 pins, the two rank insignia bases, and the seal. Each fills 86% of the frame, as the working drawings do. |
| `normals/` | A normal map for each, aligned pixel for pixel, for lighting them with the compass's light. Encoding: R = (1 − nx)/2, G = (1 + ny)/2, B = (1 + nz)/2, with x to the right and y up; flat is (128, 128, 255). |
| `paper.png` | The certificate paper, 1752 × 2336 (3:4), cotton laid. One stock serves all three documents; `keepsakes.html` changes only their words. |
| `preview/` | `set.jpg` (the set large on navy), `set-small.png` (at 132 px, 44 pt at 3×, the logbook's size), `relit.gif` (the light going round five pieces). |
| `prompts.json` | The prompt that made each finished piece, and the seal's, the paper's and the normal maps'. Models and settings only: no job IDs or links. |
| `masks/` | The four forms (roundel, shield, lozenge, star) at 2048 px, drawn from the mock-up's own form paths. |
| `tools/` | The finishing scripts, below. `tools/fixes/` holds three one-off retouches, each written for one piece. |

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

## Into the app (a proposal, not built)

- The pins and normal maps go into an asset catalog at 1×, 2× and 3× of their largest use. The code-drawn pins stay as the fallback.
- A small Metal shader lights each piece from its normal map with the pose the compass already sends to `Brass.metal`, so a pin catches the same light as the compass as the phone tilts. That keeps the design's rule that no light is painted on.
- The insignia's studs stay code-drawn over the generated base.
- CLAUDE.md's Design section changes again when this art ships in the app.
