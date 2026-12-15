# Art test round 2: generated pins, seal and paper

Run on the night of 11–12 December 2026, while the owner slept. He asked for some Higgsfield tests, with any big spend left until he says yes. Claude set its own cap of 40 credits for the night. The round spent **34.5 credits**: 1000.31 at the start, 965.81 after.

It built on the owner's own first round: seven images from Google Flow and the Gemini app, made with the sample prompts in `design/art-prompts.md`. His second bell became the master for this round.

## What was tried

| # | Piece | Model and setting | Credits |
|---|---|---|---|
| 0 | Bell, refined from his master | Nano Banana 3, 2K, high thinking, transparent | 0.75 |
| 1 | Bell, refined from his master | GPT Image 2.6, 2K, max, transparent | 7 |
| 2 | Bell, refined from his master | GPT Image 2.6, 2K, xhigh, transparent | 3.5 |
| 3 | Captain's anchor, new in the master's style | Nano Banana 3 | 0.75 |
| 4 | Captain's anchor, new in the master's style | GPT Image 2.6, max | 7 |
| 5 | Wax seal, binnacle with its iron spheres | Nano Banana 3 | 0.75 |
| 6 | Wax seal, binnacle with its iron spheres | GPT Image 2.6, max | 7 |
| 7 | Certificate paper, 3:4 | Nano Banana 3, opaque | 0.75 |
| 8 | Certificate paper, 3:4 | GPT Image 2.6, high, opaque | 2 |
| 9 | Normal map of bell 2 | Nano Banana 3, opaque | 0.75 |
| 10 | Wax seal, compass rose | Nano Banana 3 | 0.75 |
| 11 | Wax seal, compass rose | GPT Image 2.6, xhigh | 3.5 |

Every pin prompt carried two references, each with its job stated in the prompt:
- Image 1 was a crop of the compass from CI run 48902555701, used for the brass colour only.
- Image 2 was the owner's bell, used for the rim, enamel, camera and framing.

The house clause asked for:
- the compass's antique brass, never bright yellow gold;
- hard enamel polished flush, not domed;
- even, soft light from the front with no hotspots, so that the app can add the light itself (below);
- no text, and an original design, not a real crest;
- a transparent background.

The exact prompts were kept in that session's scratchpad, which doesn't last. The two that became finished pieces, the compass-rose seal's (11) and the paper's (7), are in `design/art/prompts.json`. The full-size results stay in the owner's Higgsfield history.

## What came back

**Sheets.** All on the app's navy, at 520 px, with the real logbook size (132 px, 44 pt at 3×) underneath:
- `1-bells.jpg`: his master, Nano Banana 3, GPT xhigh, GPT max.
- `2-anchors.jpg`: his anchor, Nano Banana 3, GPT max.
- `3-seals.jpg`: his seal, the two binnacles, the two compass roses.
- `4-papers.jpg`: Nano Banana 3, GPT, then 100% crops of each.

**Brass now matches the compass.** The compass bezel measures about #997955 (hue 32°, lightness 0.47). His first round ran lighter and yellower, from #A78D63 to #C4A773. This round, with the compass as a reference:

| Piece | Brass | Hue | Lightness |
|---|---|---|---|
| Nano Banana 3 bell | #9D825C | 35° | 0.49 |
| GPT bells (xhigh and max) | #A5814E, #A38152 | 35° | 0.48 |
| Nano Banana 3 anchor | #A48A60 | 37° | 0.51 |
| GPT anchor | #B69360 | 36° | 0.55 |

The compass reference works. The GPT anchor is still a little light, which a grade fixes.

**Nano Banana 3 copies the master and ignores the new finish.** Its bell is nearly the owner's bell in darker brass. It kept the domed, glossy enamel the prompt asked it to drop. That's good for holding a set together, not for changing it.

**GPT 2.6 follows the finish.** Its pieces came back with:
- flush, flat enamel and even light;
- clean degree marks on the anchor's ring, longer every ten.

Two faults, both fixable after generation:
- **The enamel drifts to a brighter royal navy.** It measured #0D193A against the asked-for #1A2744.
- **The outlines are 2.5–3% out of round**, against 1% for Nano Banana 3 and his master. A mask in the pin's exact form trims that.

**xhigh looks the same as max.** The two GPT bells can't be told apart at any size. xhigh costs 3.5 credits, max costs 7.

