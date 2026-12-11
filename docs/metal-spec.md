# Binnacle turned brass: one metal for the prototype and the app

Status: reference implementation written and checked, 2026-12-11; revised the same day ("metal 2": verdigris only where water stands, the engraving as wax-filled cuts, a machined crown with a straight knurl and a polished foot chamfer, total internal reflection under the glass, a light-aware contact shadow, rule lines out of the slope taps, tighter band limits, stronger wear and a larger jewel); revised again ("metal 3": 48 cut knurl teeth with 30-degree flanks, occluded only at their roots; slope variance from five taps, stable with pixel phase; the engraving's walls kept out of the mirrored environment, so the letters get one-sided shade lines instead of a gilt outline, and none at 1x; crisp reflections of the sun, moon and lamp on the polished parts by Karis's representative point; height parallax on the crown, with the foot's wall; the total-reflection step band-limited by the lobe; and no cliff from the dome into the cove); and a third time ("metal 4", for daylight at ordinary hand tilts, where the turned ring had clipped to one flat cream band: tarnish roughens only when heavy and adds to α in quadrature; the clear-sky sun is a small disc, not a 4.4° one; the tarnish's unevenness runs round the ring, as wiping does; a plain margin between the land's arris and the knurl, so the arris draws one line instead of a bead chain; no verdigris on the open face's rule lines; the crown's parallax by the core's own rule, so the dome moves against the card; and the crown's cast shadow is the hull of its two discs, not their union); and a fourth time ("metal 5", for the same daylight holds, where the ring still clipped just over 12 % at an ordinary hold: the turned face is smoother along its grooves, αt 0.015, and a thin tarnish film stays specular, a = 0.35·tarn⁴, so the two wedges stay tight with dark metal between them; and the verdigris at the step's foot grows in the corner's meniscus, as wide as the step is tall, so it forms crusts instead of a dashed teal line). The two reference ports are Appendix A (GLSL ES 1.00, for the WebGL prototype) and Appendix B (Metal Shading Language, for `Binnacle/Design/Brass.metal`). They use the same constants, function names, argument order and order of operations. They were checked against each other: WebGL in Chromium/SwiftShader against the MSL compiled for the CPU through a Metal shim. At p99.9 they agree to 2 levels of 255 on the bezel and the crown; with the pointer's antialiased silhouette, which the two harnesses cover differently, it is 3 in the day pose (Section 11). Change one and you must change the other in the same commit, then re-run the parity check (Section 11 says how it was run; the tools are not in the repo). This file is `docs/metal-spec.md`, and the header of `Brass.metal` points here. Metal 5 was ported into the app the same day, with the wear fix from its review (heavy tarnish darker, `AGE_3` = (0.280, 0.210, 0.180), and less hazy, a = 0.10·tarn⁴, so the ring darkens with age in every sky; Section 11): `Binnacle/Design/Brass.metal` is Appendix B byte for byte, `design/instrument.html` is the prototype, and Sections 9.1 and 9.2 show the app's code as built. The port waits for its first CI run, which is also the first time Apple's Metal compiler sees it (Section 13).

What the owner asked for: a bezel that feels like real metal, "brushed"; a centre piece that looks heavier, like a metal crown, not reflecting plastic; and grounding in old metallurgy, material physics and old illustrations. What this spec delivers:

- **The bezel is lathe-turned brass, not linear-brushed.** A round instrument ring is finished on a lathe. Its tool marks are concentric grooves, so its "brushed" look is two opposed radial wedges of light that swing round as the light moves. Linear brushing on a round turned part would be wrong for the object.
- **The centre piece is a stepped, machined crown.** Its parts are a polished dome, a cove, a bead, a turned land and a 39-degree skirt with a band of 48 straight-knurl teeth cut at 30 degrees, ending in a polished 45-degree chamfer on a round foot. A countersunk garnet jewel sits at its top. It stands 0.083r over the card (the old cap was 0.03r), casts a crisp shadow, one solid outline swept from its skirt to its bead, and is shaded with its height: when the phone tilts, the card slides toward the raised edge, the dome slides the other way against the foot, and the foot's wall shows on your side. Its polished parts mirror the sun, moon and lamp as sharp shapes, not soft blobs (Section 3.3). An earlier draft had a scalloped foot with rounded concave flutes; together they made the outline of a crimped crown cork, so they were replaced by cut teeth and a round, chamfered foot.
- **Nothing is painted.** Every pixel comes from the pose (sun or moon, lamp, sky, tilt, eye), the wear (patina) and the geometry, through one lighting model for all brass parts.

## 0. What old drawings and the physics say, and the rule each gives

1. **Metal has no diffuse light; it is a mirror of its surroundings.** A conductor absorbs what it does not reflect. Its colour is the tint of its reflectance (F0), so brass highlights are yellow, never white. A highlight is "plastic" when it is white over a coloured diffuse body. That was the old cap's fault. Rule: no Lambert term on bare brass (Section 3). The highlight colour is checked (criterion C3).
2. **Polished metal has extreme contrast because the room has darks.** Duff, *Technical Illustration*, ch. 14 "PostScript Materials": glass, chrome and polished metals reflect "much more light due to their smooth or highly polished finishes. The differences between their highlights and shadows are extreme." He adds that the illustrator must know "the manufacturing processes" behind a finish. Rule: the environment has real darks, namely the viewer's head and shoulders, the dark room below the horizon and the navy wool. The finish follows the process: turned, polished, cut (Section 3, Section 4). Contrast is checked (C1).
3. **Machined metal shows bands along the tool path.** Gooch, Gooch, Shirley and Cohen, *A Non-Photorealistic Lighting Model for Automatic Technical Illustration* (SIGGRAPH 1998), §4.3: illustrators show metal "by alternating dark and light bands", "the artistic representation of real effects that can be seen on milled metal parts... Milling creates what is known as 'anisotropic reflection.' Lines are streaked in the direction of the axis of minimum curvature, parallel to the milling axis." On a turned face the grooves run round the ring, so the streaks run across them, radially. Rule: anisotropic GGX with the tangent along the grooves (circumferential), roughness about 11 times larger across the grooves than along them (αb 0.16, αt 0.015; Section 1.2, Section 3.3). The wedges are checked (C4).
4. **Every edge is lit or shaded by which way it faces.** Joshua Rose, *Mechanical Drawing Self-Taught* (1883): "the light is supposed... to come in from the upper left-hand corner... hence it falls directly upon the upper and left-hand lines of each piece, which are therefore represented by fine lines, while the right hand and lower edges of the piece being on the shadow side may therefore... be represented by broader lines, which are called shadow or shade lines." Rule: every step, chamfer, bead and engraved letter gets a light line on the side facing the light and a dark line on the other, from the real light rather than a fixed upper left. For a cut the order reverses: its near wall is in shade and its far wall is lit (Section 8, C6).
5. **Old brass is darker in the hollows and bright where it is handled.** The oxide film grows where nothing rubs it. Verdigris (basic copper chloride at sea: pale, chalky blue-green, never the saturated teal of paint) forms only where water stands, as granular crusts with a brown cuprite margin, in a few wet places rather than in continuous rings. Rule: tarnish is driven by patina and weighted to recesses. High points of the bezel (crest, roll) are wiped. Verdigris appears only on old bezels (patina above about 0.55), in a few granular patches in the recesses, mostly on the low side. The crown has none: it sits in the sealed bowl of liquid with no water or chloride, and it is never handled, so its tarnish is even (Section 1.3, C8).
6. **A polished metal mirrors the light's own shape.** A polished part's reflection lobe is narrower than the sun, the moon, a softbox or a lamp flame, so what it shows is an image of the source: a disc or a line with a hard edge, sitting on the part's curvature. A soft, round, widened highlight is the mark of a rough surface or a dielectric coat, the "plastic" look. Rule: on polished zones the key and the lamp are sphere lights evaluated at their representative point, which keeps their edges; only turned and cut zones, whose own roughness is wider than the source, widen α instead (Section 3.3, C5).

## 1. Materials

### 1.1 Constants (linear Rec. 709, D65)

| Name | Value | What and source |
|---|---|---|
| `F0_AIR` | (0.910, 0.778, 0.423) | 70/30 cartridge brass (C260). Normal-incidence reflectance from Querry 1985 n,k for Cu70Zn30 (refractiveindex.info, `other_alloys/Cu-Zn/Querry-Cu70Zn30`), integrated against CIE 1931 2° under D65 and converted to linear Rec. 709. The same as physicallybased.info's brass. |
| `F0_LIQ` | (0.888, 0.728, 0.329) | The same metal under the compass liquid (n = 1.40): |(ñ − 1.40)/(ñ + 1.40)|² with the RGB-fitted ñ = n + ik, n = (0.341, 0.533, 1.427), k = (4.141, 2.680, 1.875). Ratio to air (0.976, 0.936, 0.777). Used by the crown and the pointer, which are immersed. |
| `AGE_1..3` | (0.879, 0.771, 0.662), (0.659, 0.540, 0.473), (0.280, 0.210, 0.180) | F0 of tarnished brass relative to bright brass: light or handled (0.80, 0.60, 0.28), medium (0.60, 0.42, 0.20) and heavy (0.25, 0.16, 0.08) in air. The thin Cu₂O/ZnO film takes blue first, then everything. These are estimates from the optics brief's table, not measurements. (`AGE_3` was (0.495, 0.386, 0.331), heavy (0.45, 0.30, 0.14), until the review of metal 5: with the film's haze (Section 1.2) the oldest ring then got lighter with age in sun and lamplight.) `ageK(t)` interpolates piecewise linearly 1 → AGE_1 → AGE_2 → AGE_3 over t = 0, ⅓, ⅔, 1. |
| `ALB_TARN` | (0.040, 0.025, 0.012) | The tarnish film's own small diffuse (dark brown). The only diffuse on the metal. |
| `ALB_VERD` | (0.180, 0.420, 0.330) | Verdigris: pale, chalky basic copper chloride (atacamite/paratacamite), a matte dielectric. Estimate. The earlier (0.08, 0.30, 0.22) read as teal paint. |
| `ALB_PUTTY` | (0.045, 0.025, 0.016) | Bedding putty in the seam at the glass. |
| `ALB_WAX` | (0.012, 0.011, 0.010) | Black wax in the engraving, as instrument makers fill letters. It has its own 4 % gloss: the lacquer layer on the profile normal (`coat = max(coat, floorE)`), which is exactly a smooth wax surface. |
| `COAT_F0`, `COAT_A`, `COAT_TINT` | 0.04, 0.03, (0.95, 0.88, 0.70) | Old nitrocellulose lacquer: n = 1.5 gives F0 0.04; very smooth; slightly yellowed (the tint is an estimate). |
| `GARNET` | (0.188, 0.003, 0.0097) | #780A19, the jewel's body colour. |
| `NAVY` | (0.0056, 0.0116, 0.0273) | #111C2E, the wool, linear. |
| `LAMP_DIR`, `LAMP_COL` | (−0.5499, 0.6198, 0.5599), (1, 0.71, 0.42) | `Lighting.lampDirection`, `Lighting.lampColor`. |
| `LAMP_DIST`, `LAMP_TH` | 2.4 R, 0.09 rad | The binnacle lamp as a near light (inverse square, normalised to 1 × lampColor at the glass centre), and its angular radius. |
| `N_LIQ`, `SNELL_Z` | 1.40, 0.69985 | Compass liquid, and the edge of Snell's window, √(1 − 1/n²). |
| `VIEW_COS` | 0.9285 | The viewer's head and shoulders: a dark disc of 21.8° radius around the eye. |
| `RIM` | 1.16279 | r / R (R = 0.86 r). |
| `CARD_Z` | −0.05 R | The card plane below the glass seat. |

### 1.2 Roughness (GGX α; t = along the grooves, b = across)

| Part, zone | αt | αb | Process |
|---|---|---|---|
| Bezel seam (putty) | 0.5 | 0.5 | dielectric fill |
| Bezel throat chamfer | 0.03 | 0.08 | turned, then polished |
| Bezel crest (inner edge) | 0.03 | 0.06 | polished, wiped |
| Bezel turned face | 0.015 | 0.16 | turned: sharp along the grooves, wide across; plus the grooves' own slope variance when they're under a pixel. Along a groove the surface is the tool's edge drawn round the work; a sharp finishing cut on free-cutting brass leaves it well under 1° RMS, and 0.015 is about 0.6° per axis. (αb was 0.25 in the first draft: in a clear day sky it blurred the viewer's dark disc and the horizon into one broad ochre half and one khaki half. αt was 0.02 from the first draft to metal 4: at ordinary daylight holds the wedges were wide enough that the ring clipped just over 12 %.) |
| Bezel roll (outer lip) | 0.03 | 0.06 | polished, handled |
| Engraving walls | 0.2 | 0.2 | graver cut, at the cut's outer edge only |
| Crown jewel countersink | 0.03 | 0.03 | polished |
| Crown dome | 0.025 | 0.025 | polished |
| Crown cove | 0.05 | 0.15 | form tool |
| Crown bead | 0.03 | 0.05 | burnished |
| Crown land, plain skirt (0.124–0.135) | 0.035 | 0.25 | turned |
| Crown knurl band (0.135–0.155) | 0.06 | 0.12 | straight knurl, burnished by the wheel |
| Crown foot chamfer (0.155–0.165) | 0.03 | 0.05 | polished |
| Pointer facets, eye, lubber pyramid | 0.05 | 0.05 | ground and polished |