**Paper: Nano Banana 3 wins.** It averages #EBE2CF against the asked-for #EDE3CF, and it's quiet enough to set type on. GPT's sheet came out yellow (#ECD8B9), more aged, with stray fibres, at 2.7 times the price.

**Transparency is real on both models.** Every pin and seal is a true RGBA PNG with clear corners.

## Blind test: does each emblem read at real size?

Three fresh agents were shown eight badges at 132 px on navy, with no context, and asked what object each one shows.

| Badge | What they said | Confidence |
|---|---|---|
| GPT anchor | "anchor" ×3 | 0.97 |
| GPT bell | "bell with crescent moon" ×3 | 0.90–0.93 |
| Owner's yacht | "sailboat" ×3 | 0.95–0.97 |
| Owner's sextant | "sextant" ×3 | 0.75–0.85 |
| Owner's seal | "oil lamp" ×2, "oil lamp on pedestal"; could be a trophy cup or goblet | 0.4–0.5 |
| Nano Banana 3 binnacle seal | "diving helmet on pedestal" ×3 | 0.35–0.45 |
| GPT binnacle seal | "binnacle with compass", "diving helmet", "fire hydrant" | 0.35–0.45 |
| **The app's current code-drawn seal** | "fire hydrant" ×2, "pedestal with handles" | 0.2–0.35 |

The binnacle doesn't read at seal size, whoever draws it, and that includes the seal shipping in the app now. Only one viewer, once, named a binnacle.

The compass-rose seals (10 and 11) were made after the test and weren't shown to the viewers. At 132 px they read plainly as a compass rose: the eight points hold up where the binnacle's pedestal and spheres blur together. The GPT one is the boldest.

The seal's device is the owner's call. Claude's lean: the compass rose, the binnacle's card as the helmsman sees it.

## Lighting the pins with the compass's light

The app's design rule is one light: everything is lit by the same sky as the compass, and no light is painted on. A generated pin with baked highlights would break it.

Test 9 checks a way round. Nano Banana 3 can turn an image into a surface normal map, a picture of which way every bit of the relief faces. It was given the evenly lit GPT bell:
- **It aligned.** The relief in the normal map lands within one pixel of the pin's outline at 2048 px (`5-normal-map.jpg`).
- **It relit.** Lit in Python from four directions with a simple brass model, the highlights move across the bell, the yoke and the rim as the light moves (`6-relit.jpg`, and `7-relit-sweep.gif` sweeping the light).

In the app, that becomes a small Metal shader. It takes the even-lit pin, its normal map and the pose the compass already sends to `Brass.metal`, so a pin catches the same light as the compass as the phone tilts. That's an engineering proposal, not built.

Each normal map costs 0.75 credits.

## Proposed full set (needs the owner's yes before spending)

The set the app draws today:
- **12 pins** in four forms: roundel, shield, lozenge, star.
- **The rank insignia.** It's one design, the anchor on a navy roundel, whose eleven studs round the edge count promotions. The officers' version has the compass card's degree marks on its rim. That's **2 generated bases**, plain rim and degree rim. The studs stay code-drawn on top, because they're a readout that changes.
- **One seal.**
- **Paper for 3 kinds of document**: the Certificate of Service, the warrant and the commission.
- **The app icon** comes separately, later.

That's 14 struck pieces plus the seal and the paper. Two routes:

| Route | What | Credits, roughly |
|---|---|---|
| **A, Claude's lean** | GPT Image 2.6 at xhigh for the 14 pieces, about 2 attempts each (98). A Nano Banana 3 normal map for each, and for the seal (11). Nano Banana 3 for the paper (5). About 20% spare for redos. | **about 135** |
| B, cheaper | Nano Banana 3 for everything, about 3 attempts each, plus normal maps | about 50 |

Route A because GPT followed the finish (flush enamel, even light) and its pieces read best in the blind test. Nano Banana 3 copies its references closely, so route B needs a master that is already right.

Max quality isn't worth it: it looked the same as xhigh at twice the price.

After generation, each piece gets:
- a colour grade to the palette's enamel hexes and the compass's brass;
- a mask in its exact form, which fixes the out-of-round outlines;
- a check at 132 px on navy.

The code-drawn pins stay as the fallback until each generated one is in.

## What happened next

The owner said yes to route A on 12 December 2026. The finished set, its tools and its checks are in `design/art/` (88.5 credits). The seal is the compass rose, Claude's lean, and the owner can still switch it to the binnacle. Scapa Flow is held.