Tarnish roughens only when heavy, and in quadrature: α = √(α₀² + a²) with a = 0.10 · tarn⁴, for αt and αb alike. A thin Cu₂O/ZnO film darkens and colours brass but stays specular; only thick corrosion scatters, and independent slope distributions add in variance, not in α. At the default patina (tarn about 0.25 on the crown, 0.35 on the turned face) a is 0.0004 on the dome (its α stays 0.025) and 0.0015 on the face, whose αt stays 0.015, so the face stays about 10:1 anisotropic; at tarn 1 the film adds 0.10, so an old ring is dark and brown and still shows its turning. (Metal 5 had a = 0.35 · tarn⁴ with the paler `AGE_3` (0.495, 0.386, 0.331): at patina 1 the haze spread the sun and the sky over the whole face while the film still reflected about (0.45, 0.30, 0.14), and from patina 0.35 to 1 the bezel's mean luminance rose 35 % in day and 37 % at night: in day the old ring looked like a new satin finish. Metal 4 had a = 0.35 · tarn³, which at the default patina made a = 0.015 on the face, about as large as the finish's own αt, and took that αt from 0.020 to 0.025: a film a few tens of nanometres thick roughened the face as much as the cut did. Metal 3 had α += 0.35 · tarn², which added 0.02–0.06 at the default patina: the dome's α nearly doubled to 0.047, the face fell to about 3:1, and in daylight the two wedges widened until the whole ring was one flat cream band. 0.2 in the first draft left patina 1 too glossy for C8.) Any sub-pixel profile, rule-line or groove variance is added in quadrature to αb (αt for the knurl) as 2 · variance (Section 6).

### 1.3 Wear: patina (0..1) drives everything

- **Tarnish film.** Bezel: `tarn = clamp(patina · ((1 − 0.8·high)(0.8 + 0.4·nz) + 0.9·recess) · damp, 0, 1)`. Here `damp = 0.8 + 0.4·(1 − smoothstep(−0.5, 0.5, er.y))` (damp sits low on the ring). It is written with rising edges because smoothstep is undefined in MSL and GLSL when edge0 ≥ edge1; metal 5's `smoothstep(0.5, −0.5, er.y)` is the same function, and the CPU renders of the four parity poses are byte-identical either way. The film's unevenness follows the turning: wiping and polishing go round a ring, so it is long round the ring and short across it. With the angle in turns a = atan2(p.y, p.x)/2π + ½, `nz = 0.65·mix(0.5, vnoiseP((70ρ + seed, 40a), 40), 1 − smoothstep(0.2, 0.45, 70·px)) + 0.35·mix(0.5, vnoiseP((160ρ + 3.1·seed, 96a + 7), 96), 1 − smoothstep(0.2, 0.45, 160·px))`, where `vnoiseP(x, per)` is value noise whose lattice wraps every `per` cells in y, so it closes round the ring. Its cells are 0.014 R across the ring by 0.17 R along it (40 a turn), and 0.006 by 0.07 R. Both octaves are band-limited; the first one's fade is inert at 2x and 3x (70·px is 0.22 and 0.15 there, and switching it off changes no pixel by more than 2 levels at patina 1) and only acts at 1x and below. The angle is taken as `atan2(|p.y|, p.x)`, negated when p.y < 0: SwiftShader returns 0 for atan(−0, x < 0), which drew a one-pixel row of the wrong noise along the horizontal axis in the WebGL render. (Metal 3's isotropic value noise at 18/R and 41/R, with amplitude 0.7 + 0.6·nz, read as soft cloud blotches in flat day and as camouflage smudges across the wedges once the glare was gone: a grunge layer, the opposite of turned metal.) Crown: `tarn = clamp(patina · (0.6 + 0.25·nz + 0.3·recess), 0, 1)`, with `nz = vnoise(60·p_card + 1.7·seed)` taken in the card's frame (so the pattern turns with the card) and band-limited the same way with 60·px. The crown is under the liquid and never handled, so it has no wiped high points: its film is even and slightly mottled, as on old liquid compasses. Facets: `tarn = 0.8·patina`. The film multiplies F0 by `ageK(tarn)`, adds `ALB_TARN·tarn` diffuse and roughens as above.
- **Recess** (0..1): the seam, the foot of the throat, the rule lines, the step's foot, engraving floors and walls (0.5); on the crown the cove, the countersink (0.7), the root of each knurl V (0.3·f0², Section 6) and the last 0.004 R of the foot, where it meets the card. It drives occlusion (`cav`) and tarnish. Verdigris has its own map of where water stands (`wet`, below).
- **High points** (0..1): the bezel crest and the first 0.014 R of the roll. They resist tarnish (×0.2) and have lost their lacquer. The crown has none (above).
- **Verdigris** (bezel only). A few wet places, mostly on the low side: `site = smoothstep(0.55, 0.8, damp · vnoise(5p + 11 + seed))`. Granular crusts: `grain = vnoise(120p + 5.3·seed)`, band-limited as `mix(0.5, grain, 1 − smoothstep(0.25, 0.5, 120·px))` (cells of about 4 px at 3x, 2.5 px at 2x). Water stands in the seam, at the throat's foot and in the step's corner: `wet = max(zSeam, zThroat·(1 − smoothstep(1.006, 1.018, ρ)), 0.6·smoothstep(1.121, 1.131, ρ)·(1 − zRoll))`. The face falls outward into the step, and the meniscus in a 90° corner is about as wide as the step is tall (0.010 R), so the step's wet zone runs from the wall at 1.131 R in to 1.121 R, deepest at the wall. Then `verd = smoothstep(0.55, 0.9, patina) · max(wet − floorE − wall, 0) · site · smoothstep(0.4, 0.7, grain) · (1 − 0.5·zSeam)`. There is none on the open face or in its rule line at 1.118 R (metal 3 let verdigris follow the rule lines, and at patina 1 they showed as dashed chalky-teal lines, drawn rather than grown). The outer rule line, at 1.125 R, lies inside the step's meniscus, so the crusts cover it there as the water does. (Metal 2 to 4 took the step's foot from `recess`, a band 0.004 R wide, about 1.9 px at 3x: the 4-px grain could only draw a dashed teal line one or two pixels wide round the low side. `recess` keeps that band for tarnish and occlusion.) Round each crust is a cuprite-brown margin, `tarn = max(tarn, 0.9·smoothstep(0, 0.3, verd))`, and the crust sits in its own pit, `cav = max(cav, 0.5·verd)`. Verdigris replaces the metal with a matte `ALB_VERD` surface. There is none at the default patina 0.35. The wax keeps water out of the letters, so there is none there either. The crown has `verd = 0`: it sits in a sealed bowl of liquid with no water or chloride, and identical teal valleys round the knurl read as cloisonné.
  The grain frequency departs from the first proposal, 240/R. At 3x on a phone R is 150–167 pt, so 240·px is 0.48–0.53 and the band limit flattened the grain completely: the crusts came out as smooth 26 % tints. At 120/R they are 3.8–4.2 px clumps at 3x.
- **Lacquer.** Bezel: `coat = 0.85·(1 − high)·(1 − 0.7·patina)·(1 − zSeam)`, worn off the high points and thinner with age; then `coat = max(coat, floorE)`, the wax's own gloss in the letters. The crown and the pointer are in the liquid, so they have no lacquer. The lubber pyramid, in air, has `0.6·(1 − 0.7·patina)`.
- **seed** = frac(serial × 0.6180339887) × 64, so each serial weathers its own way. It is constant per compass and never animated.

## 2. Units and frames

- Lengths are in R, the glass radius. The bezel spans 1.0 R to `RIM` = 1.16279 R (= r). The heights in `CompassView.Height` stay in r. Converting: R = 0.86 r.
- Device frame: x right, y toward the top of the screen, z out of the glass. A point's device position from SwiftUI's top-left, y-down points: p = ((x − cx), (cy − y)) / R_pt.
- z of a bezel point is its height above the glass seat. z of a crown point is `CARD_Z + h`. Facets carry z explicitly.
- `px` = one device pixel in R = 1 / (displayScale × R_pt). It is the only resolution input, and band-limits everything (Section 6).

## 3. Lighting: one environment, built only from the pose

### 3.1 The pose packed as 24 floats (`Lit`)

| Index | Value |
|---|---|
| 0–2 | L, toward the key light (sun or moon), unit, device |
| 3–5 | V, toward the eye, unit (moves with eye shift) |
| 6–8 | U, world up in device space |
| 9–11 | K = keyColor × keyIntensity |
| 12–14 | A = ambient |
| 15 | lamp (0..1) |
| 16 | softness (0..1) |
| 17 | exposure = luma(cardLight) / max(luma(E_card), 0.05), with E_card = A + keyColor·keyIntensity·max(0, L.z) + lampColor·lamp·max(0, lampDir.z). It is meant as the eye adaptation the card already has, taken as a scale on linear light. The card itself is drawn with `colorMultiply(cardLight)`, which scales its sRGB-encoded colour (and holds cardLight to 1), and rows 18–20 follow the card as drawn (though they take cardLight up to 1.15), so away from cardLight 1 the brass is exposed brighter than the card (Section 13). |
| 18–20 | card = sRGB→linear(min(1, ivory_sRGB × cardLight)), ivory #ECE3CE: what the card shows, for reflections of it |
| 21 | patina |
| 22 | seed |
| 23 | px |

All colours go in as raw linear floats, never as `Color` (Section 7). Luma uses Rec. 709 weights (`RGB.luma`).

### 3.2 The environment `env(r)`, in display units

The units are chosen so that a perfect mirror shows F·env, and a white Lambert card under the same light shows E. Every term comes from the pose.

- **Sky and ground**, split by a horizon perpendicular to U, with μ = r·U:
  - Sky = A × mix(0.6(3 − 2μ), (3/7)(1 + 2μ), softness). Clear skies are brighter at the horizon and overcast skies at the zenith. Both shapes integrate (cosine-weighted) to A, so the sky never adds light the card doesn't get.
  - Ground = 0.12 × (A + K·max(L·U, 0)) × mix(0.5, 1, smoothstep(0, 0.5, −μ)). This is an albedo-0.12 floor, darkest just under the horizon.
  - The blend is `edge(μ, wU)` (below).
- **The viewer.** A dark disc of radius 21.8° around V, with radiance 0.08 × (A + 0.25 K). This is what puts the dark band in every polished curve that faces you.
- **Near field (below the plane of the part).**
  - In air (bezel, lubber), reflections that dip below z = 0 see what lies beside the part: the wool `NAVY × (A + K·max(L.z,0) + lamp·LAMP_COL·LAMP_DIR.z)` outward, the bowl `0.25·card + 0.3·A` inward. Which one is chosen by the reflection's radial direction.
  - Under the liquid (crown, pointer), the card.
- **Snell's window (immersed parts).** The eye and lights are refracted into the liquid (`refrIn`: xy/1.4). A reflected ray inside the window, r.z > 0.69985, is refracted out through the glass (`ro`, Snell). It sees `skyView(ro)` × the transmission 0.95·(1 − (1 − ro.z)⁵), with the angular widths magnified by n·r.z/ro.z. Beyond the window, total internal reflection at the glass's outer face is total, and what it shows depends on where the ray comes back down. The glass is about 0.30 R over the seat, so rays with r.z between about 0.55 and 0.70 return onto the lit card, 0.6–0.9 R out, and only flatter rays reach the dark wall: `tir = card × mix(0.06, 0.8, smoothstep(0.53 − wT, 0.53 + wT, r.z))` with `wT = max(0.05, wZ)`, so the step is never sharper than the reflected lobe (the rule of the next bullet; a fixed 0.48–0.58 was sharper than the lobe on the cove and the bead), then `mix(tir, seen, edge(r.z − SNELL_Z, wZ))`. The dome therefore shows the window, a bright ring of mirrored card, then the dark wall; the bead's flanks pick up card light; at night the window goes dark inside a lamp-lit ring. (The first draft showed a flat 0.06 × card everywhere beyond the window, which made the window a pale washer on a dark olive dome in every daylight sky.) The crisp window edge on the crown's dome is the most "real" cue the crown has, so keep it.
- **Prefiltering without mipmaps.** Each hard edge in env (horizon, viewer disc, window edge, device plane) is a smooth step whose width is the reflected lobe's width measured across that edge. `lobeWidth(n, t, b, v, u, αt, αb) = max(2·‖(αt·gt, αb·gb)‖, 0.003)`, with gt = (t·v)(n·u) + (n·v)(t·u) and gb likewise for b. This is the first-order spread of reflect(−v, n) along axis u. `edge(x, w) = 0.8·smoothstep(−w, w, x) + 0.2·smoothstep(−4w, 4w, x)` gives a GGX-like long tail. w is held to at least 0.0001 so the edges stay in order: under the liquid a ray that dips below the glass (r.z ≤ 0) has magnification 0, and smoothstep(0, 0, x) is undefined in MSL and GLSL. Nothing visible depends on the floor; the CPU renders of the four parity poses are byte-identical with and without it.

### 3.3 Specular

- **BRDF**: anisotropic GGX (Burley 2012, in Filament's stable form), height-correlated anisotropic Smith visibility (Heitz 2014) and Schlick Fresnel with a conductor F0. The tangent t is circumferential (along the grooves) everywhere on the bezel and the crown, so the highlight streaks radially.
- **Environment**: `spec = env(r) × envBRDF(F0, (αt·αb)^¼, N·V)` (Karis 2014, mobile EnvBRDFApprox) × occlusion `(1 − 0.6·cav)·mix(1, F0, cav)`. The second bounce inside a recess is tinted F0 deeper.
- **Two normals.** `Surf.ne` is the normal the environment is mirrored in: r = reflect(−V, ne), and the near-field pick and the three lobe widths use ne with its own tangent frame (te, be). On the bezel ne is the normal after the groove ripple and before the engraving's walls; on the crown and the facets ne = n. The key, the lamp and the diffuse keep n. The walls are under a pixel at every scale, and the sky mirrored in them outlined every glyph in light; with ne a wall shows only the direct key or lamp glint (Section 8).
- **Key light** (sun or moon): `π·K·vis·sh·D·Vis·F·N·L` with the light's angular radius θ = 0.005 + 0.667·max(softness − 0.1, 0): a clear sun is a small disc, 0.013 rad in the day sky (about three times the real sun, 0.0047), the moon 0.10 at night, the studio softbox 0.17, the dusk glow 0.47 and a fully overcast sky 0.6. (Metal 3 had 0.01 + 0.6·softness, 0.077 rad in clear day: the 7 % zenith fill is pooled into the key's softness although the sky is already in env, so the sun was 16 times too large, and with H 6–10° off the normal its widened lobe lit the whole turned ring.) The jewel's key glint uses the same θ. vis = smoothstep(−0.05, 0.15, L.z): none from behind the glass (the same rule as `CompassView.onFace`). sh = 1 − 0.5·cav. How the disc is treated depends on `Surf.crisp`:
  - crisp 0 (turned and cut zones): α widened by θ/3 (Karis 2013 eq. 10: α' = α + θ/3). The bezel's turned face (`crisp = 1 − zFace`), the crown's land and plain skirt (`crisp = 1 − zLand − zSkirt`) and the facets. The turned face's wedge already reads right with widened α and only dims with the representative point. The facets stay at 0 because on a flat blade the representative point flashes the whole blade white-straw at once (studio B/R 0.61 → 0.82).
  - crisp 1 (polished zones: the bezel's seam, throat, crest and roll; the crown's jewel seat, dome, cove, bead, knurl and foot): the light is a sphere and L is replaced by its representative point, the point of the disc nearest the mirror ray rn = reflect(−V, n): `repPoint(rn, L, sin θ) = normalize(L + c·clamp(sin θ/|c|, 0, 1))` with c = (L·rn)·rn − L (Karis 2013, "Real Shading in Unreal Engine 4", sphere lights). α stays as it is and the energy is normalised by αt·αb/(α't·α'b). A polished part then mirrors the sun, moon or lamp as a sharp-edged disc or line, which is what separates metal from plastic: a plastic or soft-lacquer highlight is a soft, widened, whitish blob. crisp blends the two forms continuously.
- **Lamp**: a near light at `LAMP_DIR × 2.4 R`. E = lamp × LAMP_COL × |Lp|²/|Lp − P|², angular radius 0.09, treated by crisp as the key is (α widened by 0.09/3, or its representative point). The lamp's warm wedge on the bezel sits at its own azimuth (132°), separate from the moon's.
- **No diffuse on bare metal.** Diffuse exists only for the fills (putty, wax), the tarnish film (`ALB_TARN·tarn`) and verdigris. Its irradiance is `(A·(0.5 + 0.5·n.z) + K·vis·max(n·L,0) + E_lamp·max(n·l,0)) × (1 − 0.6·cav)`.
- **Lacquer** (bezel, lubber): a clear 4 % layer on the profile normal n0, which ignores the grooves because the lacquer levels them. It carries its own env, key and lamp reflection at α 0.03. The metal under it is multiplied by `mix(1, COAT_TINT·(1 − Fc)², coat)`. It gives the faint, smooth, colourless gloss over the warm streaks that old lacquered brass has. The same layer at full strength is the wax's surface in the engraved letters.

### 3.4 Order of operations (both ports)

`shade(Surf, Lit, liquid, nearIn, nearOut)`: refract V, L if immersed → F0 (air or liquid) × ageK(tarn) → roughen → reflect in ne (r) and in n (rn) → near-field pick → three lobe widths (on ne) → env → occlusion → envBRDF → key GGX (by crisp: representative point on rn, or widened α) → lamp GGX (the same) → diffuse for fills, tarnish and verdigris → coat. Then `finish` applies exposure → tone map → sRGB encode → premultiply.

## 4. Geometry (R, heights above the glass seat)

### 4.1 Bezel cross-section, inside to outside (`bezelH`)

| ρ (R) | Zone | Profile |
|---|---|---|
| 1.000–1.006 | seam | putty joint against the glass; recess |
| 1.006–1.034 | throat | polished chamfer down to the glass, h = 0.8214 (ρ − 1.006), 39.4°, facing in |
| 1.034–1.042 | crest | rounded inner edge (polynomial smooth-min, k 0.003), high point |
| 1.042–1.131 | turned face | h = 0.026 − 0.0658 (ρ − 1.040), falling 3.8° outward; concentric grooves, period 0.0075 R; engraving on 0.93 r = 1.0814 R, letters 0.05 r; two 90° V rule lines, 0.002 deep, at 1.118 and 1.125. The rule lines are narrower than the slope taps' 2-pixel span, so they are not in `bezelH`: they enter `bezel()` only as slope variance (`varP += 0.5·rule`, their 45° walls) and as recess (Section 6). |
| 1.131 | step | up 0.010 to the lip; its foot is a recess (0.6), and the face drains into it, so its corner holds a meniscus 0.010 R wide where verdigris grows (Section 1.3) |
| 1.131–1.1628 | roll | quarter-round, radius 0.032: h = −0.002 + √(0.032² − (ρ − 1.131)²); the outer lip, high point for its first 0.014 |

### 4.2 Centre crown (`crownH`, rides on the card)

| ρ (R) | Zone | Profile, h above the card |
|---|---|---|
| 0–0.020 | jewel | garnet cabochon, sphere radius 0.02246 centred at 0.07576: apex **0.0982** (0.017 R in the first draft, where the softened key highlight covered most of it at night and in the studio light and the centre read milky pink) |
| 0.020–0.027 | countersink | 45° cone, h = 0.0930 − (0.027 − ρ) |
| 0.027–0.094 | dome | polished sphere, radius 0.1227 centred at −0.0267: from 0.0930 to 0.0522 |
| 0.094–0.104 | cove | concave radius 0.0053 centred (0.099, 0.0539), bottom 0.0486. It meets the dome without a step. (Centred at 0.0533, it dropped 0.0006 R below the dome's edge: a cliff that the slope taps drew as a hard line. Its outer end now sits 0.0006 R above the bead's foot, where the bead rises vertically, so that step is hidden under the bead's own flank.) |
| 0.104–0.124 | bead | radius 0.010 centred (0.114, 0.0515), top 0.0615 |
| 0.124–0.131 | land | flat at 0.0515, turned |
| 0.131–0.155 | skirt | 39° cone (slope 0.809), from 0.0515 to 0.0321. Its first 0.004 R (0.131–0.135, about 1.9 px at 3x) is a plain turned margin: a knurl wheel cannot cut into a shoulder, and with the teeth starting 0.001 R from the land's arris each tooth caught its own glint there, so the band read as a stamped bead chain, like a coin's edge. The arris now draws one continuous bright line |
| 0.135–0.155 | knurl band | 48 straight-knurl teeth cut into the skirt: a V of depth 0.0055 R with sharp ridges and flat flanks at 30° (slope 0.0055·2·48/(2π·0.145) = 0.58), ridges at card-frame angles (k + ½)·7.5°. Occluded only at the root of each V. Cut teeth, not painted slots: the lit and the dark flank swap across the light's azimuth, so the band reads as fine reeding. 8.7 px a tooth at 3x, 5.9 px at 2x, 4.7 px at 1x desktop |
| 0.155–0.165 | foot chamfer | polished 45° chamfer, h = 0.0321 − (ρ − 0.155), down to 0.0221 at a round foot. Every light draws one continuous bright line round the foot |

The jewel is a dielectric mirror (F0 0.077, n ≈ 1.76) over a red body that glows on the side away from the light, as a lit garnet does. The crown shader draws its own contact shadow on the card just outside the foot. Ambient occlusion blocks only the ambient, so it is light-aware: `kd = luma(K)·vis·max(refrIn(L).z, 0)`, `share = kd / (kd + luma(A) + 0.001)`, `facing = max(er·normalize(refrIn(L).xy), 0)`, and `ao = 0.5·(1 − smoothstep(0.165, 0.176, d))·(1 − 0.75·share·facing)·(1 − alpha)`. It is tight (5 px at 3x) and fades on the side that faces the key light. (The first draft's 0.55 ring over 0.163–0.19 R was the same 12-px dark ring on every side, the sunlit one included: a sticker's drop shadow.) The foot is 0.33 R across. The old cap was 0.13 d = 0.30 R.

**Parallax.** The crown is shaded where the eye's ray meets it, not straight over the pixel, by the core's one rule for everything under the glass (`Instrument.Pose.cardShift`): seen along the eye vector V, a point D below the glass appears displaced by D·V.xy/V.z, so deeper layers move further, toward the raised edge, as a coin in a cup does. The crown pass is drawn on the card, which has already moved by cardShift = 0.05·V.xy/V.z, so a part h above the card must show h·V.xy/V.z less displaced than the card: q = p + crownH(|q|)·V.xy/V.z, two fixed-point steps from q = p. Relative to the foot the dome and the bead move the other way from the card's own slide, and the parts more than 0.05 R above the card (the dome, the bead's top, the jewel) stand above the glass seat and move against it outright. The refraction into the liquid is left out of this displacement, as it is in cardShift and floorShift, so the crown, the card and the floor keep one proportion (metal 3 used the refracted Vi = refrIn(V) here, which moved the crown 0.7 times as far as the card's rule). The shading itself still uses refrIn(V). The radius d, the zones, the slope taps, the knurl phase, the card-frame noise, the jewel's glow and the shading position all use q; the outline (alpha), the contact shadow and the cast shadow stay on p, on the card. Where q falls beyond the foot (ρ > 0.165, only on your side) the pixel is the foot's upright wall, 0.022 R high, with the outward normal normalize(er, 0.1) blended in over one footprint (`zWall`); in the liquid it mirrors the card beside it. With the eye shift at its limit (0.35) the card slides 0.0175 R (8 px at 3x), the jewel 0.034 R (16 px) the other way relative to the card, the dome's top 0.025 R (12 px) against the foot, and the wall shows as a band of up to 0.008 R (3–4 px). When V is straight up, q = p and the render is unchanged. The bead's flanks are steeper than the fixed point can follow, so the map folds there, but over less than a pixel (about 0.3 px at 3x at the eye shift's limit, where the flank is steeper than 1/0.35).

**Heights.** The core's table stays: instrument 0.10 r, wall 0.06, card 0.04, pointer 0.018. The cap's 0.03 r is replaced by the crown:

| `Height` | r | What |
|---|---|---|
| `crownApex` | 0.083 | dome and jewel top (0.093–0.098 R) |
| `crownBead` | 0.053 | top of the bead; one end of the cast shadow (a disc of radius 0.124 R) |
| `crownSkirt` | 0.021 | the skirt's foot and chamfer (0.022–0.032 R); the other end of the cast shadow (a disc of radius 0.165 R) |

The raise is a proportion, not a measurement. A turned cap whose dome rises about 0.3 of its diameter reads as a solid turned part. A 0.03 r disc reads as a sticker. The dome glass permits it: with domeRatio 1.8 the glass rises 0.303 R over the seat at the centre. The crown's top sits 0.047 R above the seat, because the card is at −0.05 R. The crown's cast shadow is the convex hull of the two discs, each moved by `pose.shadow(height:)`: a solid turned part casts one convex outline. It is drawn as nine discs swept from the skirt's to the bead's, centre and radius interpolated linearly, in one path filled with the nonzero rule (the scallops between them are under 0.1 px), then blurred by `R·(0.003 + 0.015·softness)` and laid at `0.6·(0.3 + 0.7·shadowStrength)`. In sun it is crisp, dense and offset, the bead's end about 2.5 times as far as the skirt's: that is the cue that says heavy. (Metal 3 filled the union of the two discs; with the light below about 42° the bead's disc poked out beside the skirt's as a D-shaped lobe with concave notches, which no solid part can cast.) The dome is not swept in: it would stick out past the bead's end only with the light below about 35°.

### 4.3 Pointer, eye and lubber mark

- **Pointer blade**: two flat facets ground at 15° from the ridge (normals (∓sin 15°, 0, cos 15°) in the pointer's frame, pointing up). It is immersed at z = CARD_Z + 0.02. The quads in R, pointer frame, device axes: tip (0, 0.8649), (∓0.0651, 0.1488), (∓0.0391, −0.1395), (0, −0.1395). These are exactly `PubPointer`'s points × 0.8/0.86.
- **Eye**: a half-round ring, centre (0, −0.1953), mid radius 0.05255, half width 0.01725 (outer 0.0698, inner 0.0353). Its normal is the half-round section.
- **Navy inlay**: as now, (0, 0.744), (−0.0242, 0.3162), (0, 0.2511), (0.0242, 0.3162). It takes cardLight, not brass light.
- **Lubber mark** on the bezel at twelve o'clock: a low three-sided pyramid inside the old triangle (top edge at 1.096 R from x = −0.0436 to 0.0436, bottom point at 1.032 R, apex at the centroid (0, 1.0747)). Its faces are tilted 18°. Normals: top (0, sin 18°, cos 18°), left (−0.827 sin 18°, −0.563 sin 18°, cos 18°), right (0.827 sin 18°, −0.563 sin 18°, cos 18°). In air at z = 0.03, lacquered.

## 5. The pointer and the lubber mark share the material cheaply

`facet(p, normal, ring, zl, k)` is the same `shade()` with a constant normal (or the ring's half-round normal), constant α 0.05, tarn 0.8·patina, no grooves and no verdigris. Under the liquid it has no coat and its near field is the card. In air it has the lacquer and its near field is the wool. Each facet is the fill of its own Shape, so its silhouette is antialiased by the shape and costs one `shade()` per covered pixel. The `bevel` stepping that the old Canvas pointer needed goes away: which facet is lit follows the light continuously.

Two simplifications, the same in both ports, so C10 can't see them. The pointer rides on the card and rocks with it as a picture (the card assembly's `rotation3DEffect`), but its facets' normals turn only with `place.w`, the pointer's turn: the card's rock (`pose.cardTilt`, up to 8°) doesn't tilt them, while the crown's normals do rock (`crown()` turns them by `card.y` and `card.z`). And the blade, 0.02 R above the card, has no height parallax of its own: by the rule in Section 4.2 it should move −0.02·V.xy/V.z against the card, 0.007 R (about 3 px at 3x) at the eye shift's limit. The old painted pointer had neither. If either shows, pass the rock to `brassFacet` for zl.y > 0.5, turn n as `crown()` does and offset p by −0.02·V.xy/V.z, in both ports in one commit.

## 6. Turning grooves, knurl and band-limiting

- **No derivatives, in either target.** WebGL 1 has `dFdx`/`fwidth` only with `OES_standard_derivatives`. In MSL they are listed as fragment-function built-ins (MSL 4.1 §6.11.1.1). A `[[stitchable]]` function is a separately compiled visible function (§5.1.4–5.1.5) that SwiftUI links into its own pipeline, and derivatives there are not documented. So every filter width is analytic. The pixel's footprint along the radius is `fp = px·(|er.x| + |er.y|)` and along the circumference `ft = px·(|et.x| + |et.y|)`: the box footprint of a square pixel along that direction.
- **Profile slope** (bezel and crown): five height taps at d − fp, d − fp/2, d, d + fp/2, d + fp. The slope is the mean over a 2-pixel box, s = (h₊ − h₋)/(2fp). Its variance is the mean square of the four half-pixel slopes about s: qᵢ = 2(hᵢ₊₁ − hᵢ)/fp − s, var = ¼·Σqᵢ², and it goes into αb as 2·var. (Three taps, ¼(s₂ − s₁)², flipped with pixel phase on curved parts: rings of specks at 1.100 and 1.104 R and on the crown at 0.120 R, a beaded outer fringe on the roll and a stepped line at 1.131 R. In the tilted day pose the tangential high-pass p95 at those radii fell from 16.8, 18.1 and 10.1 to 3.2, 2.6 and 2.8. Five taps cost two more height calls per pixel on each part.) The 2-pixel box matters for the profile's own edges. Nothing narrower than the box may be in the profile: the 0.002 R rule lines, once cut into `bezelH`, flipped the slope with pixel phase and drew a stippled checker band at about 115° at 3x, so they now live only in the variance and recess terms (below).
- **Turned grooves** (bezel face only): a ripple of the normal across the grooves, not a height texture. Slope = AMP·(0.45 + 0.55·hash(groove))·sin(2π·u) + 0.015·(2·jitter − 1), with AMP 0.045 (about ±2.6°) and period 0.0075 R (0.32 mm on an 86 mm glass). The jitter is a per-groove tool tilt blended smoothly across the groove (continuous). The ripple is multiplied by kf = sinc(fp/P)·(1 − smoothstep(0.3, 0.6, fp/P)) (0.45–0.9 in the first draft drew stair-stepped lines on the diagonals at 2x, where the ripple is 2.3 px). The lost part adds (1 − kf²)·(0.3·AMP² + 0.0003) to the across-groove variance. At 3x (3.4 px per groove) the grooves show as a fine moving sheen inside the light's wedge. At 2x they mostly become roughness. Off the wedges they stay below noticing.
- **Rule lines** use an area-preserving triangle widened to at least one pixel: `rw = max(0.0025, fp)`, weight `rule = 0.0025/rw` times the triangle. They add `0.5·rule` to the profile variance (45° walls: slope variance 1 over half the width each side) and `rule` to the recess. Nothing about them depends on tap phase.
- **Knurl** (crown skirt, 0.135–0.155, after a plain 0.004 R margin below the land's arris, Section 4.2): `knurl(u) = −(1 − |2·fract(u + ½) − 1|)`, a V of 48 teeth per turn with sharp ridges at half-periods and flat flanks of constant slope ±2 per period. The tangential slope is box-filtered over the footprint in knurl periods (`fw = ft·48/(2πρ)`); for a constant-slope V the box filter is exact. The variance goes into αt. Depth `0.0055·band(d, 0.135, 0.155, fp)`: flanks at 30° (0.0055·2·48/(2π·0.145) = 0.58). At 3x a tooth is about 8.7 px, at 2x 5.9 px, at 1x desktop 4.7 px. Occlusion only at the root: `valley = zKnurl·0.3·f0²`, recess, so cav = 0.75·valley. A 30° V this shallow occludes about 2 % at its root; the earlier `clamp(−f0, 0, 1)` with cav 0.75 darkened the whole tooth by up to 56 % and drew painted slots, not cut teeth. With the occlusion right, the teeth are lit by their slope alone, and the lit and dark flanks swap across the light's azimuth. A diamond knurl would be under 4 px per period and alias, so the knurl is straight. (The first draft's rounded concave flutes, with a scalloped foot, made a crimped crown-cork outline; metal 2's 32 teeth, 0.004 deep, read as slots.)
- **Noise**: every value-noise octave of frequency f is faded to its mean 0.5 by `1 − smoothstep(0.2, 0.45, f·px)` (the bezel tarnish's 70/R and 160/R radial octaves, the crown's 60/R), and the verdigris grain by `1 − smoothstep(0.25, 0.5, 120·px)`. At 1x the crown's unfiltered 60/R noise had 2.6-px cells and showed as a ring of black dots on the cove and the land.
- **Zones** blend with smoothsteps of width fp, and silhouettes are coverage `clamp(dist/px + 0.5, 0, 1)`.
- **No time input.** Nothing animates on its own. The sheen moves only because L, V, U, lamp and the card move.

## 7. Tone mapping and colour space, per target

Both targets compute in float with linear Rec. 709 inputs (Section 3.1) and finish identically:

1. Multiply by exposure.
2. Tone map, preserving hue on the max channel m: below 0.7, unchanged. Above, mt = 0.7 + 0.3·(1 − e^{−(m − 0.7)/0.3}). Scale rgb by mt/m. Then mix toward grey mt by 0.5·smoothstep(1, 6, m), so only very hot cores (m > 1) pale toward white straw and brass stays brass.
3. Exact sRGB OETF (piecewise, 12.92 below 0.0031308).
4. Premultiply by alpha (coverage).

- **Prototype (WebGL 1)**: the canvas is created with `{premultipliedAlpha: true, antialias: false}` and drawn into the 2D canvases with `drawImage`. WebGL output is treated as sRGB by the browser. No dithering.
- **App (SwiftUI + Metal)**: the stitchable functions return `half4` premultiplied, sRGB-encoded. `SwiftUI_Metal.h` says layer samples are "premultiplied... in the layer's working color space". On iOS that is the extended sRGB, gamma-encoded space that colours are composited in. That is assumed here and must be checked on the first CI run (D1). Pose colours go in through `.floatArray`, not `.color`, so no clamping or colour conversion touches them. Set `dithersColor = true` on the bezel and crown shaders: the slow gradients on dark metal band in 8 bits. It moves values by ≤ 1 level. Display P3 screens colour-manage sRGB content the same way in both targets.

## 8. Engraved lettering, lit as a cut

The letters ("BINNACLE · No. 0417" over the top, "TRUE BEARING TO THE NEAREST PINT" under the bottom, on 0.93 r, semibold serif at 0.05 r) are a white-on-black coverage mask drawn at device resolution. The bezel shader reads the mask at the pixel, and bilinearly 1.5 device pixels either side in x and y, so each tap averages two pixels: `∇mask = ⅓·(m(+1.5) − m(−1.5))` per device pixel. (The first draft took a half central difference of single pixels, ±1 px; on antialiased glyph edges it flipped from pixel to pixel and the walls sparkled.)

- **Walls**: only at the outer edge of the cut, and none at 1x: `wall = zFace·smoothstep(0.04, 0.25, |∇|)·(1 − smoothstep(0.3, 0.55, mask))·(1 − smoothstep(0.0033, 0.0038, px))`. At 1x on a desktop px is about 0.0040, so the walls are gone; 2x phones (0.0032) and the iPhone SE at 2x (0.00334) keep them nearly whole. (The earlier 0.003–0.005 kept a third of the wall at 1x, which read as embossed gilt.) The normal tilts by tan 30° = 0.577 along ∇mask, into the letter. α is 0.2. Recess is 0.5·wall. The tilt goes into the lighting normal n only: the environment is mirrored in ne, the normal before the walls (Section 3.3). A wall is under a pixel at every scale, and when it mirrored the sky every glyph got a light outline on all sides, like gilt. Now a wall shows only the direct key or lamp glint, on one side.
- **Floor**: `floorE = zFace·smoothstep(0.3, 0.6, mask)`. It is black wax flush with the face, a non-metal with `ALB_WAX`, with its own 4 % gloss (`coat = max(coat, floorE)`: the lacquer path on n0 is exactly a wax surface). It counts as recess (tarnish). The wax keeps water out, so there is no verdigris in the letters or on their walls (`recess − floorE − wall`).
- **Result**: black letters flush with bright brass, plain at 1x. At 2x and 3x a thin light line runs on the wall that faces the real light, Rose's shade line, and the wall facing away shows no line, only the face's own reflection, a little darker: one-sided, not an outline. At night the lamp lights the walls on its side. Nothing is painted.

## 9. Code: signatures and argument order

The reference code is in Appendices A and B. Public entry points:

```metal
// The bezel, as a layerEffect on a view of the engraving mask (white on black).
[[ stitchable ]] half4 brassBezel(float2 position, SwiftUI::Layer layer,
                                  float2 center,              // compass centre, points
                                  float radius,               // R, points
                                  device const float *lit, int count);   // .floatArray(24)

// The crown, as the fill of a Circle 0.40 R across, centred on the pivot.
[[ stitchable ]] half4 brassCrown(float2 position,
                                  float2 center, float radius,
                                  float3 card,                // card turn, rock x, rock y (radians)
                                  device const float *lit, int count);

// A flat facet or a half-round ring, as the fill of its own Shape.
[[ stitchable ]] half4 brassFacet(float2 position,
                                  float4 place,   // compass centre x, y in this shape's points; R in points; the shape's turn, radians clockwise
                                  float3 normal,  // the facet's normal in the shape's own frame (device axes, y up)
                                  float4 ring,    // ring centre x, y (R, shape frame), mid radius, half width; half width 0 = flat facet
                                  float2 zl,      // height above the glass seat (R); 1 under the liquid, 0 in air
                                  device const float *lit, int count);
```

The GLSL functions have the same names and arguments after unpacking: `bezel(p, mask, grad, k)`, `crown(p, card, k)`, `facet(p, normal, ring, zl, k)`. There `p` is the device position in R. `grad` is the mask's gradient per device pixel, device axes: ⅓ of the difference of bilinear taps 1.5 px either side (Section 8). `card` is the card's turn, rock about x and rock about y in radians: positive x tips the top edge toward you and positive y tips the right edge away, as `Pose.cardTilt` documents. The card turns clockwise on screen by `card.x`, the same as `rotationEffect(.degrees(pose.card))`.

### 9.1 App: BinnacleCore (platform-free, tested)

```swift
// BinnacleCore/Sources/BinnacleCore/BrassLight.swift
import Foundation

extension Instrument.Pose {
    /// The pose as the brass shaders read it (`brass::unpack` in
    /// `Binnacle/Design/Brass.metal`, `unpackLit` in `design/instrument.html`):
    /// 24 values, colours linear. `docs/metal-spec.md` §3.1 lists them.
    ///
    /// - Parameters:
    ///   - patina: 0 new brass … 1 old.
    ///   - serial: the compass's serial number. Each serial weathers its own
    ///     way; the seed is fixed per compass and never animated.
    ///   - pixel: one device pixel in glass radii, 1 / (displayScale × R in points).
    ///     It sets the shaders' filter widths.
    public func brassLight(patina: Double, serial: Int, pixel: Double) -> [Double] {
        let k = keyColor * keyIntensity
        let lampDir = Lighting.lampDirection
        // What the card would get without its legibility floor. The ratio is
        // the eye adaptation the card already has, taken as a scale on linear
        // light. The card itself is drawn with colorMultiply, which scales its
        // sRGB-encoded colour, so away from cardLight 1 the brass is exposed
        // brighter than the card (docs/metal-spec.md §13).
        let onCard = ambient + keyColor * (keyIntensity * max(0, light.z))
            + Lighting.lampColor * (lamp * max(0, lampDir.z))
        let exposure = cardLight.luma / max(onCard.luma, 0.05)
        // What the card shows, for its reflections in the brass: ivory #ECE3CE
        // under the card's light, decoded to linear.
        func linear(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        let ivory = RGB(0xEC / 255.0, 0xE3 / 255.0, 0xCE / 255.0)
        let card = RGB(
            linear(min(1, ivory.r * cardLight.r)),
            linear(min(1, ivory.g * cardLight.g)),
            linear(min(1, ivory.b * cardLight.b))
        )
        let seed = (Double(max(0, serial)) * 0.6180339887).truncatingRemainder(dividingBy: 1) * 64
        return [
            light.x, light.y, light.z,
            eye.x, eye.y, eye.z,
            up.x, up.y, up.z,
            k.r, k.g, k.b,
            ambient.r, ambient.g, ambient.b,
            lamp, softness, exposure,
            card.r, card.g, card.b,
            patina, seed, pixel,
        ]
    }
}
```

Core tests, `BrassLightTests` (seven): 24 values. L, V and U are unit length, lying flat in the studio light and held up to read in daylight. Exposure is 1 ± 0.01 for `Lighting.studio` flat. K is keyColor × keyIntensity. The card colour is linear (ivory under a cardLight of 1 is 0.8388) and is held to white before decoding. The seed is in [0, 64), differs between serials 417 and 418, and doesn't change with patina or pixel. Patina, pixel, lamp and softness pass through.

The pose's existing `brassLight` (an `RGB` the painted fallback multiplies by) is a different member from `brassLight(patina:serial:pixel:)`, as `first` and `first(where:)` are.

### 9.2 App: CompassView call sites

As built (11 December 2026). The brass views are in `Binnacle/Design/TurnedBrass.swift`, and `CompassView.swift` places them. The painted parts stay for `usesShaders == false` (ImageRenderer, share cards). The code below is quoted from those files.

```swift
@Environment(\.displayScale) private var displayScale

/// Heights over the surface below, as fractions of the compass's radius.
/// See "Heights" in docs/instrument.md.
private enum Height {
    static let instrument = 0.10
    static let wall = 0.06
    static let card = 0.04
    /// The painted centre cap, drawn only without shaders.
    static let cap = 0.03
    /// The turned crown over the pivot (docs/metal-spec.md §4.2): its top,
    /// the top of its bead and its skirt's foot. Its one cast shadow is
    /// swept from the skirt's disc to the bead's, each at its own height.
    static let crownApex = 0.083
    static let crownBead = 0.053
    static let crownSkirt = 0.021
    static let pointer = 0.018
}

/// The pose packed for the brass shaders. One device pixel in glass radii
/// sets their filter widths.
private func brassLight(glass: CGFloat) -> [Float] {
    let pixel = 1 / max(displayScale * glass, 1)
    return pose.brassLight(patina: patina, serial: serial, pixel: Double(pixel)).map { Float($0) }
}
```

In `body`, with shaders the painted bezel and triangle are replaced (`CompassBezel`'s arguments are unchanged and left out here):

```swift
let glass = d * Self.glassFraction
// Increase Contrast keeps the engraving and the lubber mark legible
// whatever the brass is mirroring: the letters in solid ink, the
// mark outlined.
let highContrast = contrast == .increased
let lit = brassLight(glass: glass)
ZStack {
    instrumentShadow(d: d)

    if usesShaders {
        BrassBezel(serial: serial, lit: lit, glass: glass, pixel: 1 / max(displayScale, 1), inked: highContrast)
            .frame(width: d, height: d)
    } else {
        CompassBezel(/* unchanged */)
            .frame(width: d, height: d)
    }

    underGlass(d: d)

    if usesShaders {
        LubberPyramid(lit: lit, glass: glass, r: r, outlined: highContrast)
            .frame(width: r * 0.075, height: r * 0.055)
            .offset(y: -r * 0.915)
    } else {
        BezelMark(lightAngle: pose.lightAngle, lean: Self.lean(pose.light))
            .frame(width: r * 0.075, height: r * 0.055)
            .offset(y: -r * 0.915)
            .colorMultiply(Color(rgb: pose.brassLight))
    }

    crystalLayer(d: d)
    ...
```

In `underGlassContent`, with shaders, the card assembly is `brassCardAssembly(d:)`. The brass takes the binnacle lamp in its own shader, so the lamp's warm pool goes under it. As in the prototype, the pool is laid twice: on the bowl's floor before the card assembly, and on the card inside it, where `lampLight(d:within:)` lights only the card's circle and keeps the pool where it was. (The first version of this section dropped the bowl's pool. The prototype keeps it, and C10 compares the app with the prototype.) Without shaders, `cardAssembly(d:)` and the pool after the wall's shadow are as before:

```swift
if usesShaders {
    // The brass takes the lamp in its own shader, so the lamp's
    // pool goes under it: on the bowl's floor here, and on the
    // card inside the assembly.
    lampLight(d: d)

    brassCardAssembly(d: d)
        .offset(shift)

    wallShadow(d: d)
} else {
    cardAssembly(d: d)
        .offset(shift)

    wallShadow(d: d)

    lampLight(d: d)
}
```

```swift
private func lampLight(d: CGFloat, within: CGFloat? = nil) -> some View {
    let glass = d * Self.glassFraction
    let radius = max(within ?? glass, 1)
    if pose.lamp > 0.001 {
        // Fractions of the glass's radius, as fractions of this circle's.
        let near = Lighting.lampDirection.xy * (0.75 * Double(glass / radius))
        ...
```

The card assembly. Only the card takes `cardLight`. The pointer and the crown are brass, and they move with the card: the assembly is offset by the core's `pose.cardShift` (positive depth: deeper layers slide toward the raised edge) and rocked by `pose.cardTilt`, and the crown's shader adds its own height parallax on top (Section 4.2):

```swift
/// With shaders: the card with the brass pointer and crown, which rock
/// together on the pivot. Only the card takes `cardLight`, and the lamp's
/// pool lies on the card under the brass; the brass is lit by its own
/// shaders, lamp included.
private func brassCardAssembly(d: CGFloat) -> some View {
    let r = d / 2
    let glass = d * Self.glassFraction
    let lit = brassLight(glass: glass)
    let fall = pose.shadow(height: Height.pointer).screen(r)
    let shade = 0.45 * (0.3 + 0.7 * pose.shadowStrength)
    let blur = r * CGFloat(0.012 + 0.02 * pose.softness)
    let rad = Double.pi / 180
    return ZStack {
        CompassCard()
            .frame(width: d * 0.80, height: d * 0.80)
            .rotationEffect(.degrees(pose.card))
            .colorMultiply(Color(rgb: pose.cardLight))

        lampLight(d: d, within: d * 0.40)

        ZStack {
            if let pointer = pose.pointer {
                BrassPointer(lit: lit, glass: glass, turn: pointer, cardLight: pose.cardLight)
                    .frame(width: d * 0.80, height: d * 0.80)
                    .shadow(color: Color.black.opacity(shade), radius: blur, x: fall.width, y: fall.height)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: pose.pointer == nil)

        crownShadow(d: d)

        BrassCrown(lit: lit, glass: glass, card: Vector3(pose.card * rad, pose.cardTilt.x * rad, pose.cardTilt.y * rad))
    }
    .rotation3DEffect(.degrees(-pose.cardTilt.x), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
    .rotation3DEffect(.degrees(pose.cardTilt.y), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
}

/// The crown's shadow on the card: the solid swept from its skirt's disc
/// to its bead's, each moved by the pose's shadow for its own height. A
/// turned part casts their convex hull, not their union. Crisp and dense
/// in sun, which is what makes it read as heavy.
private func crownShadow(d: CGFloat) -> some View {
    let r = d / 2
    let glass = d * Self.glassFraction
    return SweptDiscs(
        from: pose.shadow(height: Height.crownSkirt).screen(r), radius: glass * 0.165,
        to: pose.shadow(height: Height.crownBead).screen(r), toRadius: glass * 0.124
    )
    .fill(Color.black)
    .frame(width: d * 0.80, height: d * 0.80)
    .blur(radius: glass * CGFloat(0.003 + 0.015 * pose.softness))
    .opacity(0.6 * (0.3 + 0.7 * pose.shadowStrength))
    .allowsHitTesting(false)
    .accessibilityHidden(true)
}
```

In `TurnedBrass.swift`:

```swift
/// The turned bezel: the engraving drawn as a white-on-black mask and lit per
/// pixel by `brassBezel`, which reads the letters' walls from the mask.
struct BrassBezel: View {
    var serial: Int
    var lit: [Float]
    /// R, the glass's radius, points.
    var glass: CGFloat
    /// One device pixel, points.
    var pixel: CGFloat
    /// Increase Contrast: the letters in solid ink over the wax, so a glint
    /// in the wax's gloss can't wash them out.
    var inked = false

    var body: some View {
        GeometryReader { proxy in
            let r = min(proxy.size.width, proxy.size.height) / 2
            ZStack {
                ZStack {
                    Color.black
                    BezelEngraving(radius: r * 0.93, fontSize: max(5, r * 0.05), serial: serial, style: .mask)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                // The shader reads the mask 1.5 device pixels either side of
                // each pixel, bilinearly, so its taps reach 2 pixels out.
                .layerEffect(shader(size: proxy.size), maxSampleOffset: CGSize(width: 2 * pixel, height: 2 * pixel))

                if inked {
                    BezelEngraving(radius: r * 0.93, fontSize: max(5, r * 0.05), serial: serial, style: .ink)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .accessibilityHidden(true)
    }

    /// `brassBezel(position, layer, center, radius, lit, count)`.
    private func shader(size: CGSize) -> Shader {
        var shader = ShaderLibrary.brassBezel(
            .float2(size.width / 2, size.height / 2),
            .float(glass),
            .floatArray(lit)
        )
        shader.dithersColor = true   // slow gradients on dark metal band in 8 bits
        return shader
    }
}

/// The turned crown over the pivot, lit per pixel by `brassCrown`: a circle
/// 0.40 R across, centred on the pivot. It draws its own contact shadow just
/// outside its foot; `CompassView` lays its cast shadow.
struct BrassCrown: View {
    var lit: [Float]
    /// R, the glass's radius, points.
    var glass: CGFloat
    /// The card's turn, its rock about x and its rock about y, radians.
    var card: Vector3

    var body: some View {
        let side = glass * 0.40
        Circle()
            .fill(shader(side: side))
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }

    /// `brassCrown(position, center, radius, card, lit, count)`.
    private func shader(side: CGFloat) -> Shader {
        var shader = ShaderLibrary.brassCrown(
            .float2(side / 2, side / 2),
            .float(glass),
            .float3(card.x, card.y, card.z),
            .floatArray(lit)
        )
        shader.dithersColor = true
        return shader
    }
}

/// The pointer's brass: two ground facets and the half-round eye, each the
/// fill of its own shape and lit by `brassFacet`. The navy inlay takes the
/// card's light. It turns itself, so the shader can turn the facets' normals
/// with it: which facet is lit follows the light continuously.
struct BrassPointer: View {
    var lit: [Float]
    /// R, the glass's radius, points.
    var glass: CGFloat
    /// `pose.pointer`, degrees clockwise.
    var turn: Double
    var cardLight: RGB

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let s = sin(15 * Double.pi / 180), c = cos(15 * Double.pi / 180)
            ZStack {
                PointerBlade(side: -1).fill(facet(size, Vector3(-s, 0, c)))
                PointerBlade(side: 1).fill(facet(size, Vector3(s, 0, c)))
                PointerEye().fill(facet(size, Vector3(0, 0, 1), ring: (0, -0.1953, 0.05255, 0.01725)), style: FillStyle(eoFill: true))
                PointerInlay().fill(Palette.navy).colorMultiply(Color(rgb: cardLight))
            }
        }
        .rotationEffect(.degrees(turn))
        .accessibilityHidden(true)
    }

    /// `brassFacet(position, place, normal, ring, zl, lit, count)`. Under the
    /// liquid, 0.02 R above the card (CARD_Z + 0.02).
    private func facet(_ size: CGSize, _ n: Vector3, ring: (Double, Double, Double, Double) = (0, 0, 0, 0)) -> Shader {
        ShaderLibrary.brassFacet(
            .float4(Double(size.width / 2), Double(size.height / 2), Double(glass), turn * .pi / 180),
            .float3(n.x, n.y, n.z),
            .float4(ring.0, ring.1, ring.2, ring.3),
            .float2(-0.03, 1.0),
            .floatArray(lit)
        )
    }
}

/// The lubber mark on the bezel: a low brass pyramid, three facets tilted 18°
/// and lit by `brassFacet`.
struct LubberPyramid: View {
    var lit: [Float]
    /// R, the glass's radius, points.
    var glass: CGFloat
    /// The compass's radius, points. The mark's centre is 0.915 r above the compass's.
    var r: CGFloat
    /// Increase Contrast: a dark outline, so the mark reads on any brass.
    var outlined = false

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let s = sin(18 * Double.pi / 180), c = cos(18 * Double.pi / 180)
            let place = (Double(w / 2), Double(h / 2 + 0.915 * r))   // the compass's centre in this frame
            ZStack {
                LubberFacet(face: .top).fill(facet(place, Vector3(0, s, c)))
                LubberFacet(face: .left).fill(facet(place, Vector3(-0.827 * s, -0.563 * s, c)))
                LubberFacet(face: .right).fill(facet(place, Vector3(0.827 * s, -0.563 * s, c)))
                if outlined {
                    DownTriangle().stroke(Palette.engraving, lineWidth: max(1, r * 0.006))
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// `brassFacet(position, place, normal, ring, zl, lit, count)`. In air on
    /// the bezel's face, 0.03 R above the glass seat.
    private func facet(_ place: (Double, Double), _ n: Vector3) -> Shader {
        ShaderLibrary.brassFacet(
            .float4(place.0, place.1, Double(glass), 0),
            .float3(n.x, n.y, n.z),
            .float4(0.0, 0.0, 0.0, 0.0),
            .float2(0.03, 0.0),
            .floatArray(lit)
        )
    }
}

/// The convex hull of two discs whose centres are offset from the frame's
/// centre (points): nine discs swept between them, centre and radius
/// interpolated linearly, in one path (nonzero fill, so one shape). The
/// scallops between them are under a tenth of a pixel.
struct SweptDiscs: Shape {
    var from: CGSize
    var radius: CGFloat
    var to: CGSize
    var toRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for i in 0...8 {
            let t = CGFloat(i) / 8
            let x = rect.midX + from.width + (to.width - from.width) * t
            let y = rect.midY + from.height + (to.height - from.height) * t
            let s = radius + (toRadius - radius) * t
            path.addEllipse(in: CGRect(x: x - s, y: y - s, width: 2 * s, height: 2 * s))
        }
        return path
    }
}
```

`PointerBlade(side:)`, `PointerEye` and `PointerInlay` are `Shape`s holding `PubPointer`'s points: frame-radius units, y down, origin at the frame's centre. The blade is (0, −0.93), (0.07·side, −0.16), (0.042·side, 0.15), (0, 0.15). The eye is two circles, eo-filled: centre (0, 0.21), radii 0.075 and 0.038. The inlay is (0, −0.80), (−0.026, −0.34), (0, −0.27), (0.026, −0.34). `BrassPointer` turns itself, so it gets no `.rotationEffect` outside. The fallback keeps `pointerLayer` and `PubPointer` unchanged. `LubberFacet` is a triangle on its rect. Let tl = (minX, minY), tr = (maxX, minY), b = (midX, maxY) and the apex c = (midX, minY + height/3). The top face is tr, tl, c; the left is tl, b, c; the right is b, tr, c.

`ArcText` has `var style: Style = .engraved`, with `enum Style { case engraved, mask, ink }`. `.engraved` is the painted bezel's look, kept for the fallback. `.mask` draws `Color.white` with no shadow, for the shader. `.ink` draws `Palette.engraving` with no shadow. `BezelEngraving` passes the style through.

**Increase Contrast.** The lens and the crystal keep their handling (no lensing, a thinner veil). The brass adds two things, so the engraving and the lubber mark stay legible whatever the metal mirrors. `BrassBezel(inked: true)` lays the letters in solid `Palette.engraving` over the shader's wax: in a coaxial hold the wax's 4 % gloss can mirror the sun and wash the letters out (C6). `LubberPyramid(outlined: true)` strokes the triangle's outline in the same ink. Nothing else changes, and Reduce Transparency changes nothing on the brass.

**The calls, argument by argument.** Each `ShaderLibrary` call passes, in order, every argument of its stitchable signature after the ones SwiftUI supplies (`position`, and the `layer` for a layer effect). `.floatArray` fills a `device const float *` and its `int count`. `Shader.Argument.float…` are generic over `BinaryFloatingPoint` and send 32-bit floats.

| Call (file) | How it's applied | Stitchable signature | Arguments, in order |
|---|---|---|---|
| `BrassBezel.shader(size:)` (`TurnedBrass.swift`) | `.layerEffect(_, maxSampleOffset: 2 device px)` over the mask (Color.black plus `BezelEngraving(style: .mask)`), `dithersColor = true` | `half4 brassBezel(float2 position, SwiftUI::Layer layer, float2 center, float radius, device const float *lit, int count)` | `.float2(size.width / 2, size.height / 2)` → `center`, the compass centre in the bezel's frame, points; `.float(glass)` → `radius`, R in points; `.floatArray(lit)` → `lit`, `count` (24) |
| `BrassCrown.shader(side:)` (`TurnedBrass.swift`) | `Circle().fill(_)`, a circle 0.40 R across centred on the pivot, `dithersColor = true` | `half4 brassCrown(float2 position, float2 center, float radius, float3 card, device const float *lit, int count)` | `.float2(side / 2, side / 2)` → `center`; `.float(glass)` → `radius`; `.float3(card.x, card.y, card.z)` → `card`: the card's turn, its rock about x, its rock about y, radians; `.floatArray(lit)` → `lit`, `count` |
| `BrassPointer.facet(_:_:ring:)` (`TurnedBrass.swift`), three times | `PointerBlade(side: −1)`, `PointerBlade(side: 1)` and `PointerEye()` (eo-fill) filled with it, then `.rotationEffect(.degrees(turn))` | `half4 brassFacet(float2 position, float4 place, float3 normal, float4 ring, float2 zl, device const float *lit, int count)` | `.float4(w / 2, h / 2, glass, turn · π/180)` → `place`; `.float3(n)` → `normal`, (∓sin 15°, 0, cos 15°) for the blades, (0, 0, 1) for the eye; `.float4(ring)` → `ring`, zeros for the blades and (0, −0.1953, 0.05255, 0.01725) for the eye; `.float2(−0.03, 1.0)` → `zl`, CARD_Z + 0.02 under the liquid; `.floatArray(lit)` → `lit`, `count` |
| `LubberPyramid.facet(_:_:)` (`TurnedBrass.swift`), three times | `LubberFacet(face: .top / .left / .right)` filled with it | the same `brassFacet` | `.float4(w / 2, h / 2 + 0.915 r, glass, 0)` → `place`, the compass centre in the mark's frame; `.float3(n)` → `normal`, the three faces of Section 4.3; `.float4(0, 0, 0, 0)` → `ring`; `.float2(0.03, 0.0)` → `zl`, in air; `.floatArray(lit)` → `lit`, `count` |

All of these are iOS 17 API: `ShaderLibrary`, `Shader` as a `ShapeStyle`, `layerEffect(_:maxSampleOffset:isEnabled:)`, `Shader.dithersColor` and `.floatArray`.

**Not used on the shader path** (kept only for `usesShaders == false`): `CompassBezel` with `BezelSheen`, `BezelFalloff`, `Brass.spun`, `LatheRings`, `BezelEdge`, its stroke borders, `PatinaLayer` and `.colorMultiply(brassLight)`; `cardAssembly` with `CenterCap`, `PubPointer` and `CompassView.bevel`; `BezelMark`; and the lamp's pool laid after the wall's shadow. `Height.cap` (0.03) stays for the fallback's `CenterCap` shadow. The pose's `sheenAngle`, `sheenContrast`, `brassLight` (the colour), `lightAngle` and `facing` then feed only the fallback.

### 9.3 Prototype call sites

Pack the pose exactly as the app does:

```js
const IVORY = [0xEC, 0xE3, 0xCE].map(x => x / 255);
const lin = x => x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
const luma = c => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
function brassLight(p, patina, serial, pixel) {          // pixel = 1 / (S * R in points)
  const K = rgb.mul(p.keyColor, p.keyIntensity);
  const Ecard = rgb.add(rgb.add(p.ambient, rgb.mul(p.keyColor, p.keyIntensity * Math.max(0, p.light.z))),
                        rgb.mul(LAMP_COLOR, p.lamp * Math.max(0, LAMP_DIR.z)));
  const expo = luma(p.cardLight) / Math.max(luma(Ecard), 0.05);
  const card = [p.cardLight.r, p.cardLight.g, p.cardLight.b].map((l, i) => lin(Math.min(1, IVORY[i] * l)));
  const seed = ((Math.max(0, serial) * 0.6180339887) % 1) * 64;
  return [p.light.x, p.light.y, p.light.z, p.eye.x, p.eye.y, p.eye.z, p.up.x, p.up.y, p.up.z,
    K.r, K.g, K.b, p.ambient.r, p.ambient.g, p.ambient.b, p.lamp, p.softness, expo, card[0], card[1], card[2], patina, seed, pixel];
}
```

One WebGL 1 program (`makeBrass()`, built like `makeCrystal()`), whose fragment shader is Appendix A followed by:

```glsl
uniform float uLit[24];
uniform vec2 uSize;        // this canvas, device px
uniform float uScale;      // device px per point (S)
uniform float uRpt;        // R, points
uniform vec2 uCentre;      // the compass centre in this canvas, points from the top left
uniform float uPass;       // 0 bezel + lubber mark, 1 crown, 2 pointer
uniform vec3 uCardP;       // card turn, rock x, rock y (rad)
uniform float uPtr;        // the pointer's turn on screen, rad clockwise
uniform vec3 uCardLight;   // for the navy inlay
uniform sampler2D uMask;   // engraving, white on black, on this canvas's pixel grid (pass 0)
Lit unpackLit() {
  Lit k;
  k.L = normalize(vec3(uLit[0], uLit[1], uLit[2])); k.V = normalize(vec3(uLit[3], uLit[4], uLit[5])); k.U = normalize(vec3(uLit[6], uLit[7], uLit[8]));
  k.K = vec3(uLit[9], uLit[10], uLit[11]); k.A = vec3(uLit[12], uLit[13], uLit[14]);
  k.lamp = uLit[15]; k.soft = clamp(uLit[16], 0.0, 1.0); k.expo = uLit[17];
  k.card = vec3(uLit[18], uLit[19], uLit[20]); k.patina = uLit[21]; k.seed = uLit[22]; k.px = uLit[23];
  return k;
}
float segDist(vec2 p, vec2 a, vec2 b) { vec2 e = b - a; return (e.x * (p.y - a.y) - e.y * (p.x - a.x)) / length(e); }
float triCov(vec2 p, vec2 a, vec2 b, vec2 c, float px) { return clamp(min(segDist(p, a, b), min(segDist(p, b, c), segDist(p, c, a))) / px + 0.5, 0.0, 1.0); }
float quadCov(vec2 p, vec2 a, vec2 b, vec2 c, vec2 d, float px) {
  return clamp(min(min(segDist(p, a, b), segDist(p, b, c)), min(segDist(p, c, d), segDist(p, d, a))) / px + 0.5, 0.0, 1.0);
}
vec2 rot(vec2 v, float a) { float c = cos(a), s = sin(a); return vec2(c * v.x + s * v.y, -s * v.x + c * v.y); }   // clockwise on screen
vec4 over(vec4 dst, vec4 src) { return src + (1.0 - src.a) * dst; }                                            // premultiplied
void main() {
  Lit k = unpackLit();
  vec2 pos = vec2(gl_FragCoord.x, uSize.y - gl_FragCoord.y);              // device px from the top left
  vec2 p = vec2(pos.x / uScale - uCentre.x, uCentre.y - pos.y / uScale) / uRpt;
  float px = k.px;
  vec4 col = vec4(0.0);
  if (uPass < 0.5) {
    float d = length(p);
    if (d > 0.99 && d < RIM + 0.01) {
      vec2 uv = pos / uSize, e = 1.5 / uSize;                          // bilinear taps 1.5 px out: each averages two pixels
      float m = texture2D(uMask, uv).g;
      vec2 g = (1.0 / 3.0) * vec2(texture2D(uMask, uv + vec2(e.x, 0.0)).g - texture2D(uMask, uv - vec2(e.x, 0.0)).g,
                                  texture2D(uMask, uv - vec2(0.0, e.y)).g - texture2D(uMask, uv + vec2(0.0, e.y)).g);
      col = bezel(p, m, g, k);
    }
    vec2 TL = vec2(-0.0436, 1.096), TR = vec2(0.0436, 1.096), BB = vec2(0.0, 1.032), C = vec2(0.0, 1.0747);
    float s18 = 0.309, c18 = 0.951;
    float ct = triCov(p, TR, TL, C, px), cl = triCov(p, TL, BB, C, px), cr = triCov(p, BB, TR, C, px);
    if (ct > 0.0) col = over(col, facet(p, vec3(0.0, s18, c18), vec4(0.0), vec2(0.03, 0.0), k) * ct);
    if (cl > 0.0) col = over(col, facet(p, vec3(-0.827 * s18, -0.563 * s18, c18), vec4(0.0), vec2(0.03, 0.0), k) * cl);
    if (cr > 0.0) col = over(col, facet(p, vec3(0.827 * s18, -0.563 * s18, c18), vec4(0.0), vec2(0.03, 0.0), k) * cr);
  } else if (uPass < 1.5) {
    col = crown(p, uCardP, k);
  } else {
    vec2 pl = rot(p, -uPtr);                                              // pointer frame
    float s15 = 0.2588, c15 = 0.9659;
    float cL = quadCov(pl, vec2(0.0, 0.8649), vec2(-0.0651, 0.1488), vec2(-0.0391, -0.1395), vec2(0.0, -0.1395), px);
    float cR = quadCov(pl, vec2(0.0, 0.8649), vec2(0.0, -0.1395), vec2(0.0391, -0.1395), vec2(0.0651, 0.1488), px);
    if (cL > 0.0) col = over(col, facet(p, vec3(rot(vec2(-s15, 0.0), uPtr), c15), vec4(0.0), vec2(CARD_Z + 0.02, 1.0), k) * cL);
    if (cR > 0.0) col = over(col, facet(p, vec3(rot(vec2(s15, 0.0), uPtr), c15), vec4(0.0), vec2(CARD_Z + 0.02, 1.0), k) * cR);
    float ci = quadCov(pl, vec2(0.0, 0.744), vec2(-0.0242, 0.3162), vec2(0.0, 0.2511), vec2(0.0242, 0.3162), px);
    col = over(col, vec4(vec3(0.0667, 0.1098, 0.1804) * uCardLight, 1.0) * ci);
    vec2 rc = vec2(0.0, -0.1953); float dr = length(pl - rc);
    float ce = clamp((0.0698 - dr) / px + 0.5, 0.0, 1.0) * clamp((dr - 0.0353) / px + 0.5, 0.0, 1.0);
    if (ce > 0.0) col = over(col, facet(p, vec3(0.0, 0.0, 1.0), vec4(rot(rc, uPtr), 0.05255, 0.01725), vec2(CARD_Z + 0.02, 1.0), k) * ce);
  }
  gl_FragColor = col;
}
```

Wiring in the prototype (`design/instrument.html`):

- `buildStatic()`: draw the engraving mask (white glyphs on black, the same `ArcText` placement as now: radius 0.93 r, font 0.05 r) into a 2r·S square canvas and upload it as `uMask`, with `LINEAR` filtering (the wall taps rely on it). Drop `sprites.spun` and the brass parts of `sprites.bezel`.
- `drawOuter(p)`: keep step 1 (the instrument's shadow). Replace step 2 (lines "2. The bezel, multiplied by brassLight" through the `multiply` fill) with one pass-0 render, a canvas 2r·S square with uCentre (r, r), drawn at (−r, −r, 2r, 2r). Add the Lit values to `outerChanged` (redraw when any differs by > 1e-3).
- `drawCardAssembly(p)`: draw the card and multiply it by cardLight first (clip to the card), then the lamp pool (moved from `drawUnder`). Then the pointer's shadow as now, then the pass-2 canvas (1.6 r square, uCentre (0.8 r, 0.8 r)) drawn unrotated, replacing `pointerSprite(bevel)`. Then the crown's shadow (the hull of the skirt's and the bead's discs, swept in one path as in §9.2: blur `R·(0.003 + 0.015·softness)`, alpha `0.6·(0.3 + 0.7·shadowStrength)`) and the pass-1 canvas (0.40 R square, uCentre (0.2 R, 0.2 R)), replacing the cap's gradients. Nothing after the brass multiplies the assembly.
- `uCardP = (p.card, p.cardTilt.x, p.cardTilt.y)` in radians. `uPtr = p.pointer` in radians. pixel = 1/(S·R).
- The prototype's port of the core follows `Instrument.swift`: `compose()` gives `cardShift = eyeShift·cardDepth` and `floorShift = eyeShift·floorDepth` (positive: deeper layers slide toward the raised edge), and `step()` keeps the remembered grip only from a real gravity reading. The crown pass's own parallax (Section 4.2) assumes the card has already slid that way.

## 10. Performance notes

The bezel covers about 224 k pixels on an iPhone 17 Pro (R = 150.5 pt at 3x) and the crown about 17 k. Each costs one `shade()`: three env lookups with the lacquer's, four GGX evaluations (two with a representative point), a few hashes, and five profile taps (the crown adds two more for its parallax, seven `crownH` calls in all). The work is pure ALU with no textures except the mask's five taps, so expect well under 2 ms of GPU time per frame. Measure in Instruments (D3). SwiftUI re-runs the shader only when its arguments change. At rest the pose is still, so nothing redraws.

## 11. What was verified

Nothing here has been through Apple's Metal compiler, SwiftUI's shader pipeline or a simulator yet. The checks below ran on Linux and in Chromium, with tools kept outside the repo:

- The two ports are Appendices A and B. `Binnacle/Design/Brass.metal` is Appendix B, byte for byte. The shader library in `design/instrument.html` (from `// ===== Binnacle turned brass` up to `uniform float uLit[24];`) is Appendix A, byte for byte.
- A WebGL harness page renders the whole compass at phone scale in one pass, using a JavaScript port of the core for the pose. Playwright drives it in Chromium, which renders WebGL in software (SwiftShader).
- A C++ harness compiles `Brass.metal` as C++ (`clang++ -std=c++17 -Wall`) against a small stand-in for the Metal standard library and `SwiftUI_Metal.h`, and calls the three stitchable entry points per pixel. The stand-in defines only same-type overloads, as MSL does. The engraving mask is sampled through a `SwiftUI::Layer` stand-in that filters bilinearly, as GL `LINEAR` does. A Python script compares the WebGL and C++ renders, part by part. Another rewrites Appendices A and B from the two port files and checks that the GLSL is exactly the library part of the prototype's shader.
- A sweep script runs the daylight hand-tilt sweep on a prototype page and gates it on C11.
- Renders: a contact sheet of eight poses (studio flat, day, dusk, night, patina 0, patina 1, eye shift with card rock, and heading 124°) and one of the crown in day, dusk, night and patina 1. There are single cases at 3x (350 pt), 2x (323 pt) and 3x Max (388 pt).

Results, the wear fix from the review of metal 5 (11 December 2026, on Linux and in Chromium). `AGE_3` (0.495, 0.386, 0.331) → (0.280, 0.210, 0.180) and the film's haze a = 0.35·tarn⁴ → 0.10·tarn⁴, in both ports: the change the reviewer tested. Two rewrites that leave the maths as it was go with it: `damp`'s smoothstep with rising edges (Section 1.3) and `edge()`'s width held to at least 0.0001 (Section 3.2). Applied alone to metal 5, each leaves the CPU renders of the four parity poses byte-identical.

- **Compiles**: `Brass.metal` (SHA-256 `6b65b5bd4659b4065632c80d972a69ce8f06ff5d68043cc9dc27f9ebb19ff359`, Appendix B byte for byte) builds as C++ through the stand-in (clang 18.1.3, `-std=c++17 -Wall`) with no warnings.
- **Parity, WebGL vs Metal port** (the same four poses and harnesses as metal 5), p99.9 / max / pixels > 4:

| Pose | All | Bezel | Crown | Pointer |
|---|---|---|---|---|
| day, card rock (3, −2) | 3 / 20 / 54 | 0 / 1 / 0 | 2 / 19 / 1 | 5 / 20 / 53 |
| night, patina 0.8 | 2 / 4 / 0 | 1 / 1 / 0 | 2 / 3 / 0 | 4 / 4 / 0 |
| studio, eye shift (0.15, −0.1), patina 0 | 2 / 6 / 11 | 1 / 1 / 0 | 2 / 3 / 0 | 5 / 6 / 11 |
| studio, patina 1 | 1 / 11 / 2 | 1 / 1 / 0 | 1 / 11 / 1 | 3 / 9 / 1 |

  On the bezel the ports agree within 1 level and on the crown within 2, except the same one pixel at 0.168 R as before.
- **Wear direction** (the check now in C8): the prototype's patina slider at 0, 0.35, 0.65 and 1 in each sky, 390 × 844 at 3x. The bezel's mean luminance from patina 0.35 to 1 changes by −29 % in the studio light, −13 % in day, −33 % at dusk and −13 % at night; metal 5, in the same run, by −1 %, +35 %, −14 % and +37 %. The turned face's mean colour in the studio light goes from sRGB (81, 72, 48) at patina 0 to (69, 55, 36) at patina 1, darker and browner (metal 5: to (92, 75, 49), lighter). C8 on the turned face, patina 0 → 1 in the studio light: 21.0 → 8.3 (metal 5: 21.0 → 4.2), so it still more than halves, and the old face keeps its turning.
- **Prototype**: the standard shot set, measured with the same script, against metal 5 re-run in the same session (in brackets). No console errors. Bezel p99/p05, crown p99/p05, turned face p99/p05, bezel clip, B/R, p99 max channel bezel / crown: night 60.3 (57.0), 27.8 (27.8), 50.1 (41.7), 4.8 % (4.9), 0.53 (0.52), 255 / 246 (255 / 246); dusk 48.1 (48.1), 35.7 (35.7), 18.0 (16.6), 3.9 % (3.9), 0.74 (0.74), 255 / 245 (255 / 245); day 27.0 (25.0), 14.6 (14.6), 25.0 (23.0), 6.2 % (6.4), 0.58 (0.58), 255 / 251 (255 / 251); studio 43.6 (43.2), 35.1 (35.1), 20.5 (18.2), 2.0 % (2.0), 0.57 (0.57), 255 / 249 (255 / 249); studio at patina 0 unchanged; studio at patina 1 54.3 (36.7), 29.2 (22.2), 8.3 (4.2), 1.6 % (1.1), 0.61 (0.57), 254 / 248 (251 / 250), with G > R on 0.86 % of the bezel (0.7), all in the seam, the throat's foot and the step's corner. The brightest face bins and the crown's swings (10, 8, 8, 5, 5, 5) are as before, and the jewel's medians are within 2 levels. This run's studio shot at patina 0 reads 41.9 / 44.3 / 21.0 for both metals, against 46.1 / 44.8 / 29.8 in the metal 5 table below, so compare within a run.
- **Daylight hand-tilt sweep (C11)**: the gate passes. 17 of the 25 poses are ruled; the worst clip among them is 10.7 % (p28_r12; metal 5 11.1 %) and the lowest face ratio 9.3 (9.5); the median clip over all 25 is 7.5 % (7.8). The margin is now 1.3 points, so no pose is flagged as near.
- **Margins**: the dusk crown's p99 max channel is still exactly 245, C2's floor, and dusk's B/R is 0.74 against C3's 0.80.

Results, the port into the app (11 December 2026, on Linux):

- **Brass.metal.** Before the wear fix, `Binnacle/Design/Brass.metal` was byte-identical to the reference port (SHA-256 `9222d48e9f1af5b450c74303f91414a05c2969dcc9dcbcdfba32dc6cd0169cc0`) and to Appendix B. The repo's copy compiled as C++ through the stand-in (clang 18.1.3, `-std=c++17 -Wall`) with no warnings; with `-Wextra` the only warning is the harness's own unused `argc`. Its renders of the four parity poses (day with card rock, night at patina 0.8, studio with eye shift, studio at patina 1; 3x, 1113 × 1113 px) were byte-identical to metal 5's C++ renders, which the metal 5 parity table below was measured on. This is a C++ shim, not Apple's compiler, so D4 stands.
- **Core.** `BrassLight.swift` and its seven tests (Section 9.1). All 88 core tests pass on Linux with Swift 6.2.
- **App.** The whole app (19 Swift files) type-checks in the Swift 6 language mode on Linux (Swift 6.2, `swiftc -emit-sil`, whole module), against the real `BinnacleCore` and stand-ins for SwiftUI and the other Apple frameworks whose declarations follow the iOS 26.2 SDK's interfaces. No errors and no warnings. A type check can't show what SwiftUI does with the shaders at run time.
- **Calls.** The four `ShaderLibrary` calls were checked by hand against the stitchable signatures (the table in Section 9.2).
- **Prototype.** `design/instrument.html` is the prototype as reviewed for metal 5, now with the wear fix above. Opened from the repo in Chromium, it runs the WebGL brass with no console errors; the only warnings are SwiftShader's ReadPixels stall notes.
- **Colour space (D1).** `Materials.metal` can't settle it. The crystal takes its colours through `.color`, which SwiftUI hands over in the working colour space, and returns its result in that same space, so it renders the same whichever space that is; the lens only resamples its layer. `Brass.metal` computes in linear light from raw floats and encodes sRGB itself. That is right if SwiftUI composites shader output gamma-encoded, as its default, non-linear colour rendering does. So the two files don't disagree, and the first CI screenshot decides, as D1 says.

Results, metal 5 (the fourth revision in the status line). Earlier metals were kept outside the repo. Of the six changes in the metal 4 critique, two are applied: the face's finish with the tarnish exponent (its change 1), and the step's meniscus (its change 3, without its `− rule`, see below). Two are not (its changes 2 and 4, at the end of this block). Its change 5, the margins, is re-measured here, and its change 6 is the gate for C11.

- **Compiles**: the C++ harness (`clang++ -std=c++17 -Wall`) builds `Brass.metal` with no warnings. With `-Wextra` the only warning is the harness's own unused `argc`.
- **Parity, WebGL vs Metal port, brass only, 3x, 257 k pixels** (the same four cases as metal 4, compared part by part), p99.9 / max / pixels > 4:

| Pose | All | Bezel | Crown | Pointer |
|---|---|---|---|---|
| day, card rock (3, −2) | 3 / 20 / 50 | 0 / 1 / 0 | 2 / 19 / 1 | 5 / 20 / 49 |
| night, patina 0.8 | 2 / 4 / 0 | 1 / 1 / 0 | 1 / 3 / 0 | 3 / 4 / 0 |
| studio, eye shift (0.15, −0.1), patina 0 | 2 / 6 / 11 | 1 / 1 / 0 | 2 / 3 / 0 | 5 / 6 / 11 |
| studio, patina 1 | 1 / 10 / 2 | 1 / 1 / 0 | 1 / 10 / 1 | 3 / 8 / 1 |

  On the bezel the ports agree within 1 level. On the crown they agree within 2, except for one pixel at 0.168 R, the pointer's eye ring under the crown's contact shadow, the same pixel as in metal 4 (19 and 10 levels, against 18 and 8). The engraving mask is byte-identical to metal 4's.
- **Prototype**: the standard shot set (390 × 844 at 3x and 2x and 1280 × 800, in night, dusk, day and studio light; a tilt series; 3x close-ups; patina 0 and 1; the no-WebGL fallback), with comparison sheets. No console errors; the only warnings are SwiftShader's ReadPixels stall notes. The no-WebGL fallback's code is unchanged, and its shot differs from metal 4's by at most 3 levels. Measured on the 3x phone shots with the measurement script used since metal 3 (metal 4 in brackets):

| Case | Bezel p99/p05 Y | Crown p99/p05 Y | Turned face p99/p05 | Bezel px ≥ 250 | Bright-highlight B/R | Brightest face bin vs light | Bezel G > R | Crown swings (min) | p99 max channel, bezel / crown |
|---|---|---|---|---|---|---|---|---|---|
| night | 57.0 (56.2) | 27.8 (27.6) | 41.7 (34.4) | 4.9 % (5.2) | 0.52 (0.50) | 132.5° (lamp 132°) | 0 % | 10 (10) | 255 / 246 (255 / 246) |
| dusk | 48.1 (47.4) | 35.7 (35.6) | 16.6 (14.9) | 3.9 % (4.2) | 0.74 (0.75) | 132.5° (lamp 132°) | 0 % | 8 (8) | 255 / 245 (255 / 245) |
| day | 25.0 (23.6) | 14.6 (14.6) | 23.0 (21.5) | 6.4 % (7.0) | 0.58 (0.58) | 347.5° vs 347° | 0 % | 8 (8) | 255 / 251 (255 / 251) |
| studio | 43.3 (43.5) | 35.1 (34.9) | 18.1 (16.3) | 2.0 % (2.1) | 0.57 (0.57) | 137.5° vs 139° | 0 % | 5 (5) | 255 / 249 (255 / 249) |
| studio, patina 0 | 46.1 (45.6) | 44.8 (44.6) | 29.8 (28.0) | 2.2 % (2.2) | 0.62 (0.62) | — | 0 % | 7 (7) | 255 / 250 (255 / 250) |
| studio, patina 1 | 36.6 (36.2) | 22.6 (19.2) | 4.2 (4.1) | 1.1 % (1.1) | 0.57 (0.57) | — | 0.7 % (0.6), in the seam, at the throat's foot and in the step's corner | 5 (7) | 251 / 250 (251 / 250) |

  The turned face's contrast rises in every sky, most at night (34.4 → 41.7): the wedges are tighter, with a hotter core and darker metal between them (a 3x crop of the bezel's right side in day). The crown is all but unchanged at the default patina: its film's a falls from 0.005 to 0.001, and the dome's α from 0.026 to 0.025. At patina 1 the crown's film is a little less hazy (0.05–0.23 instead of 0.08–0.26 over tarn 0.6–0.9), so its contrast rises (19.2 → 22.6), but its fewest swings in a 40° sector fall from 7 to 5, still over C5's 4. C8 on the turned face: 29.8 → 4.2. Margins: the dusk crown's p99 max channel is still exactly 245, C2's floor, and dusk's B/R is 0.74 against C3's 0.80. The jewel's median is (123, 38, 37) at night, (110, 37, 41) at dusk, (127, 57, 59) in day and (111, 41, 42) in the studio light, as in metal 4. In the drag-tilted day shots (eye shift held as in metal 3 and 4; H 6.7° and 8.5° from the normal, so coaxial) the bezel clips 15.3 % (20.6) and 12.1 % (15.3), and the turned face's p99/p05 is 10.4 (6.0) and 14.7 (9.5). At night the drag-right shot clips 7.4 % (7.6).
- **Daylight hand-tilt sweep (C11)**: The sweep script runs the 25-pose sweep (the critic's: pitch 18–58°, roll −24…24°, 2x, 1.2 s after each move, so with the grip's eye shift still in) and then a gate, which exits 1 if C11 fails and flags a ruled pose within one point of 12 % as "near". Metal 5: the gate passes. 17 of the 25 poses have H more than 10° from the normal; among them the worst clip is 11.1 % (p28_r12, H 10.9°; metal 4 13.0 %) and the lowest face ratio 9.5 (p58_r−24). A second run gave 11.1 % again. The margin is 0.9 point, a little short of the one point the critique asked for, so the gate reports p28_r12 as near. Over all 25 poses, 7 clip more than 12 % (metal 4: 9), all with H 3.5–8.6° from the normal; 2 have a face ratio under 5 (p38_r24 4.3, p48_r24 4.2; metal 4 2.4 and 2.0); the median clip is 7.8 % (9.1). The same gate fails metal 4's sweep, on p28_r12. In the critic's settled coaxial hold p48r24 the bezel clips 20.7 % (26.4), the face's p99/p05 is 10.0 (5.9), its brightest bin is 32.5° against the key's 36° (metal 4: 62.5°), and the upper lettering band's p10 Y falls from 0.213 to 0.126. That fall is the face between the letters, which is darker; the letters themselves are as grey as before. The roll-24° column still flashes as one pale ring on the sweep's contact sheet, which C11 exempts.
- **Verdigris at the step's foot** (a 4x crop at patina 1): at patina 1 the crusts there are granular patches 2–4 px wide at 3x, like those at the throat's foot, instead of a dashed line one or two pixels wide. They run from 1.122 to 1.130 R (metal 4: 1.124–1.130). The critique's formula also subtracted `rule` from `wet`. The outer rule line at 1.125 R lies inside the meniscus, and its weight (1 at its centre, over ±0.0025 R) is larger than the thin inner part of the meniscus, so the subtraction removed every crust inside about 1.127 R and left them where metal 4 had them (538 G > R pixels in the step's corner at patina 1, against 526 in metal 4 and 751 without the subtraction). It is left out: water fills that groove as it fills the corner. Nothing changes at the default patina, where there is no verdigris.
- **Not applied: a softer tone-map shoulder** (the critique's change 2, `mt = 0.55 + 0.45·(1 − e^(−(m − 0.55)/0.45))`). It passes the sweep, but it takes the dusk crown's p99 max channel to 244 and patina 1's bezel to 245, under or on C2's floor, and change 1 passes the sweep without it. If a softer shoulder is wanted later, C2's crown floor has to move with it.
- **Not applied: a finite eye for the lacquer and wax** (the critique's change 4, `Vc = normalize(13·V − (P.xy, 0))` in the coat's two GGX calls). The critic measured it: in the coaxial hold p48r24 the washed letters darken only from p10 Y 0.213 to 0.169, and dusk's bezel ratio falls from 47.4 to 43.3. (Change 1 takes that measure to 0.126, but only through the face round the letters.) The grey letters in a coaxial hold are the sun's glint in a glossy wax, which a real waxed engraving shows when it is held to mirror the sun. A finite eye with a smoother wax (α about 0.01 on the floor only) might localise the glint, but it is untested, and C11 exempts that hold.

Results, metal 4 (the third revision in the status line).

- **Compiles**: the C++ harness (`clang++ -std=c++17 -Wall`) builds `Brass.metal` with no warnings. (Its only two warnings before were the harness's: the shim did not know `[[ stitchable ]]`, which it now maps to `[[ maybe_unused ]]`, and `cpu.cpp` had an unused helper.) `vnoiseP`'s wrap is written out as GLSL's `mod`, `x − per·floor(x/per)`, not MSL's `fmod`, which differs below zero.
- **Parity, WebGL vs Metal port, brass only, 3x, 257 k pixels** (the same four poses as metal 3), p99.9 / max / pixels > 4, all pixels and then by part:

| Pose | All | Bezel | Crown | Pointer |
|---|---|---|---|---|
| day, card rock (3, −2) | 3 / 19 / 51 | 0 / 1 / 0 | 2 / 18 / 1 | 5 / 19 / 50 |
| night, patina 0.8 | 2 / 4 / 0 | 1 / 1 / 0 | 1 / 4 / 0 | 4 / 4 / 0 |
| studio, eye shift (0.15, −0.1), patina 0 | 2 / 6 / 11 | 1 / 1 / 0 | 2 / 3 / 0 | 5 / 6 / 11 |
| studio, patina 1 | 1 / 8 / 2 | 1 / 1 / 0 | 1 / 8 / 1 | 3 / 7 / 1 |

  On the bezel the ports agree within 1 level and on the crown within 2; the one crown pixel over 4 in day and at patina 1 is the pointer's eye ring under the crown's contact shadow (0.168 R). Everything else over 2 is on the pointer's antialiased silhouette, which the CPU harness covers differently. The day sun is a small disc now, so the facets' highlights are sharper and that edge differs more: metal 3 in the same harness gave day 2 / 20 / 33, with the pointer at 5 / 10 / 32. The first run of metal 4 showed a one-pixel row of 10–20-level differences on the bezel along the horizontal axis: SwiftShader's `atan(−0, x)` returns 0 for x < 0, so the WebGL tarnish took the noise from the wrong side of the ring there. The angle is now taken from |p.y| (Section 1.3), and the row is gone.
- **Prototype**: the same shot set as metal 2 and 3, plus contact sheets. No console errors; the only warnings are SwiftShader's ReadPixels stall notes. The no-WebGL fallback is unchanged (3 pixels differ, by at most 3 levels). Measured on the 3x phone shots with the measurement script used since metal 3 (metal 3 in brackets):

| Case | Bezel p99/p05 Y | Crown p99/p05 Y | Turned face p99/p05 | Bezel px ≥ 250 | Bright-highlight B/R | Brightest face bin vs light | Bezel G > R | Crown swings (min) | Darkest letters, p10 Y |
|---|---|---|---|---|---|---|---|---|---|
| night | 56.2 (49.9) | 27.6 (22.6) | 34.4 (19.7) | 5.2 % (6.6) | 0.50 (0.49) | 132.5° (lamp 132°) | 0 % | 10 (6) | 0.021 (0.031) |
| dusk | 47.4 (36.0) | 35.6 (27.1) | 14.9 (12.0) | 4.2 % (5.2) | 0.75 (0.76) | 132.5° (lamp 132°) | 0 % | 8 (6) | 0.042 (0.050) |
| day | 23.6 (15.9) | 14.6 (11.8) | 21.5 (10.9) | 7.0 % (8.3) | 0.58 (0.58) | 347.5° vs 347° | 0 % | 8 (6) | 0.039 (0.064) |
| studio | 43.5 (39.6) | 34.9 (31.9) | 16.3 (11.4) | 2.1 % (2.8) | 0.57 (0.57) | 137.5° vs 139° | 0 % | 5 (5) | 0.019 (0.022) |
| studio, patina 0 | 45.6 (45.8) | 44.6 (47.7) | 28.0 (26.3) | 2.2 % (2.4) | 0.62 (0.62) | — | 0 % | 7 (6) | 0.029 (0.032) |
| studio, patina 1 | 36.2 (32.6) | 19.2 (14.7) | 4.1 (4.5) | 1.1 % (0.5) | 0.57 (0.58) | — | 0.6 % (1.26), in the seam and at the throat's and the step's foot | 7 (4) | 0.020 (0.020) |

  The bezel's p99 max channel is 255 in every sky and 251 at patina 1 (metal 3: 239, under C2's 245). The crown's is 246, 245, 251 and 249 (night, dusk, day, studio). The jewel's median is (123, 38, 37) at night, (110, 37, 41) at dusk, (127, 57, 59) in day and (111, 41, 42) in the studio light. C8 on the turned face: 28.0 → 4.1. Dusk's B/R stays at 0.75 against C3's 0.80. The crown's swings rose because its polished parts have their own α again (the dome 0.026, not 0.047), so the window, the total-reflection ring and the bead's lines are crisp; the arris and the plain margin add one more. In the drag-tilted day shots, which hold the eye shift (−0.12, 0) and (−0.11, −0.09) as in metal 3, the bezel clips 20.6 % (44.9) and 15.3 % (25.4), the turned face's p99/p05 is 6.0 (2.9) and 9.5 (4.4), and the darkest letters are 0.187 (0.326) and 0.102 (0.164).
- **Daylight hand-tilt sweep**: the critic's sweep (25 held hand tilts, pitch 18–58°, roll −24…24°, 2x, 1.2 s after each move, so with the grip's eye shift still in) and its measurement script, with a contact sheet. Poses whose bezel clips more than 12 %: 9 of 25 (metal 3: 12). Poses whose turned face's p99/p05 is under 5: 2 (7). Median clip 9.1 % (11.6). All nine poses over 12 % have the half vector within 10.7° of the face normal (3.3–10.7°); every pose with it further off clips 10.7 % or less. At ordinary holds (pitch 28–58°, roll 12°) the ring now shows two opposed wedges with dark sky between them instead of one even cream band. The two poses under 5 (pitch 38 and 48, roll 24; H 3.3–3.5° off the normal) are the sun mirrored straight back at you: the whole ring flashes, as real turned brass does, and the lower lettering washes out in the wax's gloss.
- **Crown**: the knurl's 48 teeth still read as reeding, and their lit and dark flanks swap across the light (in day the sign of the flank difference follows et·L with correlation −0.96 over eight sectors, as in metal 3). The land's arris is one continuous line with a plain margin below it; the chain of beads at the teeth's inner ends is gone (a 5x crop). The cast shadow at patina 1 in the studio light is one convex outline (the 3x crown crop).
- **Parallax**: the grip is held and the eye shift pinned through the remembered grip, studio light. At eye shift (0.28, 0.02) the card moves 7.0–7.3 px right at 3x (rule: 0.05·0.28·467 = 6.6 px), the crown's foot outline 7.5 px with it, and the jewel 4.8 px left: 12.1 px against the card (rule 12.9 px). At (0, 0.22) the card moves 5.1–5.6 px up and the jewel 3.8 px down. The pointer is drawn in the same layer as the card and the crown, so all three move together; the dome moves the other way. The prototype also mirrors the core's fix for the remembered grip: only a real gravity reading may seed it.
- **Not applied: the finite eye** (the critic's change 6, `V = normalize(13·V − (P.xy, 0))` in `shade()`). It keeps parity (bezel within 1 level, crown within 2), and in the most coaxial pose (pitch 38, roll 33, eye shift settled) it darkens the washed-out letters from p10 Y 0.182 to 0.094. But it makes the flat skies worse: the turned face's p99/p05 falls in every sky (night 34.4 → 31.6, day 21.5 → 19.8, studio 16.3 → 15.4, patina 0 20.1 → 17.3), the letters lighten (day 0.039 → 0.043, dusk 0.042 → 0.048, studio 0.019 → 0.026), and dusk's bezel ratio and clipping slip (47.2 → 46.1, 4.2 → 4.8 %). Moving the viewer's dark disc to the near eye as well, which is the consistent form, is worse still (day face 16.3, studio letters 0.036). Measured on both variants in the four skies and in the coaxial holds.

Results, metal 3 (the second revision in the status line):

- **Parity, WebGL vs Metal port, brass only, 3x, 257 k pixels**. Day: p99.9 2 levels; 33 pixels differ by more than 4 (max 20). Night (patina 0.8): p99.9 2, max 4. Studio with eye shift (0.15, −0.1), which exercises the crown's parallax: p99.9 2; 11 pixels > 4 (max 6). Studio, patina 1: p99.9 1, max 5. Every pixel that differs by more than 2 lies on the pointer's antialiased silhouette, as before; on the bezel and the crown the ports agree within 2 levels.
- **Prototype**: the same shot set as metal 2. No console errors. The no-WebGL fallback is unchanged (max 2 levels). Measured on the 3x phone screenshots as before; the crown's swings are counted here as the fewest light/dark swings over 25 % along the radius from the jewel to the foot in any 40° sector (the measurement script; the same count gives metal 2 5–6, against 6–7 in the table below, so compare within a column):

| Case | Bezel p99/p05 Y | Crown p99/p05 Y | Turned face p99/p05 | Bezel px ≥ 250 | Bright-highlight B/R | Brightest face bin vs light | Bezel G > R | Crown swings (min) |
|---|---|---|---|---|---|---|---|---|
| night | 49.9 (38.2) | 22.6 (18.3) | 19.7 | 6.6 % | 0.49 | 132.5° (lamp 132°) | 0 % | 6 |
| dusk | 36.0 (16.8) | 27.1 (14.9) | 12.0 | 5.2 % | 0.76 | 132.5° (lamp 132°) | 0 % | 6 |
| day | 15.9 (12.8) | 11.8 (11.4) | 10.9 | 8.3 % | 0.58 | 352.5° vs 347° | 0 % | 6 |
| studio | 39.6 (30.6) | 31.9 (22.6) | 11.4 | 2.8 % | 0.57 | 137.5° vs 139° | 0 % | 5 |
| studio, patina 0 | 45.8 | 47.7 | 26.3 | 2.4 % | 0.62 | — | 0 % | 6 |
| studio, patina 1 | 32.6 | 14.7 | 4.5 | 0.5 % | 0.58 | — | 1.26 %, in the recesses as before | 4 |

Metal 2's values in brackets. The crisp reflections raise the crown's and the bezel's contrast in every light, most at dusk, where the twilight glow now reflects as a line instead of a broad warm glow on the roll. That also moves dusk's bright-highlight B/R from 0.55 to 0.76, close to C3's 0.80: the bluish twilight is mirrored crisply, as it should be, but if a later change pushes it over, set the bezel's crisp to 0 (the roll gets its broad glow back). Clipping (2.4–8.3 %) and the face's brightest bins (C4) are unchanged. The jewel's median is (125, 38, 38) at night, (112, 37, 42) at dusk, (130, 59, 60) in day and (112, 42, 42) in the studio light. Daylight remains the crown's weakest case (11.8): a pale boss under a bright, even sky. Mirroring the rose's dark points in the near field and the total-reflection ring would help there; it is not done.

Results, metal 2 (after the first revision in the status line):

- **Parity, WebGL vs Metal port, brass only, 3x, 257 k pixels**. Day: p99.9 2 levels; 45 pixels differ by more than 4 (max 20). Night (patina 0.8, verdigris on): p99.9 2, max 4. Studio with eye shift: p99.9 2; 22 pixels > 4 (max 8). Studio, patina 1: p99.9 1, max 5. Every pixel that differs by more than 2 lies on the pointer's antialiased silhouette (0.2–0.99 R), which the CPU harness covers differently; on the bezel and the crown the ports agree within 2 levels.
- **Prototype**: four skies at 390×844 @3x and @2x and at 1280×800, tilt series, 3x and 2x close-ups, patina 0 and 1, and the no-WebGL fallback. No console errors. Measured on the 3x phone screenshots (d = 362 pt, so R = 467 px):

| Case | Bezel p99/p05 Y | Crown p99/p05 Y | Bezel px ≥ 250 | Bright-highlight B/R | Brightest face bin vs light | Bezel G > R | Crown swings per 40° (min) |
|---|---|---|---|---|---|---|---|
| night | 38.2 | 18.3 | 6.5 % | 0.51 | 127–137° (lamp 132°) | 0 % | 7 |
| dusk | 16.8 | 14.9 | 5.2 % | 0.55 | 127–137° (lamp 132°) | 0 % | 7 |
| day | 12.8 | 11.4 | 8.6 % | 0.58 | 342–352° vs 347° | 0 % | 6 |
| studio | 30.6 | 22.6 | 2.4 % | 0.58 | 132–142° vs 139° | 0 % | 6 |
| studio, patina 0 | 40.6 | 29.8 | 2.8 % | 0.63 | — | 0.05 % (wool at the rim) | — |
| studio, patina 1 | 27.6 | 14.2 | 0.3 % | 0.58 | — | 1.25 %, all in the seam, throat foot, rule lines and step foot | — |

The jewel's median over its disc is (125, 39, 39) at night, (112, 38, 43) at dusk, (130, 59, 61) in day and (113, 43, 43) in the studio light, all R > 2G. Its centre (a 0.006 R disc) is (120, 51, 56) at night and (114, 56, 61) in the studio, R > 2G; in day and dusk the centre shows the sky through Snell's window and stays pink (134, 72, 77 and 114, 61, 70), as it was in the first draft.

**C8 was not met as first written** (it is now measured on the turned face, Section 12, where it passes: 26.5 → 4.5 in metal 2, 26.3 → 4.5 in metal 3). From patina 0 to 1 the bezel's p99 falls 34 % (0.840 → 0.557, against 25 % in the first draft), and the turned face alone (outside the lettering band) goes from 26.5 to 4.5. But the whole ring's p05 now sits on the black wax letters and the seam putty, which do not age, so p99/p05 falls only 32 % (40.6 → 27.6), and 26 % on the brass outside the letters and the seam (33.7 → 24.9), where the wiped crest and roll stay bright by design. In the first draft p05 rose with patina because the letters were metal and the recesses filled with pale verdigris. Either measure C8 on the turned face, or let old wax dry to a dusty grey with patina; both are open.

Results, first draft (kept for comparison):

- **Parity, WebGL vs Metal port, brass only, 3x, 257 k pixels.** Day: p99.9 1 level; 40 pixels differ by more than 4 (max 19), all on antialiased silhouettes. Night (patina 0.8): max 4. Studio with eye shift: p99.9 1; 12 pixels > 4 (max 18).
- **Compiles**: WebGL 1 with no extensions, no GL errors. The prototype pass shader of §9.3 (Appendix A + that `main`) was compiled and run for all three passes, with the canvas sizes and centres given there. The MSL port type-checks as C++ through a shim that defines only same-type overloads, as MSL does. It has not yet been compiled by the real Metal compiler: CI will be the first.
- **Measured on the reference renders** (3x, d = 350 pt), used for the thresholds below:

| Case | Bezel p99/p05 Y | Crown p99/p05 Y | Bezel px ≥ 250 | Bright-highlight B/R | Brightest wedge vs light | Letter wall lit/dark |
|---|---|---|---|---|---|---|
| studio flat | 21.2 | 22.8 | 3.0 % | 0.63 | 117–143° vs 129° | 3.6 |
| day | 15.4 | 18.0 | 10.4 % | 0.69 | 337–357° and 167° vs 347° | 3.1 |
| dusk | 22.4 | 20.2 | 4.8 % | 0.74 | 117–143° (lamp 132°) | 1.6 |
| night | 36.9 | 28.3 | 6.0 % | 0.73 | 122–142° (lamp 132°) | 3.4 (lamp) |
| heading 124° | — | — | 2.3 % | 0.61 | 42–62° and 227° vs 51° | 3.2 |
| patina 0 | 24.4 | 19.2 | 10.0 % | all clipped | — | 2.9 |
| patina 1 | 9.0 | 14.7 | 1.7 % | 0.61 | — | 2.0 |
| old painted bezel / cap | 3.7 | 3.4 | — | — | — | — |

The crown shows at least 5 light/dark swings greater than 25 % along every radius, in every light.

## 12. Acceptance criteria (for the critic, from CI screenshots)

Measure on the iPhone 17 Pro screenshots (3x; compass d = 350 pt, so R = 451.5 px). Use the bezel ring 1.0–1.163 R less 2 px at each edge and the crown disc ρ < 0.165 R. Y is relative luminance from linearised sRGB. The SE and Pro Max screenshots are for C7 only.

- **C1, contrast (not plastic).** Bezel luminance p99/p05 ≥ 8 in the day, dusk and night screenshots. Crown ≥ 8. The old painted parts were 3.7 and 3.4; the references are 15–37 and 18–28.
- **C2, true speculars, little clipping.** p99 of the max channel ≥ 245 on both bezel and crown. Bezel pixels with max channel ≥ 250 make up 1–12 %.
- **C3, metal-coloured highlights.** Take the bezel pixels in the top 3 % of luminance with max channel < 250. Their mean B/R must be ≤ 0.80 (references 0.61–0.74). A white plastic highlight is about 1.
- **C4, turned, not brushed.** On the face band 1.05–1.11 R, the brightest 5° azimuth bin lies within ±20° of the key's screen azimuth atan2(L.y, L.x) or its opposite in day. At night it lies within ±20° of 132° (the lamp). There are two opposed wedges, and they follow the light between screenshots, not the phone.
- **C5, the crown is machined and heavy.** Along any radius (in a 40° sector) from the jewel to the foot there are at least 4 light/dark swings of more than 25 %. The jewel's body is red (median over the jewel R > 2G) and at night and in the studio light its centre is too, with a rim of red body round the highlight. The outline is a round foot with one continuous bright chamfer line; the knurl band shows 48 cut teeth whose lit and dark flanks swap across the light's azimuth (not dark slots). The dome mirrors the key, the softbox or the lamp as a sharp-edged shape, not a soft blob. With the phone tilted, the card slides toward the raised edge and the dome slides the other way against the foot. A tight contact shadow hugs the foot and fades on the side facing the key light. The cast shadow is one convex outline (no lobe or notch where the bead's disc meets the skirt's), falls away from the light, crisp in sun, with the bead's end offset about 2.5 times the skirt's. The land's arris is one continuous line, not a chain of beads at the teeth's inner ends.
- **C6, engraving reads as cut.** On the letters' walls, walls on the side away from the light are at least 1.5 times brighter than walls on the side toward it, in day and at night with the lamp. The line is one-sided: no glyph has a light outline all round. At 1x there are no walls (plain black wax). The night screenshot's letters are readable at 1:1.
- **C7, no aliasing.** At 1:1 on 2x and 3x, there is no checkerboard on the rule lines, no moiré on the face at the 45° positions and no shimmer in the `-tour` video. The grooves show only as fine streaks inside the wedges at 3x and are nearly gone at 2x.
- **C8, wear is a readout.** Compare patina 0 with patina 1 at the same pose. On the turned face clear of the letters and the seam (1.045–1.06 R and 1.10–1.128 R), p99/p05 drops by at least half, and the brass darkens toward brown. Wear darkens in every light: the bezel's mean luminance at patina 1 is no higher than at the default patina 0.35 in any of the four skies (night, dusk, day, studio). (The whole ring's p05 sits on the black wax and the seam putty, which do not age, so the whole-ring ratio cannot halve.) Verdigris (G > R) appears only at high patina and only in the bezel's recesses where water stands (the seam at the glass, the throat's foot, and the step's foot with its meniscus, 1.121–1.131 R), as a few granular patches, mostly on the low side. There is none at the default patina 0.35, none in the letters, none on the open face inside 1.121 R (the rule line at 1.118 R included) or on the roll, and none anywhere on the crown. The tarnish reads as wear that follows the turning (long round the ring), not as cloud blotches or a texture overlay.
- **C9, one light.** When the light goes behind the glass (L.z < 0), the key's wedges vanish and only sky, viewer and lamp reflections remain. Nothing on the brass is lit from a direction the pose doesn't hold. A still pose gives a still image (identical frames).
- **C10, preview matches app.** At the same pose and scale, the prototype and the app agree within 10 levels of 255 in the mean colour of each 10° bin of the bezel ring and of the crown's rings. Letter shapes may differ, because the fonts differ.
- **C11, daylight hand tilts stay metal** (measured on the prototype: the app's CI has no hand sweep). Over the 25 held hand tilts of the daylight sweep (pitch 18–58°, roll −24…24°, 2x, the sweep script of Section 11), every pose whose half vector H = normalize(L + V) is more than 10° from the face normal clips (max channel ≥ 250) on at most 12 % of the bezel ring, and the turned face's p99/p05 (the C8 band) is at least 5 there. Coaxial holds are exempt: the sun is mirrored straight back at the eye and the whole ring flashes, as real turned brass does. Grip timing moves a pose by up to 0.4 points between runs, so keep about a point of margin.

## 13. Device checks

Run 48739960583 (commit `3b91c6d`) was the brass's first CI run. It settled D2 and D4; D1 looks right but wasn't measured; D3 needs a phone.

- **D1, colour space. Looks right, not measured.** In run 48739960583's night, dusk and day screenshots the crown and the bezel have the prototype's depth: no lifted mid-tones, dark recesses and the wax still near black. The screenshots and the prototype weren't taken at the same pose, so the 12-level check below hasn't been made. Confirm that SwiftUI composites `half4` from a stitchable function as gamma-encoded sRGB. On the first CI screenshot, the crown's median max channel should be within about 12 levels of the prototype's at the same pose. If the app is visibly paler (mid-tones lifted), SwiftUI is treating the output as linear. In that case return `toneMap(lin·expo)` without `srgbEncode` in `brass::finish`. Change only that, so the GLSL stays the reference.
- **D2, position space of Shape fills. Passed.** In run 48739960583's `-tour` video the needle swings from about 020° to about 210°. The bright facet stays on the side toward the lamp (upper left) and the navy inlay, which belongs to one facet, moves to the other side of the blade, so the shading follows the light, not the shape. `brassFacet` assumes `position` is in the shape's own frame, before `.rotationEffect`. Check it in `-tour`: as the pointer turns under a fixed light, the bright facet must swap sides when the blade crosses the light's azimuth, not stay on one side.
- **D3, cost.** Measure GPU time per frame with the phone moving. If the bezel costs more than 2 ms, evaluate the lacquer only where coat > 0.05; it is already skipped where coat is 0.
- **D4, the Metal compiler. Passed.** Run 48739960583 compiled `Brass.metal` with Xcode 26.3's Metal compiler, with no errors or warnings. The MSL has only been compiled through a C++ shim. Fix whatever the real compiler reports without changing the maths, then re-run C10. CI compiles Metal with `-fmetal-math-mode=fast` (the build log of run 48700865761 shows it for `Materials.metal`), while the C++ stand-in follows IEEE rules. `Brass.metal` guards its divisions and square roots, and its `powr` sits in the unselected lane of a `select` for values near zero, but keep fast math in mind if C10 shows a difference.
- **D5, the layer's filter. Closed, from the SDK.** `brassBezel` reads the engraving 1.5 device pixels either side and needs `layer.sample` to filter bilinearly, so that each tap averages two pixels. The iOS 26.2 SDK's `SwiftUI_Metal.h` settles it: `Layer::sample(float2 p)` takes p in user-space coordinates (points), maps it to the texture, clamps it to the layer's bounds and returns `tex.sample(metal::sampler(metal::filter::linear), p)`, documented as "interpolating linearly between pixel values". So it matches the prototype's `LINEAR` texture and the CPU shim. A tap that falls outside the layer reads its edge texel rather than zero, which changes nothing here: the taps reach 2 px and `maxSampleOffset` is 2 px. The 1:1 lettering crops still count for C7.

**Open from the review of metal 5.** These are not device checks. The review passed C1 to C9 and C11 and failed one check, that wear reads as wear: in sun and lamplight the bezel got lighter with age. Its tested fix is applied in both ports (`AGE_3` and the film's haze, Sections 1.1 and 1.2), C8 now carries its wear-direction check, and the parity check, the prototype's shot set and the C11 sweep were run again with it (Section 11). Two untested ideas are kept for later: mirroring the rose's dark points in the crown's near field (the day crown is still the weakest look), and letting the wax dry dull with age (the white letters in a coaxial hold). Margins to watch: the dusk crown's p99 max channel is exactly 245, C2's floor, and dusk's B/R is 0.74 against C3's 0.80.

**Open: the brass's exposure against the card.** Not a device check, and the same in both ports, so C10 can't see it. Exposure (Section 3.1, row 17) treats cardLight as a scale on linear light, but the card is drawn with `colorMultiply(cardLight)`, which scales its sRGB-encoded colour (about cardLight^2.2 in linear light) and holds cardLight to 1, and `card` (rows 18–20) packs the card as drawn, except that it takes cardLight up to 1.15 where the card holds it to 1. So whenever cardLight isn't 1 the brass is exposed brighter than the card, in linear light by 1.40 at night, 1.57 at dusk, 1.15 in day (cardLight 1.15, held to 1 on the card) and 1.47 in the studio light, in the prototype's four skies, and by up to about 1.8 where the card sits on its 0.62 floor. The card's reflections in the brass are multiplied by the exposure a second time, since `card` is already a displayed value. A consistent packing, `card` = ivory_lin·E_card and exposure = luma(sRGB→linear(min(1, ivory·min(1, cardLight)))) / luma(ivory_lin·E_card), was tried on the prototype and isn't applied: it darkens all the brass by those factors (the jewel's studio median falls from 111 to 90) and fails C2, with the dusk crown's p99 max channel at 241 and the studio crown's at patina 1 at 238, against 245. It's a change to the look that has been judged, with C2 to re-tune, so it waits for a decision on the look. If it is made, change only `BrassLight.swift` and the prototype's packer, with `testCardColourIsLinear` and `testStudioLightLyingFlatIsExposedAtOne`; the shaders stay as they are (D4).

---

## Appendix A: reference GLSL (`brass.glsl`, WebGL 1 / GLSL ES 1.00)

```glsl
// ===== Binnacle turned brass: reference GLSL (WebGL 1 / GLSL ES 1.00) =====
// Units: lengths in R (the glass radius). Device frame: x right, y up, z out of the glass.
// Every value that lights a pixel comes from Lit (the pose), the constants below, and geometry.

#define PI 3.14159265
const vec3 F0_AIR   = vec3(0.910, 0.778, 0.423);   // 70/30 brass (C260), measured n,k (Querry 1985) -> D65, linear Rec.709
const vec3 F0_LIQ   = vec3(0.888, 0.728, 0.329);   // the same metal under the compass liquid, n = 1.40
const vec3 AGE_1    = vec3(0.879, 0.771, 0.662);   // oxide film, F0 relative to bright brass: light / handled  (0.80,0.60,0.28) in air
const vec3 AGE_2    = vec3(0.659, 0.540, 0.473);   // medium                                                    (0.60,0.42,0.20)
const vec3 AGE_3    = vec3(0.280, 0.210, 0.180);   // heavy, in recesses                                        (0.25,0.16,0.08)
const vec3 ALB_TARN = vec3(0.040, 0.025, 0.012);   // tarnish film's own diffuse
const vec3 ALB_VERD = vec3(0.180, 0.420, 0.330);   // verdigris: pale, chalky basic copper chloride, matte dielectric
const vec3 ALB_PUTTY= vec3(0.045, 0.025, 0.016);   // bedding putty at the glass
const vec3 ALB_WAX  = vec3(0.012, 0.011, 0.010);   // black wax in the engraving
const vec3 COAT_TINT= vec3(0.95, 0.88, 0.70);      // aged nitrocellulose lacquer (estimate)
const float COAT_F0 = 0.04;                        // n = 1.5
const float COAT_A  = 0.03;
const vec3 NAVY     = vec3(0.0056, 0.0116, 0.0273); // #111C2E, the wool
const vec3 GARNET   = vec3(0.188, 0.003, 0.0097);   // #780A19
const vec3 LAMP_DIR = vec3(-0.5499, 0.6198, 0.5599);
const vec3 LAMP_COL = vec3(1.0, 0.71, 0.42);
const float LAMP_DIST = 2.4;                       // R, from the centre of the glass seat
const float LAMP_TH = 0.09;                        // lamp's angular radius (rad)
const float N_LIQ = 1.40;
const float SNELL_Z = 0.69985;                     // sqrt(1 - 1/N_LIQ^2): edge of Snell's window
const float VIEW_COS = 0.9285;                     // the viewer's head and shoulders: 21.8 deg round the eye
const float RIM = 1.16279;                         // r / R
const float CARD_Z = -0.05;                        // card plane below the glass seat (Tuning.cardDepth)

struct Lit { vec3 L; vec3 V; vec3 U; vec3 K; vec3 A; float lamp; float soft; float expo; vec3 card; float patina; float seed; float px; };

// ---------- small helpers ----------
float hash11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float hash12(vec2 p) { vec3 p3 = fract(vec3(p.x, p.y, p.x) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 x) {                             // value noise on a unit lattice
  vec2 i = floor(x), f = x - i, u = f * f * (3.0 - 2.0 * f);
  float a = hash12(i), b = hash12(i + vec2(1.0, 0.0)), c = hash12(i + vec2(0.0, 1.0)), d = hash12(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float vnoiseP(vec2 x, float per) {                 // value noise, periodic in y with an integer period per (round a ring)
  vec2 i = floor(x), f = x - i, u = f * f * (3.0 - 2.0 * f);
  float y0 = mod(i.y, per), y1 = mod(i.y + 1.0, per);
  float a = hash12(vec2(i.x, y0)), b = hash12(vec2(i.x + 1.0, y0)), c = hash12(vec2(i.x, y1)), d = hash12(vec2(i.x + 1.0, y1));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
float edge(float x, float w) { w = max(w, 1e-4); return 0.8 * smoothstep(-w, w, x) + 0.2 * smoothstep(-4.0 * w, 4.0 * w, x); }   // edge0 < edge1 always
float band(float x, float a, float b, float w) { return smoothstep(a - w, a + w, x) - smoothstep(b - w, b + w, x); }
vec3 refrIn(vec3 d) { vec2 s = d.xy / N_LIQ; return vec3(s, sqrt(max(1.0 - dot(s, s), 0.0))); }
vec3 ageK(float a) {                                // 0 bright .. 1 heavy tarnish, piecewise linear through the table
  float x = clamp(a, 0.0, 1.0) * 3.0;
  return x < 1.0 ? mix(vec3(1.0), AGE_1, x) : x < 2.0 ? mix(AGE_1, AGE_2, x - 1.0) : mix(AGE_2, AGE_3, x - 2.0);
}

// First-order half-width of the reflected lobe measured along world axis u (spec Section 3.2).
float lobeWidth(vec3 n, vec3 t, vec3 b, vec3 v, vec3 u, float at, float ab) {
  float nv = dot(n, v), nu = dot(n, u);
  float gt = dot(t, v) * nu + nv * dot(t, u), gb = dot(b, v) * nu + nv * dot(b, u);
  return max(2.0 * length(vec2(at * gt, ab * gb)), 0.003);
}

// ---------- the environment: only pose values ----------
vec3 skyGround(vec3 r, Lit k, float wU) {
  float mu = dot(r, k.U), m = max(mu, 0.0);
  float g = mix(0.6 * (3.0 - 2.0 * m), 0.428571 * (1.0 + 2.0 * m), k.soft);   // clear (bright horizon) .. overcast (bright zenith); both integrate to ambient
  vec3 sky = k.A * g;
  vec3 eg = k.A + k.K * max(dot(k.L, k.U), 0.0);                            // light falling on the ground
  vec3 gnd = 0.12 * eg * mix(0.5, 1.0, smoothstep(0.0, 0.5, -mu));          // albedo 0.12, darkest just under the horizon
  return mix(gnd, sky, edge(mu, wU));
}
vec3 skyView(vec3 r, Lit k, float wU, float wV) {                         // the world, with you in it
  vec3 e = skyGround(r, k, wU);
  vec3 viewer = 0.08 * (k.A + 0.25 * k.K);
  return mix(e, viewer, edge(dot(r, k.V) - VIEW_COS, wV));
}
vec3 envAir(vec3 r, Lit k, float wU, float wZ, float wV, vec3 near) {
  return mix(near, skyView(r, k, wU, wV), edge(r.z, wZ));                   // below the instrument's plane: what lies beside the part
}
vec3 envLiquid(vec3 r, Lit k, float wU, float wZ, float wV, vec3 near) {
  float s2 = dot(r.xy, r.xy) * N_LIQ * N_LIQ, s2c = min(s2, 0.9999);
  vec3 ro = vec3(r.xy * (N_LIQ * sqrt(s2c / max(s2, 1e-8))), sqrt(1.0 - s2c));  // out through the glass (Snell)
  float mag = N_LIQ * max(r.z, 0.0) / max(ro.z, 0.05);                     // angles widen toward the window's edge
  float c = 1.0 - ro.z, c5 = c * c * c * c * c;
  vec3 seen = skyView(ro, k, wU * mag, wV * mag) * (0.95 * (1.0 - c5));
  float wT = max(0.05, wZ);                                                // the step is no sharper than the lobe
  vec3 tir = k.card * mix(0.06, 0.8, smoothstep(0.53 - wT, 0.53 + wT, r.z));   // beyond the window, total reflection at the glass:
  vec3 e = mix(tir, seen, edge(r.z - SNELL_Z, wZ));                         // steep rays come back onto the lit card, flat ones the dark wall
  return mix(near, e, edge(r.z, wZ));                                       // below the card's plane: the card
}

// ---------- BRDF ----------
vec3 ggx(vec3 n, vec3 t, vec3 b, vec3 l, vec3 v, float at, float ab, vec3 F0) {   // D*Vis*F*NoL
  float NoL = dot(n, l);
  if (NoL <= 0.0) return vec3(0.0);
  float NoV = max(dot(n, v), 1e-4);
  vec3 h = l + v; float hh = dot(h, h);
  if (hh < 1e-8) return vec3(0.0);
  h *= inversesqrt(hh);
  float a2 = at * ab;
  vec3 d = vec3(ab * dot(t, h), at * dot(b, h), a2 * max(dot(n, h), 0.0));
  float w2 = a2 / dot(d, d);
  float D = a2 * w2 * w2 / PI;
  float lv = NoL * length(vec3(at * dot(t, v), ab * dot(b, v), NoV));
  float ll = NoV * length(vec3(at * dot(t, l), ab * dot(b, l), NoL));
  float c = 1.0 - clamp(dot(v, h), 0.0, 1.0), c2 = c * c;
  return D * (0.5 / (lv + ll)) * (F0 + (1.0 - F0) * (c2 * c2 * c)) * NoL;
}
vec3 envBRDF(vec3 F0, float rough, float NoV) {                            // Karis 2014
  vec4 r = rough * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
  float a004 = min(r.x * r.x, exp2(-9.28 * NoV)) * r.x + r.y;
  vec2 AB = vec2(-1.04, 1.04) * a004 + r.zw;
  return F0 * AB.x + AB.y;
}

vec3 repPoint(vec3 r, vec3 Lc, float sinT) {                         // Karis 2013: the point of a sphere light nearest the reflected ray
  vec3 c2r = dot(Lc, r) * r - Lc; float cl = length(c2r);
  return normalize(Lc + c2r * clamp(sinT / max(cl, 1e-5), 0.0, 1.0));
}
// ---------- one surface point ----------
struct Surf {
  vec3 P;      // position, R (z: height above the glass seat)
  vec3 n;      // shading normal (with grooves, flutes, engraving)
  vec3 n0;     // the lacquer's normal (the profile, without grooves)
  vec3 ne;     // the normal the environment is mirrored in: the shading normal without the engraving's sub-pixel walls
  float crisp; // 1 polished: sphere lights by representative point (Karis 2013); 0 turned: widened alpha
  vec3 t;      // along the grooves (circumferential), orthogonal to n
  vec3 er;     // outward radial direction (for near-field choice)
  float at, ab;// GGX alphas along / across the grooves
  float cav;   // 0 open .. 1 deep recess (occlusion and interreflection)
  float tarn;  // 0..1 tarnish film
  float verd;  // 0..1 verdigris cover
  float coat;  // 0..1 lacquer
  float metal; // 1 brass, 0 a dielectric fill (putty, wax)
  vec3 alb;    // the fill's albedo
};

vec3 shade(Surf s, Lit k, float liquid, vec3 nearIn, vec3 nearOut) {
  vec3 V = liquid > 0.5 ? refrIn(k.V) : k.V;
  vec3 Lk = liquid > 0.5 ? refrIn(k.L) : k.L;
  float vis = smoothstep(-0.05, 0.15, k.L.z);                    // no key light from behind the glass
  vec3 F0 = (liquid > 0.5 ? F0_LIQ : F0_AIR);
  F0 *= ageK(s.tarn);
  float rough = 0.10 * s.tarn * s.tarn * s.tarn * s.tarn;         // a thin film stays specular; only heavy oxide hazes
  float at = min(sqrt(s.at * s.at + rough * rough), 1.0), ab = min(sqrt(s.ab * s.ab + rough * rough), 1.0);   // slopes add in variance
  vec3 n = s.n, t = s.t, b = cross(n, t);
  float NoV = max(dot(n, V), 1e-4);
  vec3 ne = s.ne, te = normalize(t - dot(t, ne) * ne), be = cross(ne, te);
  vec3 r = reflect(-V, ne), rn = reflect(-V, n);
  vec3 near = mix(nearIn, nearOut, smoothstep(-0.3, 0.3, dot(r.xy, s.er.xy)));
  float wU = lobeWidth(ne, te, be, V, k.U, at, ab), wZ = lobeWidth(ne, te, be, V, vec3(0.0, 0.0, 1.0), at, ab), wV = lobeWidth(ne, te, be, V, k.V, at, ab);
  vec3 Le = liquid > 0.5 ? envLiquid(r, k, wU, wZ, wV, near) : envAir(r, k, wU, wZ, wV, near);
  Le *= (1.0 - 0.6 * s.cav) * mix(vec3(1.0), F0, s.cav);           // occlusion; the second bounce is F0 deeper
  vec3 spec = Le * envBRDF(F0, sqrt(sqrt(at * ab)), NoV);
  float sh = 1.0 - 0.5 * s.cav;
  float th = 0.005 + 0.667 * max(k.soft - 0.1, 0.0);             // key's angular radius: a clear sun is a small disc
  float akt = min(at + th / 3.0, 1.0), akb = min(ab + th / 3.0, 1.0);   // crisp 0: alpha widened (Karis eq. 10); 1: the disc by its representative point
  vec3 lk = normalize(mix(Lk, repPoint(rn, Lk, sin(th)), s.crisp));
  spec += PI * k.K * vis * sh * mix(1.0, at * ab / (akt * akb), s.crisp) * ggx(n, t, b, lk, V, mix(akt, at, s.crisp), mix(akb, ab, s.crisp), F0);
  vec3 Lp = LAMP_DIR * LAMP_DIST, ld = Lp - s.P; float dd = dot(ld, ld); ld *= inversesqrt(dd);
  vec3 El = k.lamp * LAMP_COL * (dot(Lp, Lp) / dd);              // inverse square, 1 x lampColor at the centre
  vec3 lm = liquid > 0.5 ? refrIn(ld) : ld;
  float alt = min(at + LAMP_TH / 3.0, 1.0), alb = min(ab + LAMP_TH / 3.0, 1.0);
  vec3 lq = normalize(mix(lm, repPoint(rn, lm, sin(LAMP_TH)), s.crisp));
  spec += PI * El * sh * mix(1.0, at * ab / (alt * alb), s.crisp) * ggx(n, t, b, lq, V, mix(alt, at, s.crisp), mix(alb, ab, s.crisp), F0);
  vec3 Ed = (k.A * (0.5 + 0.5 * n.z) + k.K * vis * max(dot(n, Lk), 0.0) + El * max(dot(n, lm), 0.0)) * (1.0 - 0.6 * s.cav);
  vec3 col = s.metal * (1.0 - s.verd) * spec + Ed * (s.alb + s.metal * s.tarn * ALB_TARN);
  col = mix(col, Ed * ALB_VERD + 0.04 * k.A, s.verd);
  if (s.coat > 0.0) {                                              // lacquer: a clear 4% layer on the profile normal
    vec3 n0 = s.n0, t0 = normalize(s.t - dot(s.t, n0) * n0), b0 = cross(n0, t0);
    float NoV0 = max(dot(n0, V), 1e-4), c = 1.0 - NoV0, c5 = c * c * c * c * c;
    float Fc = COAT_F0 + (1.0 - COAT_F0) * c5;
    vec3 r0 = reflect(-V, n0);
    float w0U = lobeWidth(n0, t0, b0, V, k.U, COAT_A, COAT_A), w0Z = lobeWidth(n0, t0, b0, V, vec3(0.0, 0.0, 1.0), COAT_A, COAT_A), w0V = lobeWidth(n0, t0, b0, V, k.V, COAT_A, COAT_A);
    vec3 near0 = mix(nearIn, nearOut, smoothstep(-0.3, 0.3, dot(r0.xy, s.er.xy)));
    vec3 L0 = liquid > 0.5 ? envLiquid(r0, k, w0U, w0Z, w0V, near0) : envAir(r0, k, w0U, w0Z, w0V, near0);
    vec3 cs = L0 * (1.0 - 0.6 * s.cav) * envBRDF(vec3(COAT_F0), 0.173, NoV0);
    cs += PI * k.K * vis * sh * ggx(n0, t0, b0, Lk, V, min(COAT_A + th / 3.0, 1.0), min(COAT_A + th / 3.0, 1.0), vec3(COAT_F0));
    cs += PI * El * sh * ggx(n0, t0, b0, lm, V, COAT_A + LAMP_TH / 3.0, COAT_A + LAMP_TH / 3.0, vec3(COAT_F0));
    col = col * mix(vec3(1.0), COAT_TINT * (1.0 - Fc) * (1.0 - Fc), s.coat) + s.coat * cs;
  }
  return col;
}

// ---------- tone map and encode ----------
vec3 toneMap(vec3 c) {
  float m = max(max(c.r, c.g), c.b);
  if (m <= 1e-6) return vec3(0.0);
  float mt = m < 0.7 ? m : 0.7 + 0.3 * (1.0 - exp(-(m - 0.7) / 0.3));
  return mix(c * (mt / m), vec3(mt), 0.5 * smoothstep(1.0, 6.0, m));
}
vec3 srgbEncode(vec3 x) {
  x = clamp(x, 0.0, 1.0);
  vec3 hi = 1.055 * pow(x, vec3(1.0 / 2.4)) - 0.055, lo = 12.92 * x;
  return mix(hi, lo, vec3(lessThan(x, vec3(0.0031308))));
}
vec4 finish(vec3 lin, float alpha, Lit k) { return vec4(srgbEncode(toneMap(lin * k.expo)) * alpha, alpha); }

// ---------- the bezel ----------
float bezelH(float rho) {
  float x = clamp(rho, 1.0, RIM);
  float c = 0.8214 * max(x - 1.006, 0.0);                        // throat chamfer, 39.4 deg, facing in
  float f = 0.026 - 0.0658 * (x - 1.040);                        // turned face, falling 3.8 deg outward
  float kk = 0.003, hh = max(kk - abs(c - f), 0.0) / kk;
  float h = min(c, f) - hh * hh * kk * 0.25;                      // rounded inner edge (polynomial smooth-min); the rule lines are in bezel()
  float y = min(x - 1.131, 0.0318);
  float roll = -0.002 + sqrt(max(0.001024 - y * y, 0.0));         // step up 0.010, quarter-round roll r 0.032
  return x < 1.131 ? h : roll;
}

// mask: engraving coverage at this pixel; gx, gy: its gradient per device pixel (device axes, y up)
vec4 bezel(vec2 p, float mask, vec2 grad, Lit k) {
  float d = length(p), px = k.px;
  float alpha = clamp((RIM - d) / px + 0.5, 0.0, 1.0) * clamp((d - 1.0) / px + 0.5, 0.0, 1.0);
  if (alpha <= 0.0) return vec4(0.0);
  vec3 er = vec3(p / max(d, 1e-5), 0.0), et = vec3(-er.y, er.x, 0.0);
  float fp = px * (abs(er.x) + abs(er.y));                       // the pixel's radial footprint
  float hm = bezelH(d - fp), hq = bezelH(d - 0.5 * fp), h0 = bezelH(d), hr = bezelH(d + 0.5 * fp), hp = bezelH(d + fp);
  float s = 0.5 * (hp - hm) / fp;
  float q0 = 2.0 * (hq - hm) / fp - s, q1 = 2.0 * (h0 - hq) / fp - s, q2 = 2.0 * (hr - h0) / fp - s, q3 = 2.0 * (hp - hr) / fp - s;
  float varP = 0.25 * (q0 * q0 + q1 * q1 + q2 * q2 + q3 * q3);
  vec3 n0 = normalize(vec3(-s * er.xy, 1.0));
  vec3 bt = normalize(vec3(er.xy, s));                            // along the profile, outward
  // zones
  float w = fp;
  float zSeam = 1.0 - smoothstep(1.006 - w, 1.006 + w, d);
  float zThroat = band(d, 1.006, 1.034, w), zCrest = band(d, 1.034, 1.042, w), zFace = band(d, 1.042, 1.131, w);
  float zRoll = smoothstep(1.131 - w, 1.131 + w, d);
  // turned grooves on the face: sub-pixel tool marks rendered as a band-limited ripple of the normal
  const float P = 0.0075, AMP = 0.045;
  float u = d / P, gi = floor(u), fu = fp / P;
  float kf = (fu < 1e-3 ? 1.0 : clamp(sin(PI * fu) / (PI * fu), 0.0, 1.0)) * (1.0 - smoothstep(0.3, 0.6, fu));
  float fj = u - gi, jit = mix(hash11(gi + 71.37), hash11(gi + 72.37), fj * fj * (3.0 - 2.0 * fj));   // tool tilt, continuous across grooves
  float gs = AMP * (0.45 + 0.55 * hash11(gi)) * sin(2.0 * PI * fj) + 0.015 * (2.0 * jit - 1.0);
  float varG = zFace * (1.0 - kf * kf) * (0.3 * AMP * AMP + 0.0003);
  vec3 n = normalize(n0 - zFace * kf * gs * bt);
  vec3 nEnv = n;
  // two rule lines, cut V, 45-degree walls: narrower than the slope taps, so they enter only as slope variance and recess
  float rw = max(0.0025, fp), rule = (0.0025 / rw) * (max(1.0 - abs(d - 1.118) / rw, 0.0) + max(1.0 - abs(d - 1.125) / rw, 0.0));   // area kept when widened to a pixel
  varP += 0.5 * rule;
  // engraving: a V-cut, walls at 30 deg at the cut's outer edge (none below about 2x), black wax filling the rest
  float gl = length(grad);
  float wall = zFace * smoothstep(0.04, 0.25, gl) * (1.0 - smoothstep(0.3, 0.55, mask)) * (1.0 - smoothstep(0.0033, 0.0038, px));
  vec2 gd = grad / max(gl, 1e-5);
  n = normalize(n + wall * 0.577 * vec3(gd, 0.0));
  float floorE = zFace * smoothstep(0.3, 0.6, mask);
  vec3 t = normalize(et - dot(et, n) * n);
  // roughness per zone
  float at = zThroat * 0.03 + zCrest * 0.03 + zFace * 0.015 + zRoll * 0.03 + zSeam * 0.5;
  float ab = zThroat * 0.08 + zCrest * 0.06 + zFace * 0.16 + zRoll * 0.06 + zSeam * 0.5;
  at = mix(at, 0.2, wall); ab = mix(ab, 0.2, wall);
  ab = sqrt(ab * ab + 2.0 * (varP + varG));
  // recesses and high points
  float recess = max(max(zSeam, zThroat * (1.0 - smoothstep(1.006, 1.018, d))), max(rule, max(floorE, 0.6 * band(d, 1.127, 1.131, w))));
  recess = max(recess, 0.5 * wall);
  float high = max(zCrest, zRoll * (1.0 - smoothstep(1.131, 1.145, d)));
  float cav = 0.7 * recess;
  // wiping follows the turning: the film's unevenness is long round the ring and short across it (noise periodic in angle)
  float ang = atan(abs(p.y), p.x) * (p.y < 0.0 ? -1.0 : 1.0) / (2.0 * PI) + 0.5;   // atan(p.y, p.x), safe at p.y = -0 (SwiftShader returns 0 there)
  float nz = 0.65 * mix(0.5, vnoiseP(vec2(d * 70.0 + k.seed, ang * 40.0), 40.0), 1.0 - smoothstep(0.2, 0.45, 70.0 * px))
           + 0.35 * mix(0.5, vnoiseP(vec2(d * 160.0 + 3.1 * k.seed, ang * 96.0 + 7.0), 96.0), 1.0 - smoothstep(0.2, 0.45, 160.0 * px));
  float damp = 0.8 + 0.4 * (1.0 - smoothstep(-0.5, 0.5, er.y));  // damp sits low on the metal
  float tarn = clamp(k.patina * ((1.0 - 0.8 * high) * (0.8 + 0.4 * nz) + 0.9 * recess) * damp, 0.0, 1.0);
  // verdigris: granular crusts in a few wet places in the recesses, mostly on the low side, only when old
  float site = smoothstep(0.55, 0.8, damp * vnoise(p * 5.0 + 11.0 + k.seed));
  float grain = vnoise(p * 120.0 + 5.3 * k.seed); grain = mix(0.5, grain, 1.0 - smoothstep(0.25, 0.5, 120.0 * px));   // 4-px clumps at 3x
  // where water stands: the seam, the throat's foot, and the meniscus in the step's corner, about as wide as the step is tall (0.010 R)
  float wet = max(max(zSeam, zThroat * (1.0 - smoothstep(1.006, 1.018, d))), 0.6 * smoothstep(1.121, 1.131, d) * (1.0 - zRoll));
  float verd = smoothstep(0.55, 0.9, k.patina) * max(wet - floorE - wall, 0.0) * site * smoothstep(0.4, 0.7, grain) * (1.0 - 0.5 * zSeam);
  tarn = max(tarn, 0.9 * smoothstep(0.0, 0.3, verd));            // a cuprite-brown margin round each crust
  cav = max(cav, 0.5 * verd);
  Surf sf;
  sf.P = vec3(p, h0); sf.n = n; sf.n0 = n0; sf.ne = nEnv; sf.crisp = 1.0 - zFace; sf.t = t; sf.er = er;
  sf.at = at; sf.ab = ab; sf.cav = cav; sf.tarn = tarn; sf.verd = verd;
  sf.coat = 0.85 * (1.0 - high) * (1.0 - 0.7 * k.patina) * (1.0 - zSeam);
  sf.coat = max(sf.coat, floorE);                                 // the wax's own 4 % gloss, on the profile normal
  sf.metal = 1.0 - max(zSeam, floorE);
  sf.alb = zSeam * ALB_PUTTY + floorE * ALB_WAX;
  vec3 wool = NAVY * (k.A + k.K * max(k.L.z, 0.0) + k.lamp * LAMP_COL * LAMP_DIR.z);
  vec3 bowl = 0.25 * k.card + 0.3 * k.A;
  vec3 c = shade(sf, k, 0.0, bowl, wool);
  return finish(c, alpha, k);
}

// ---------- the crown (immersed, rides on the card) ----------
float crownH(float rho) {
  float x = clamp(rho, 0.0, 0.165);
  float jewel = 0.075762 + sqrt(max(0.00050464 - x * x, 0.0));
  float sink = 0.092991 - (0.027 - x);
  float dome = -0.0267 + sqrt(max(0.015055 - x * x, 0.0));
  float cv = x - 0.099;
  float cove = 0.0539 - sqrt(max(0.00002809 - cv * cv, 0.0));
  float bd = x - 0.114;
  float bead = 0.0515 + sqrt(max(0.0001 - bd * bd, 0.0));
  float skirt = 0.0515 - 0.809 * (x - 0.131);
  return x < 0.020 ? jewel : x < 0.027 ? sink : x < 0.094 ? dome : x < 0.104 ? cove : x < 0.124 ? bead : x < 0.131 ? 0.0515
       : x < 0.155 ? skirt : 0.032084 - (x - 0.155);              // the skirt ends in a polished 45-degree foot chamfer
}
float knurl(float u) { return -(1.0 - abs(2.0 * fract(u + 0.5) - 1.0)); }   // straight knurl: one V per unit, sharp ridges at half-units, flanks of slope +-2

// p: crown-local position (R), card = (knurl phase, tilt x, tilt y) in radians
vec4 crown(vec2 p, vec3 card, Lit k) {
  float px = k.px, dc = length(p);                               // dc: on the card, where the foot stands
  float alpha = clamp((0.165 - dc) / px + 0.5, 0.0, 1.0);         // a round foot
  // contact shadow on the card round the foot: it blocks only the ambient, so the key light fills it on its own side
  vec3 Lr = refrIn(k.L);
  float kd = dot(k.K, vec3(0.2126, 0.7152, 0.0722)) * smoothstep(-0.05, 0.15, k.L.z) * max(Lr.z, 0.0);
  float share = kd / (kd + dot(k.A, vec3(0.2126, 0.7152, 0.0722)) + 1e-3);
  float facing = max(dot(p / max(dc, 1e-5), normalize(Lr.xy + 1e-4)), 0.0);
  float ao = 0.5 * (1.0 - smoothstep(0.165, 0.176, dc)) * (1.0 - 0.75 * share * facing) * (1.0 - alpha);
  if (alpha <= 0.0) return vec4(0.0, 0.0, 0.0, ao);
  // height parallax: the eye's ray meets the crown at q, not over p (two fixed-point steps), by the card's own rule
  // (Pose.cardShift: a point D below the glass shows displaced by D * V.xy / V.z), so a part h above the card shows
  // h * V.xy / V.z less displaced than the card. The outline stays on the card; with the phone tilted the dome slides
  // against the foot and the foot's wall shows on your side.
  vec2 sv = k.V.xy / max(k.V.z, 0.2), q = p;
  for (int i = 0; i < 2; i++) q = p + crownH(length(q)) * sv;
  float d = length(q);
  const float NF = 48.0;
  float th = atan(q.y, q.x), u = (th + card.x) * NF / (2.0 * PI);   // card-frame angle: the card turns clockwise by card.x
  vec3 er = vec3(q / max(d, 1e-5), 0.0), et = vec3(-er.y, er.x, 0.0);
  float fp = px * (abs(er.x) + abs(er.y)), ft = px * (abs(et.x) + abs(et.y));
  float hm = crownH(d - fp), hq = crownH(d - 0.5 * fp), h0 = crownH(d), hr = crownH(d + 0.5 * fp), hp = crownH(d + fp);
  float s = 0.5 * (hp - hm) / fp;                                  // the 2-px box slope; its variance from four half-pixel slopes
  float q0 = 2.0 * (hq - hm) / fp - s, q1 = 2.0 * (h0 - hq) / fp - s, q2 = 2.0 * (hr - h0) / fp - s, q3 = 2.0 * (hp - hr) / fp - s;
  float varB = 0.25 * (q0 * q0 + q1 * q1 + q2 * q2 + q3 * q3);
  // straight knurl in a band of the skirt: tangential slope, box-filtered over the pixel (exact for a constant slope)
  float depth = 0.0055 * band(d, 0.135, 0.155, fp);              // 48 cut teeth, 30-degree flanks, clear of the land's arris
  float kU = NF / (2.0 * PI * max(d, 1e-3)), fw = ft * kU;         // footprint in knurl periods
  float fm = knurl(u - 0.5 * fw), f0 = knurl(u), fpl = knurl(u + 0.5 * fw);
  float fsl = depth * (fpl - fm) / fw * kU;
  float t1 = depth * 2.0 * (f0 - fm) / fw * kU, t2 = depth * 2.0 * (fpl - f0) / fw * kU;
  float varT = 0.25 * (t2 - t1) * (t2 - t1);
  float zWall = smoothstep(0.165, 0.165 + fp, d);                 // the foot's upright wall, seen only from your side
  vec3 nl = normalize(mix(vec3(-s * er.xy, 1.0) - fsl * et, vec3(er.xy, 0.1), zWall));
  vec3 n0l = normalize(mix(vec3(-s * er.xy, 1.0), vec3(er.xy, 0.1), zWall));
  // the card's rock tilts the crown with it
  float ca = cos(card.y), sa = sin(card.y), cb = cos(card.z), sb = sin(card.z);
  vec3 n = vec3(nl.x, ca * nl.y - sa * nl.z, sa * nl.y + ca * nl.z); n = vec3(cb * n.x + sb * n.z, n.y, -sb * n.x + cb * n.z);
  vec3 n0 = vec3(n0l.x, ca * n0l.y - sa * n0l.z, sa * n0l.y + ca * n0l.z); n0 = vec3(cb * n0.x + sb * n0.z, n0.y, -sb * n0.x + cb * n0.z);
  vec3 t = normalize(et - dot(et, n) * n);
  float w = fp;
  float zJewel = 1.0 - smoothstep(0.020 - w, 0.020 + w, d);
  float zSink = band(d, 0.020, 0.027, w), zDome = band(d, 0.027, 0.094, w), zCove = band(d, 0.094, 0.104, w);
  float zBead = band(d, 0.104, 0.124, w), zLand = band(d, 0.124, 0.131, w), zSkirt = band(d, 0.131, 0.135, w);
  float zKnurl = band(d, 0.135, 0.155, w), zFoot = smoothstep(0.155 - w, 0.155 + w, d);
  float at = zSink * 0.03 + zDome * 0.025 + zCove * 0.05 + zBead * 0.03 + zLand * 0.035 + zSkirt * 0.035 + zKnurl * 0.06 + zFoot * 0.03 + zJewel * 0.02;
  float ab = zSink * 0.03 + zDome * 0.025 + zCove * 0.15 + zBead * 0.05 + zLand * 0.25 + zSkirt * 0.25 + zKnurl * 0.12 + zFoot * 0.05 + zJewel * 0.02;
  at = sqrt(at * at + 2.0 * varT); ab = sqrt(ab * ab + 2.0 * varB);
  float valley = zKnurl * 0.3 * f0 * f0;                         // occlusion only at the root of the V
  float recess = max(zCove, max(0.7 * zSink, max(valley, 0.6 * zFoot * smoothstep(0.161, 0.165, d))));
  float cr = cos(card.x), sr = sin(card.x);
  float nz = vnoise(vec2(cr * q.x - sr * q.y, sr * q.x + cr * q.y) * 60.0 + 1.7 * k.seed);   // card frame: fixed to the card
  nz = mix(0.5, nz, 1.0 - smoothstep(0.2, 0.45, 60.0 * px));
  float tarn = clamp(k.patina * (0.6 + 0.25 * nz + 0.3 * recess), 0.0, 1.0);   // under the liquid and never handled: even, mottled
  Surf sf;
  sf.P = vec3(q, CARD_Z + h0); sf.n = n; sf.n0 = n0; sf.ne = n; sf.crisp = 1.0 - zLand - zSkirt; sf.t = t; sf.er = er;
  sf.at = at; sf.ab = ab; sf.cav = 0.75 * recess; sf.tarn = tarn; sf.verd = 0.0;   // sealed in the bowl: no water, no chloride
  sf.coat = 0.0; sf.metal = 1.0; sf.alb = vec3(0.0);
  vec3 c = shade(sf, k, 1.0, 0.3 * k.card, k.card);
  if (zJewel > 0.0) {                                             // garnet: a dielectric mirror over a red body lit from inside
    vec3 V = refrIn(k.V), Lk = refrIn(k.L);
    float NoV = max(dot(n, V), 1e-4);
    vec3 r = reflect(-V, n), b = cross(n, t);
    float wZ = lobeWidth(n, t, b, V, vec3(0.0, 0.0, 1.0), 0.02, 0.02), wU = lobeWidth(n, t, b, V, k.U, 0.02, 0.02), wV = lobeWidth(n, t, b, V, k.V, 0.02, 0.02);
    float vis = smoothstep(-0.05, 0.15, k.L.z);
    vec3 Lp = LAMP_DIR * LAMP_DIST, ld = normalize(Lp - sf.P); vec3 El = k.lamp * LAMP_COL * (dot(Lp, Lp) / dot(Lp - sf.P, Lp - sf.P));
    vec2 away = -normalize(Lk.xy + 1e-4);
    float glow = smoothstep(-0.6, 0.9, dot(q / 0.020, away));
    vec3 Ein = k.A + k.K * vis * max(Lk.z, 0.0) + El * max(refrIn(ld).z, 0.0);
    vec3 cj = GARNET * Ein * (0.35 + 1.1 * glow);
    cj += envLiquid(r, k, wU, wZ, wV, k.card) * envBRDF(vec3(0.077), 0.14, NoV);
    float thk = 0.005 + 0.667 * max(k.soft - 0.1, 0.0);
    cj += PI * k.K * vis * ggx(n, t, b, Lk, V, 0.012 + thk / 3.0, 0.012 + thk / 3.0, vec3(0.077));
    cj += PI * El * ggx(n, t, b, refrIn(ld), V, 0.012 + LAMP_TH / 3.0, 0.012 + LAMP_TH / 3.0, vec3(0.077));
    c = mix(c, cj, zJewel);
  }
  vec4 o = finish(c, alpha, k);
  return o + vec4(0.0, 0.0, 0.0, ao * (1.0 - alpha));
}

// ---------- flat facets: pointer blade, pointer eye ring, lubber mark ----------
// p: device position (R) of this pixel in the compass; nrm: the facet's normal (device);
// ring: (cx, cy, mid, halfWidth) in R, device -- halfWidth 0 for a flat facet; zl: (height above the seat, liquid 0/1)
vec4 facet(vec2 p, vec3 nrm, vec4 ring, vec2 zl, Lit k) {
  vec3 n = normalize(nrm);
  if (ring.w > 0.0) {
    vec2 q = p - ring.xy; float dq = length(q);
    float x = clamp((dq - ring.z) / ring.w, -0.95, 0.95);
    vec2 rq = q / max(dq, 1e-5);
    n = normalize(vec3(rq * (x / sqrt(1.0 - x * x)), 1.0));       // half-round section
  }
  vec3 t0 = abs(n.z) < 0.999 ? normalize(cross(vec3(0.0, 0.0, 1.0), n)) : vec3(1.0, 0.0, 0.0);
  Surf sf;
  sf.P = vec3(p, zl.x); sf.n = n; sf.n0 = n; sf.ne = n; sf.crisp = 0.0; sf.t = t0; sf.er = vec3(normalize(p + 1e-5), 0.0);
  sf.at = 0.05; sf.ab = 0.05; sf.cav = 0.0; sf.tarn = 0.8 * k.patina; sf.verd = 0.0;
  sf.coat = zl.y > 0.5 ? 0.0 : 0.6 * (1.0 - 0.7 * k.patina); sf.metal = 1.0; sf.alb = vec3(0.0);
  vec3 wool = NAVY * (k.A + k.K * max(k.L.z, 0.0) + k.lamp * LAMP_COL * LAMP_DIR.z);
  vec3 c = zl.y > 0.5 ? shade(sf, k, 1.0, k.card, k.card) : shade(sf, k, 0.0, wool, wool);
  return finish(c, 1.0, k);
}
```

## Appendix B: reference Metal (`Binnacle/Design/Brass.metal`)

```metal
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Turned brass for the compass: the bezel, the crown over the pivot, and flat
// facets (the pointer's blade and eye, the lubber mark). A line-for-line port
// of the prototype's GLSL; docs/metal-spec.md is the reference for both.
//
// Lengths are in R, the glass's radius. Vectors are device space (x right,
// y toward the top of the screen, z out of the glass). Every light comes
// from `lit`, a packed copy of the pose (see BrassLight in CompassView).
// Literals carry their f suffix; vector/scalar mixes are written out
// (mix(a, b, float3(t))) so every call resolves to one overload.

namespace brass {

constant float PI = 3.14159265f;
constant float3 F0_AIR    = float3(0.910f, 0.778f, 0.423f);
constant float3 F0_LIQ    = float3(0.888f, 0.728f, 0.329f);
constant float3 AGE_1     = float3(0.879f, 0.771f, 0.662f);
constant float3 AGE_2     = float3(0.659f, 0.540f, 0.473f);
constant float3 AGE_3     = float3(0.280f, 0.210f, 0.180f);
constant float3 ALB_TARN  = float3(0.040f, 0.025f, 0.012f);
constant float3 ALB_VERD  = float3(0.180f, 0.420f, 0.330f);
constant float3 ALB_PUTTY = float3(0.045f, 0.025f, 0.016f);
constant float3 ALB_WAX   = float3(0.012f, 0.011f, 0.010f);
constant float3 COAT_TINT = float3(0.95f, 0.88f, 0.70f);
constant float COAT_F0    = 0.04f;
constant float COAT_A     = 0.03f;
constant float3 NAVY      = float3(0.0056f, 0.0116f, 0.0273f);
constant float3 GARNET    = float3(0.188f, 0.003f, 0.0097f);
constant float3 LAMP_DIR  = float3(-0.5499f, 0.6198f, 0.5599f);
constant float3 LAMP_COL  = float3(1.0f, 0.71f, 0.42f);
constant float LAMP_DIST  = 2.4f;
constant float LAMP_TH    = 0.09f;
constant float N_LIQ      = 1.40f;
constant float SNELL_Z    = 0.69985f;
constant float VIEW_COS   = 0.9285f;
constant float RIM        = 1.16279f;
constant float CARD_Z     = -0.05f;

struct Lit { float3 L, V, U, K, A; float lamp, soft, expo; float3 card; float patina, seed, px; };

inline Lit unpack(device const float *v) {
    Lit k;
    k.L = normalize(float3(v[0], v[1], v[2]));
    k.V = normalize(float3(v[3], v[4], v[5]));
    k.U = normalize(float3(v[6], v[7], v[8]));
    k.K = float3(v[9], v[10], v[11]);
    k.A = float3(v[12], v[13], v[14]);
    k.lamp = v[15]; k.soft = saturate(v[16]); k.expo = v[17];
    k.card = float3(v[18], v[19], v[20]);
    k.patina = v[21]; k.seed = v[22]; k.px = v[23];
    return k;
}

// ---------- small helpers ----------
inline float hash11(float p) { p = fract(p * 0.1031f); p *= p + 33.33f; p *= p + p; return fract(p); }
inline float hash12(float2 p) { float3 p3 = fract(float3(p.x, p.y, p.x) * 0.1031f); p3 += dot(p3, p3.yzx + 33.33f); return fract((p3.x + p3.y) * p3.z); }
inline float vnoise(float2 x) {
    float2 i = floor(x), f = x - i, u = f * f * (3.0f - 2.0f * f);
    float a = hash12(i), b = hash12(i + float2(1.0f, 0.0f)), c = hash12(i + float2(0.0f, 1.0f)), d = hash12(i + float2(1.0f, 1.0f));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
inline float vnoiseP(float2 x, float per) {                       // value noise, periodic in y with an integer period per (round a ring)
    float2 i = floor(x), f = x - i, u = f * f * (3.0f - 2.0f * f);
    float y0 = i.y - per * floor(i.y / per), y1 = (i.y + 1.0f) - per * floor((i.y + 1.0f) / per);   // GLSL's mod, not fmod
    float a = hash12(float2(i.x, y0)), b = hash12(float2(i.x + 1.0f, y0)), c = hash12(float2(i.x, y1)), d = hash12(float2(i.x + 1.0f, y1));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
inline float edge(float x, float w) { w = max(w, 1e-4f); return 0.8f * smoothstep(-w, w, x) + 0.2f * smoothstep(-4.0f * w, 4.0f * w, x); }   // edge0 < edge1 always
inline float band(float x, float a, float b, float w) { return smoothstep(a - w, a + w, x) - smoothstep(b - w, b + w, x); }
inline float3 refrIn(float3 d) { float2 s = d.xy / N_LIQ; return float3(s, sqrt(max(1.0f - dot(s, s), 0.0f))); }
inline float3 mix3(float3 a, float3 b, float t) { return mix(a, b, float3(t)); }
inline float3 ageK(float a) {
    float x = saturate(a) * 3.0f;
    return x < 1.0f ? mix3(float3(1.0f), AGE_1, x) : x < 2.0f ? mix3(AGE_1, AGE_2, x - 1.0f) : mix3(AGE_2, AGE_3, x - 2.0f);
}

inline float lobeWidth(float3 n, float3 t, float3 b, float3 v, float3 u, float at, float ab) {
    float nv = dot(n, v), nu = dot(n, u);
    float gt = dot(t, v) * nu + nv * dot(t, u), gb = dot(b, v) * nu + nv * dot(b, u);
    return max(2.0f * length(float2(at * gt, ab * gb)), 0.003f);
}

// ---------- the environment: only pose values ----------
inline float3 skyGround(float3 r, Lit k, float wU) {
    float mu = dot(r, k.U), m = max(mu, 0.0f);
    float g = mix(0.6f * (3.0f - 2.0f * m), 0.428571f * (1.0f + 2.0f * m), k.soft);
    float3 sky = k.A * g;
    float3 eg = k.A + k.K * max(dot(k.L, k.U), 0.0f);
    float3 gnd = 0.12f * eg * mix(0.5f, 1.0f, smoothstep(0.0f, 0.5f, -mu));
    return mix3(gnd, sky, edge(mu, wU));
}
inline float3 skyView(float3 r, Lit k, float wU, float wV) {
    float3 e = skyGround(r, k, wU);
    float3 viewer = 0.08f * (k.A + 0.25f * k.K);
    return mix3(e, viewer, edge(dot(r, k.V) - VIEW_COS, wV));
}
inline float3 envAir(float3 r, Lit k, float wU, float wZ, float wV, float3 near) {
    return mix3(near, skyView(r, k, wU, wV), edge(r.z, wZ));
}
inline float3 envLiquid(float3 r, Lit k, float wU, float wZ, float wV, float3 near) {
    float s2 = dot(r.xy, r.xy) * N_LIQ * N_LIQ, s2c = min(s2, 0.9999f);
    float3 ro = float3(r.xy * (N_LIQ * sqrt(s2c / max(s2, 1e-8f))), sqrt(1.0f - s2c));
    float mag = N_LIQ * max(r.z, 0.0f) / max(ro.z, 0.05f);
    float c = 1.0f - ro.z, c5 = c * c * c * c * c;
    float3 seen = skyView(ro, k, wU * mag, wV * mag) * (0.95f * (1.0f - c5));
    float wT = max(0.05f, wZ);                                    // the step is no sharper than the lobe
    float3 tir = k.card * mix(0.06f, 0.8f, smoothstep(0.53f - wT, 0.53f + wT, r.z));   // total reflection: steep rays see the lit card, flat ones the wall
    float3 e = mix3(tir, seen, edge(r.z - SNELL_Z, wZ));
    return mix3(near, e, edge(r.z, wZ));
}

// ---------- BRDF (float throughout: a2*a2 underflows half) ----------
inline float3 ggx(float3 n, float3 t, float3 b, float3 l, float3 v, float at, float ab, float3 F0) {
    float NoL = dot(n, l);
    if (NoL <= 0.0f) return float3(0.0f);
    float NoV = max(dot(n, v), 1e-4f);
    float3 h = l + v; float hh = dot(h, h);
    if (hh < 1e-8f) return float3(0.0f);
    h *= rsqrt(hh);
    float a2 = at * ab;
    float3 d = float3(ab * dot(t, h), at * dot(b, h), a2 * max(dot(n, h), 0.0f));
    float w2 = a2 / dot(d, d);
    float D = a2 * w2 * w2 / PI;
    float lv = NoL * length(float3(at * dot(t, v), ab * dot(b, v), NoV));
    float ll = NoV * length(float3(at * dot(t, l), ab * dot(b, l), NoL));
    float c = 1.0f - saturate(dot(v, h)), c2 = c * c;
    return D * (0.5f / (lv + ll)) * (F0 + (1.0f - F0) * (c2 * c2 * c)) * NoL;
}
inline float3 envBRDF(float3 F0, float rough, float NoV) {
    float4 r = rough * float4(-1.0f, -0.0275f, -0.572f, 0.022f) + float4(1.0f, 0.0425f, 1.04f, -0.04f);
    float a004 = min(r.x * r.x, exp2(-9.28f * NoV)) * r.x + r.y;
    float2 AB = float2(-1.04f, 1.04f) * a004 + r.zw;
    return F0 * AB.x + AB.y;
}

inline float3 repPoint(float3 r, float3 Lc, float sinT) {        // Karis 2013: the point of a sphere light nearest the reflected ray
    float3 c2r = dot(Lc, r) * r - Lc; float cl = length(c2r);
    return normalize(Lc + c2r * saturate(sinT / max(cl, 1e-5f)));
}

struct Surf {
    float3 P, n, n0;
    float3 ne;       // the normal the environment is mirrored in: n without the engraving's sub-pixel walls
    float crisp;     // 1 polished: sphere lights by representative point; 0 turned: widened alpha
    float3 t, er;
    float at, ab, cav, tarn, verd, coat, metal;
    float3 alb;
};

inline float3 shade(Surf s, Lit k, float liquid, float3 nearIn, float3 nearOut) {
    float3 V = liquid > 0.5f ? refrIn(k.V) : k.V;
    float3 Lk = liquid > 0.5f ? refrIn(k.L) : k.L;
    float vis = smoothstep(-0.05f, 0.15f, k.L.z);
    float3 F0 = liquid > 0.5f ? F0_LIQ : F0_AIR;
    F0 *= ageK(s.tarn);
    float rough = 0.10f * s.tarn * s.tarn * s.tarn * s.tarn;      // a thin film stays specular; only heavy oxide hazes
    float at = min(sqrt(s.at * s.at + rough * rough), 1.0f), ab = min(sqrt(s.ab * s.ab + rough * rough), 1.0f);   // slopes add in variance
    float3 n = s.n, t = s.t, b = cross(n, t);
    float NoV = max(dot(n, V), 1e-4f);
    float3 ne = s.ne, te = normalize(t - dot(t, ne) * ne), be = cross(ne, te);
    float3 r = reflect(-V, ne), rn = reflect(-V, n);
    float3 near = mix3(nearIn, nearOut, smoothstep(-0.3f, 0.3f, dot(r.xy, s.er.xy)));
    float wU = lobeWidth(ne, te, be, V, k.U, at, ab), wZ = lobeWidth(ne, te, be, V, float3(0.0f, 0.0f, 1.0f), at, ab), wV = lobeWidth(ne, te, be, V, k.V, at, ab);
    float3 Le = liquid > 0.5f ? envLiquid(r, k, wU, wZ, wV, near) : envAir(r, k, wU, wZ, wV, near);
    Le *= (1.0f - 0.6f * s.cav) * mix(float3(1.0f), F0, float3(s.cav));
    float3 spec = Le * envBRDF(F0, sqrt(sqrt(at * ab)), NoV);
    float sh = 1.0f - 0.5f * s.cav;
    float th = 0.005f + 0.667f * max(k.soft - 0.1f, 0.0f);       // key's angular radius: a clear sun is a small disc
    float akt = min(at + th / 3.0f, 1.0f), akb = min(ab + th / 3.0f, 1.0f);   // crisp 0: alpha widened (Karis eq. 10); 1: the disc by its representative point
    float3 lk = normalize(mix3(Lk, repPoint(rn, Lk, sin(th)), s.crisp));
    spec += PI * k.K * vis * sh * mix(1.0f, at * ab / (akt * akb), s.crisp) * ggx(n, t, b, lk, V, mix(akt, at, s.crisp), mix(akb, ab, s.crisp), F0);
    float3 Lp = LAMP_DIR * LAMP_DIST, ld = Lp - s.P; float dd = dot(ld, ld); ld *= rsqrt(dd);
    float3 El = k.lamp * LAMP_COL * (dot(Lp, Lp) / dd);
    float3 lm = liquid > 0.5f ? refrIn(ld) : ld;
    float alt = min(at + LAMP_TH / 3.0f, 1.0f), alb = min(ab + LAMP_TH / 3.0f, 1.0f);
    float3 lq = normalize(mix3(lm, repPoint(rn, lm, sin(LAMP_TH)), s.crisp));
    spec += PI * El * sh * mix(1.0f, at * ab / (alt * alb), s.crisp) * ggx(n, t, b, lq, V, mix(alt, at, s.crisp), mix(alb, ab, s.crisp), F0);
    float3 Ed = (k.A * (0.5f + 0.5f * n.z) + k.K * vis * max(dot(n, Lk), 0.0f) + El * max(dot(n, lm), 0.0f)) * (1.0f - 0.6f * s.cav);
    float3 col = s.metal * (1.0f - s.verd) * spec + Ed * (s.alb + s.metal * s.tarn * ALB_TARN);
    col = mix3(col, Ed * ALB_VERD + 0.04f * k.A, s.verd);
    if (s.coat > 0.0f) {
        float3 n0 = s.n0, t0 = normalize(s.t - dot(s.t, n0) * n0), b0 = cross(n0, t0);
        float NoV0 = max(dot(n0, V), 1e-4f), c = 1.0f - NoV0, c5 = c * c * c * c * c;
        float Fc = COAT_F0 + (1.0f - COAT_F0) * c5;
        float3 r0 = reflect(-V, n0);
        float w0U = lobeWidth(n0, t0, b0, V, k.U, COAT_A, COAT_A), w0Z = lobeWidth(n0, t0, b0, V, float3(0.0f, 0.0f, 1.0f), COAT_A, COAT_A), w0V = lobeWidth(n0, t0, b0, V, k.V, COAT_A, COAT_A);
        float3 near0 = mix3(nearIn, nearOut, smoothstep(-0.3f, 0.3f, dot(r0.xy, s.er.xy)));
        float3 L0 = liquid > 0.5f ? envLiquid(r0, k, w0U, w0Z, w0V, near0) : envAir(r0, k, w0U, w0Z, w0V, near0);
        float3 cs = L0 * (1.0f - 0.6f * s.cav) * envBRDF(float3(COAT_F0), 0.173f, NoV0);
        cs += PI * k.K * vis * sh * ggx(n0, t0, b0, Lk, V, min(COAT_A + th / 3.0f, 1.0f), min(COAT_A + th / 3.0f, 1.0f), float3(COAT_F0));
        cs += PI * El * sh * ggx(n0, t0, b0, lm, V, COAT_A + LAMP_TH / 3.0f, COAT_A + LAMP_TH / 3.0f, float3(COAT_F0));
        col = col * mix(float3(1.0f), COAT_TINT * (1.0f - Fc) * (1.0f - Fc), float3(s.coat)) + s.coat * cs;
    }
    return col;
}

inline float3 toneMap(float3 c) {
    float m = max(max(c.r, c.g), c.b);
    if (m <= 1e-6f) return float3(0.0f);
    float mt = m < 0.7f ? m : 0.7f + 0.3f * (1.0f - exp(-(m - 0.7f) / 0.3f));
    return mix3(c * (mt / m), float3(mt), 0.5f * smoothstep(1.0f, 6.0f, m));
}
inline float3 srgbEncode(float3 x) {
    x = saturate(x);
    return select(1.055f * powr(x, float3(1.0f / 2.4f)) - 0.055f, 12.92f * x, x < float3(0.0031308f));
}
inline half4 finish(float3 lin, float alpha, Lit k) {
    return half4(half3(srgbEncode(toneMap(lin * k.expo)) * alpha), half(alpha));
}

// ---------- the bezel ----------
inline float bezelH(float rho) {
    float x = clamp(rho, 1.0f, RIM);
    float c = 0.8214f * max(x - 1.006f, 0.0f);
    float f = 0.026f - 0.0658f * (x - 1.040f);
    float kk = 0.003f, hh = max(kk - abs(c - f), 0.0f) / kk;
    float h = min(c, f) - hh * hh * kk * 0.25f;
    float y = min(x - 1.131f, 0.0318f);
    float roll = -0.002f + sqrt(max(0.001024f - y * y, 0.0f));
    return x < 1.131f ? h : roll;
}

inline half4 bezel(float2 p, float mask, float2 grad, Lit k) {
    float d = length(p), px = k.px;
    float alpha = saturate((RIM - d) / px + 0.5f) * saturate((d - 1.0f) / px + 0.5f);
    if (alpha <= 0.0f) return half4(0.0f);
    float3 er = float3(p / max(d, 1e-5f), 0.0f), et = float3(-er.y, er.x, 0.0f);
    float fp = px * (abs(er.x) + abs(er.y));
    float hm = bezelH(d - fp), hq = bezelH(d - 0.5f * fp), h0 = bezelH(d), hr = bezelH(d + 0.5f * fp), hp = bezelH(d + fp);
    float s = 0.5f * (hp - hm) / fp;                               // the 2-px box slope; its variance from four half-pixel slopes
    float q0 = 2.0f * (hq - hm) / fp - s, q1 = 2.0f * (h0 - hq) / fp - s, q2 = 2.0f * (hr - h0) / fp - s, q3 = 2.0f * (hp - hr) / fp - s;
    float varP = 0.25f * (q0 * q0 + q1 * q1 + q2 * q2 + q3 * q3);
    float3 n0 = normalize(float3(-s * er.xy, 1.0f));
    float3 bt = normalize(float3(er.xy, s));
    float w = fp;
    float zSeam = 1.0f - smoothstep(1.006f - w, 1.006f + w, d);
    float zThroat = band(d, 1.006f, 1.034f, w), zCrest = band(d, 1.034f, 1.042f, w), zFace = band(d, 1.042f, 1.131f, w);
    float zRoll = smoothstep(1.131f - w, 1.131f + w, d);
    const float P = 0.0075f, AMP = 0.045f;
    float u = d / P, gi = floor(u), fu = fp / P;
    float kf = (fu < 1e-3f ? 1.0f : saturate(sin(PI * fu) / (PI * fu))) * (1.0f - smoothstep(0.3f, 0.6f, fu));
    float fj = u - gi, jit = mix(hash11(gi + 71.37f), hash11(gi + 72.37f), fj * fj * (3.0f - 2.0f * fj));   // tool tilt, continuous across grooves
    float gs = AMP * (0.45f + 0.55f * hash11(gi)) * sin(2.0f * PI * fj) + 0.015f * (2.0f * jit - 1.0f);
    float varG = zFace * (1.0f - kf * kf) * (0.3f * AMP * AMP + 0.0003f);
    float3 n = normalize(n0 - zFace * kf * gs * bt);
    float3 nEnv = n;                                              // the environment is mirrored without the letters' walls
    float rw = max(0.0025f, fp), rule = (0.0025f / rw) * (max(1.0f - abs(d - 1.118f) / rw, 0.0f) + max(1.0f - abs(d - 1.125f) / rw, 0.0f));   // area kept when widened to a pixel
    varP += 0.5f * rule;                                          // the rule lines' 45-degree walls, as slope variance only
    float gl = length(grad);
    float wall = zFace * smoothstep(0.04f, 0.25f, gl) * (1.0f - smoothstep(0.3f, 0.55f, mask)) * (1.0f - smoothstep(0.0033f, 0.0038f, px));
    float2 gd = grad / max(gl, 1e-5f);
    n = normalize(n + wall * 0.577f * float3(gd, 0.0f));
    float floorE = zFace * smoothstep(0.3f, 0.6f, mask);
    float3 t = normalize(et - dot(et, n) * n);
    float at = zThroat * 0.03f + zCrest * 0.03f + zFace * 0.015f + zRoll * 0.03f + zSeam * 0.5f;
    float ab = zThroat * 0.08f + zCrest * 0.06f + zFace * 0.16f + zRoll * 0.06f + zSeam * 0.5f;
    at = mix(at, 0.2f, wall); ab = mix(ab, 0.2f, wall);
    ab = sqrt(ab * ab + 2.0f * (varP + varG));
    float recess = max(max(zSeam, zThroat * (1.0f - smoothstep(1.006f, 1.018f, d))), max(rule, max(floorE, 0.6f * band(d, 1.127f, 1.131f, w))));
    recess = max(recess, 0.5f * wall);
    float high = max(zCrest, zRoll * (1.0f - smoothstep(1.131f, 1.145f, d)));
    float cav = 0.7f * recess;
    // wiping follows the turning: the film's unevenness is long round the ring and short across it (noise periodic in angle)
    float ang = atan2(abs(p.y), p.x) * (p.y < 0.0f ? -1.0f : 1.0f) / (2.0f * PI) + 0.5f;   // atan2(p.y, p.x), safe at p.y = -0
    float nz = 0.65f * mix(0.5f, vnoiseP(float2(d * 70.0f + k.seed, ang * 40.0f), 40.0f), 1.0f - smoothstep(0.2f, 0.45f, 70.0f * px))
             + 0.35f * mix(0.5f, vnoiseP(float2(d * 160.0f + 3.1f * k.seed, ang * 96.0f + 7.0f), 96.0f), 1.0f - smoothstep(0.2f, 0.45f, 160.0f * px));
    float damp = 0.8f + 0.4f * (1.0f - smoothstep(-0.5f, 0.5f, er.y));
    float tarn = saturate(k.patina * ((1.0f - 0.8f * high) * (0.8f + 0.4f * nz) + 0.9f * recess) * damp);
    float site = smoothstep(0.55f, 0.8f, damp * vnoise(p * 5.0f + 11.0f + k.seed));   // a few wet places, mostly low
    float grain = vnoise(p * 120.0f + 5.3f * k.seed); grain = mix(0.5f, grain, 1.0f - smoothstep(0.25f, 0.5f, 120.0f * px));   // 4-px clumps at 3x
    // where water stands: the seam, the throat's foot, and the meniscus in the step's corner, about as wide as the step is tall (0.010 R)
    float wet = max(max(zSeam, zThroat * (1.0f - smoothstep(1.006f, 1.018f, d))), 0.6f * smoothstep(1.121f, 1.131f, d) * (1.0f - zRoll));
    float verd = smoothstep(0.55f, 0.9f, k.patina) * max(wet - floorE - wall, 0.0f) * site * smoothstep(0.4f, 0.7f, grain) * (1.0f - 0.5f * zSeam);
    tarn = max(tarn, 0.9f * smoothstep(0.0f, 0.3f, verd));      // a cuprite-brown margin round each crust
    cav = max(cav, 0.5f * verd);
    Surf sf;
    sf.P = float3(p, h0); sf.n = n; sf.n0 = n0; sf.ne = nEnv; sf.crisp = 1.0f - zFace; sf.t = t; sf.er = er;
    sf.at = at; sf.ab = ab; sf.cav = cav; sf.tarn = tarn; sf.verd = verd;
    sf.coat = 0.85f * (1.0f - high) * (1.0f - 0.7f * k.patina) * (1.0f - zSeam);
    sf.coat = max(sf.coat, floorE);                              // the wax's own 4 % gloss
    sf.metal = 1.0f - max(zSeam, floorE);
    sf.alb = zSeam * ALB_PUTTY + floorE * ALB_WAX;
    float3 wool = NAVY * (k.A + k.K * max(k.L.z, 0.0f) + k.lamp * LAMP_COL * LAMP_DIR.z);
    float3 bowl = 0.25f * k.card + 0.3f * k.A;
    float3 c = shade(sf, k, 0.0f, bowl, wool);
    return finish(c, alpha, k);
}

// ---------- the crown ----------
inline float crownH(float rho) {
    float x = clamp(rho, 0.0f, 0.165f);
    float jewel = 0.075762f + sqrt(max(0.00050464f - x * x, 0.0f));
    float sink = 0.092991f - (0.027f - x);
    float dome = -0.0267f + sqrt(max(0.015055f - x * x, 0.0f));
    float cv = x - 0.099f;
    float cove = 0.0539f - sqrt(max(0.00002809f - cv * cv, 0.0f));
    float bd = x - 0.114f;
    float bead = 0.0515f + sqrt(max(0.0001f - bd * bd, 0.0f));
    float skirt = 0.0515f - 0.809f * (x - 0.131f);
    return x < 0.020f ? jewel : x < 0.027f ? sink : x < 0.094f ? dome : x < 0.104f ? cove : x < 0.124f ? bead : x < 0.131f ? 0.0515f
         : x < 0.155f ? skirt : 0.032084f - (x - 0.155f);        // the skirt ends in a polished 45-degree foot chamfer
}
inline float knurl(float u) { return -(1.0f - abs(2.0f * fract(u + 0.5f) - 1.0f)); }   // straight knurl: sharp ridges at half-units, slope +-2

inline half4 crown(float2 p, float3 card, Lit k) {
    float px = k.px, dc = length(p);                               // dc: on the card, where the foot stands
    float alpha = saturate((0.165f - dc) / px + 0.5f);             // a round foot
    float3 Lr = refrIn(k.L);                                       // contact shadow: blocks only the ambient
    float kd = dot(k.K, float3(0.2126f, 0.7152f, 0.0722f)) * smoothstep(-0.05f, 0.15f, k.L.z) * max(Lr.z, 0.0f);
    float share = kd / (kd + dot(k.A, float3(0.2126f, 0.7152f, 0.0722f)) + 1e-3f);
    float facing = max(dot(p / max(dc, 1e-5f), normalize(Lr.xy + 1e-4f)), 0.0f);
    float ao = 0.5f * (1.0f - smoothstep(0.165f, 0.176f, dc)) * (1.0f - 0.75f * share * facing) * (1.0f - alpha);
    if (alpha <= 0.0f) return half4(0.0f, 0.0f, 0.0f, half(ao));
    // height parallax: the eye's ray meets the crown at q, not over p (two fixed-point steps), by the card's own rule
    // (Pose.cardShift: a point D below the glass shows displaced by D * V.xy / V.z)
    float2 sv = k.V.xy / max(k.V.z, 0.2f), q = p;
    for (int i = 0; i < 2; i++) q = p + crownH(length(q)) * sv;
    float d = length(q);
    const float NF = 48.0f;
    float th = atan2(q.y, q.x), u = (th + card.x) * NF / (2.0f * PI);   // card-frame angle: the card turns clockwise by card.x
    float3 er = float3(q / max(d, 1e-5f), 0.0f), et = float3(-er.y, er.x, 0.0f);
    float fp = px * (abs(er.x) + abs(er.y)), ft = px * (abs(et.x) + abs(et.y));
    float hm = crownH(d - fp), hq = crownH(d - 0.5f * fp), h0 = crownH(d), hr = crownH(d + 0.5f * fp), hp = crownH(d + fp);
    float s = 0.5f * (hp - hm) / fp;                               // the 2-px box slope; its variance from four half-pixel slopes
    float q0 = 2.0f * (hq - hm) / fp - s, q1 = 2.0f * (h0 - hq) / fp - s, q2 = 2.0f * (hr - h0) / fp - s, q3 = 2.0f * (hp - hr) / fp - s;
    float varB = 0.25f * (q0 * q0 + q1 * q1 + q2 * q2 + q3 * q3);
    float depth = 0.0055f * band(d, 0.135f, 0.155f, fp);           // 48 cut teeth, 30-degree flanks, clear of the land's arris
    float kU = NF / (2.0f * PI * max(d, 1e-3f)), fw = ft * kU;
    float fm = knurl(u - 0.5f * fw), f0 = knurl(u), fpl = knurl(u + 0.5f * fw);
    float fsl = depth * (fpl - fm) / fw * kU;
    float t1 = depth * 2.0f * (f0 - fm) / fw * kU, t2 = depth * 2.0f * (fpl - f0) / fw * kU;
    float varT = 0.25f * (t2 - t1) * (t2 - t1);
    float zWall = smoothstep(0.165f, 0.165f + fp, d);              // the foot's upright wall, seen only from your side
    float3 nl = normalize(mix3(float3(-s * er.xy, 1.0f) - fsl * et, float3(er.xy, 0.1f), zWall));
    float3 n0l = normalize(mix3(float3(-s * er.xy, 1.0f), float3(er.xy, 0.1f), zWall));
    float ca = cos(card.y), sa = sin(card.y), cb = cos(card.z), sb = sin(card.z);
    float3 n = float3(nl.x, ca * nl.y - sa * nl.z, sa * nl.y + ca * nl.z); n = float3(cb * n.x + sb * n.z, n.y, -sb * n.x + cb * n.z);
    float3 n0 = float3(n0l.x, ca * n0l.y - sa * n0l.z, sa * n0l.y + ca * n0l.z); n0 = float3(cb * n0.x + sb * n0.z, n0.y, -sb * n0.x + cb * n0.z);
    float3 t = normalize(et - dot(et, n) * n);
    float w = fp;
    float zJewel = 1.0f - smoothstep(0.020f - w, 0.020f + w, d);
    float zSink = band(d, 0.020f, 0.027f, w), zDome = band(d, 0.027f, 0.094f, w), zCove = band(d, 0.094f, 0.104f, w);
    float zBead = band(d, 0.104f, 0.124f, w), zLand = band(d, 0.124f, 0.131f, w), zSkirt = band(d, 0.131f, 0.135f, w);
    float zKnurl = band(d, 0.135f, 0.155f, w), zFoot = smoothstep(0.155f - w, 0.155f + w, d);
    float at = zSink * 0.03f + zDome * 0.025f + zCove * 0.05f + zBead * 0.03f + zLand * 0.035f + zSkirt * 0.035f + zKnurl * 0.06f + zFoot * 0.03f + zJewel * 0.02f;
    float ab = zSink * 0.03f + zDome * 0.025f + zCove * 0.15f + zBead * 0.05f + zLand * 0.25f + zSkirt * 0.25f + zKnurl * 0.12f + zFoot * 0.05f + zJewel * 0.02f;
    at = sqrt(at * at + 2.0f * varT); ab = sqrt(ab * ab + 2.0f * varB);
    float valley = zKnurl * 0.3f * f0 * f0;                       // occlusion only at the root of the V
    float recess = max(zCove, max(0.7f * zSink, max(valley, 0.6f * zFoot * smoothstep(0.161f, 0.165f, d))));
    float cr = cos(card.x), sr = sin(card.x);
    float nz = vnoise(float2(cr * q.x - sr * q.y, sr * q.x + cr * q.y) * 60.0f + 1.7f * k.seed);   // card frame: fixed to the card
    nz = mix(0.5f, nz, 1.0f - smoothstep(0.2f, 0.45f, 60.0f * px));
    float tarn = saturate(k.patina * (0.6f + 0.25f * nz + 0.3f * recess));   // immersed, never handled: even and mottled
    Surf sf;
    sf.P = float3(q, CARD_Z + h0); sf.n = n; sf.n0 = n0; sf.ne = n; sf.crisp = 1.0f - zLand - zSkirt; sf.t = t; sf.er = er;
    sf.at = at; sf.ab = ab; sf.cav = 0.75f * recess; sf.tarn = tarn; sf.verd = 0.0f;   // sealed in the bowl: no verdigris
    sf.coat = 0.0f; sf.metal = 1.0f; sf.alb = float3(0.0f);
    float3 c = shade(sf, k, 1.0f, 0.3f * k.card, k.card);
    if (zJewel > 0.0f) {
        float3 V = refrIn(k.V), Lk = refrIn(k.L);
        float NoV = max(dot(n, V), 1e-4f);
        float3 r = reflect(-V, n), b = cross(n, t);
        float wZ = lobeWidth(n, t, b, V, float3(0.0f, 0.0f, 1.0f), 0.02f, 0.02f), wU = lobeWidth(n, t, b, V, k.U, 0.02f, 0.02f), wV = lobeWidth(n, t, b, V, k.V, 0.02f, 0.02f);
        float vis = smoothstep(-0.05f, 0.15f, k.L.z);
        float3 Lp = LAMP_DIR * LAMP_DIST, ld = normalize(Lp - sf.P);
        float3 El = k.lamp * LAMP_COL * (dot(Lp, Lp) / dot(Lp - sf.P, Lp - sf.P));
        float2 away = -normalize(Lk.xy + 1e-4f);
        float glow = smoothstep(-0.6f, 0.9f, dot(q / 0.020f, away));
        float3 Ein = k.A + k.K * vis * max(Lk.z, 0.0f) + El * max(refrIn(ld).z, 0.0f);
        float3 cj = GARNET * Ein * (0.35f + 1.1f * glow);
        cj += envLiquid(r, k, wU, wZ, wV, k.card) * envBRDF(float3(0.077f), 0.14f, NoV);
        float thk = 0.005f + 0.667f * max(k.soft - 0.1f, 0.0f);
        cj += PI * k.K * vis * ggx(n, t, b, Lk, V, 0.012f + thk / 3.0f, 0.012f + thk / 3.0f, float3(0.077f));
        cj += PI * El * ggx(n, t, b, refrIn(ld), V, 0.012f + LAMP_TH / 3.0f, 0.012f + LAMP_TH / 3.0f, float3(0.077f));
        c = mix3(c, cj, zJewel);
    }
    half4 o = finish(c, alpha, k);
    return o + half4(0.0f, 0.0f, 0.0f, half(ao * (1.0f - alpha)));
}

// ---------- flat facets ----------
inline half4 facet(float2 p, float3 nrm, float4 ring, float2 zl, Lit k) {
    float3 n = normalize(nrm);
    if (ring.w > 0.0f) {
        float2 q = p - ring.xy; float dq = length(q);
        float x = clamp((dq - ring.z) / ring.w, -0.95f, 0.95f);
        float2 rq = q / max(dq, 1e-5f);
        n = normalize(float3(rq * (x / sqrt(1.0f - x * x)), 1.0f));
    }
    float3 t0 = abs(n.z) < 0.999f ? normalize(cross(float3(0.0f, 0.0f, 1.0f), n)) : float3(1.0f, 0.0f, 0.0f);
    Surf sf;
    sf.P = float3(p, zl.x); sf.n = n; sf.n0 = n; sf.ne = n; sf.crisp = 0.0f; sf.t = t0; sf.er = float3(normalize(p + 1e-5f), 0.0f);
    sf.at = 0.05f; sf.ab = 0.05f; sf.cav = 0.0f; sf.tarn = 0.8f * k.patina; sf.verd = 0.0f;
    sf.coat = zl.y > 0.5f ? 0.0f : 0.6f * (1.0f - 0.7f * k.patina); sf.metal = 1.0f; sf.alb = float3(0.0f);
    float3 wool = NAVY * (k.A + k.K * max(k.L.z, 0.0f) + k.lamp * LAMP_COL * LAMP_DIR.z);
    float3 c = zl.y > 0.5f ? shade(sf, k, 1.0f, k.card, k.card) : shade(sf, k, 0.0f, wool, wool);
    return finish(c, 1.0f, k);
}

} // namespace brass

// ======== Entry points (SwiftUI) ========
// Positions arrive in points, origin top left, y down. A point's device
// position in R is ((x - cx) / R, (cy - y) / R).

/// The bezel, as a layerEffect over its engraving: the layer is white letters
/// on black (any channel), sampled 1.5 device pixels either side (bilinear,
/// so each tap averages two pixels) for the V-cut's walls.
[[ stitchable ]] half4 brassBezel(float2 position, SwiftUI::Layer layer, float2 center, float radius,
                                  device const float *lit, int count) {
    if (count < 24 || radius <= 0.0f) return half4(0.0f);
    brass::Lit k = brass::unpack(lit);
    float2 p = float2(position.x - center.x, center.y - position.y) / radius;
    float e = 1.5f * k.px * radius;                              // 1.5 device pixels, in points
    float m = float(layer.sample(position).g);
    float gx = float(layer.sample(position + float2(e, 0.0f)).g) - float(layer.sample(position - float2(e, 0.0f)).g);
    float gy = float(layer.sample(position - float2(0.0f, e)).g) - float(layer.sample(position + float2(0.0f, e)).g);
    return brass::bezel(p, m, (1.0f / 3.0f) * float2(gx, gy), k);
}

/// The crown over the pivot, as a fill of a circle 0.40 R across centred on
/// the compass (it draws its own contact shadow just outside its foot).
/// card: (the card's turn, its rock about x, about y), radians.
[[ stitchable ]] half4 brassCrown(float2 position, float2 center, float radius, float3 card,
                                  device const float *lit, int count) {
    if (count < 24 || radius <= 0.0f) return half4(0.0f);
    brass::Lit k = brass::unpack(lit);
    float2 p = float2(position.x - center.x, center.y - position.y) / radius;
    return brass::crown(p, card, k);
}

/// A flat brass facet or a half-round ring, as the fill of its own shape.
/// place: (compass centre x, y in this shape's points; R in points; the
/// shape's turn on screen, radians clockwise). normal: the facet's normal in
/// the shape's own frame (device axes, y up). ring: (centre x, y in R in the
/// shape's own frame, mid radius, half width); half width 0 for a facet.
/// zl: (height above the glass seat in R; 1 under the liquid, 0 in air).
[[ stitchable ]] half4 brassFacet(float2 position, float4 place, float3 normal, float4 ring, float2 zl,
                                  device const float *lit, int count) {
    if (count < 24 || place.z <= 0.0f) return half4(0.0f);
    brass::Lit k = brass::unpack(lit);
    float c = cos(place.w), s = sin(place.w);
    float2 q = float2(position.x - place.x, place.y - position.y) / place.z;
    float2 p = float2(c * q.x + s * q.y, -s * q.x + c * q.y);        // turned with the shape
    float3 n = float3(c * normal.x + s * normal.y, -s * normal.x + c * normal.y, normal.z);
    float2 rc = float2(c * ring.x + s * ring.y, -s * ring.x + c * ring.y);
    return brass::facet(p, n, float4(rc, ring.z, ring.w), zl, k);
}
```
