# The share cards

This is the design of the five share cards as built on 18 December 2026, for a future session and for the owner. When it was written the rebuilt cards had not yet been through CI; `docs/log.md` ("18 December 2026: the share cards, rebuilt") lists what the first run should show. Where this page and the code differ, the code is right. Every number is in `CardMetrics`, in `BinnacleCore/Sources/BinnacleCore/CardSheet.swift`.

## What the owner asked for

- 17 December 2026 (`docs/decisions.md`): "Make sure the share cards carry the best aesthetic with the best design and the highest production quality of graphic design, so people would be proud and happy to share them and show them."
- The same day: "Rendezvous card is a good idea. Keep it up."
- Earlier, as CLAUDE.md records it: badges, achievements and sharing to WhatsApp, Instagram stories and the photo library are wanted, grounded and tasteful in words and art. For the whole app: a cohesive, tactile, high-quality look.

Everything else on this page is Claude's default, the owner's to change: the direction, the layout, every size and colour, and every choice of words.

## The direction, and why

On 18 December a design study judged the cards then in CI against his brief. It tried four directions: a centred, frameless sheet like an Admiralty certificate; an object plate, with a big hero and no frame; a broadside, with giant names; and a fitted case, in stacked panels. Two judges chose the Admiralty sheet. Claude refined it with the best of the other three. An independent critic then reviewed the design and its build plan, and its items are listed below under their own numbers.

Why this direction:

- Each card is one rich object (the approved art at full size, or the compass) in a quiet, lit room, as the app's design is (CLAUDE.md, "Design"). Exact type does the rest, with no frame and no costume.
- It keeps the centred layout of the app's keepsake, promotion and logbook screens.
- The study's mock-ups read well at full screen, in Photos' square, in Instagram's 3:4 grid tile, in a WhatsApp bubble and after WhatsApp's JPEG. That check is still to be repeated on the built cards.
- Rejected: the broadside's floating giant names, which demote the owner's art and push the Rendezvous toward a pub advert; and the fitted case, which reads as stacked UI panels.

What it fixed in the old cards: a chart border that was the loudest thing at thumbnail size; seven caps styles, with 9 pt caps that read as a dotted line on a phone; a sign-off that moved from card to card; the paper scaled down to odd sizes inside three frames; a long Rendezvous name that could hit the compass; and a named Google pub with no attribution.

## The five cards

Each card comes in two formats:

- Story: 1080 × 1920 px (360 × 640 pt, drawn at 3x), for stories.
- Post: 1080 × 1350 px (360 × 450 pt), for chats and feeds.

The cards:

- Pin. Header "Pin awarded" (or "Sealed orders opened"). The approved piece under the studio light, on a printed rose ring. Its title and citation. No ribbon (the app keeps it).
- Pin with its pub. The same, with "At The Ferry Inn" under the citation when the user turns on Name the pub, and Google's logo under that for a Google pub.
- Promotion. No header: the paper's kind ("Certificate of Service", "Warrant", "Commission") opens the card, so "Promoted" isn't printed. The paper is laid out for the card, not scaled down from the app: the stock at its approved colour, a double neatline in place of the rope, the insignia at its head (with its studs), the kind, the body, the rank, a short rule, and the seal centred in its foot. No serial and no date on the paper; the sign-off under it carries the serial.
- Service record. Header "Service record". The compass (its card turned −18°, no pointer, the user's patina showing through the brass as in the app, and the serial), the rank, two figure columns (countries and pins) with a divider, and on a Story every earned pin: one row up to 7, two rows up to 12. The year the compass was commissioned sits under the sign-off. No insignia and no pub count.
- Rendezvous. Header "Rendezvous". The pub's name in the title's style, its address on one caps line, Google's logo for a Google pub, and a brass bearing from a small ring under the words (under Google's logo, for a Google pub) down to the compass. The compass's card is turned −18°, as the record's, and its pointer +18°, so the needle stands straight up under the bezel's lubber mark (at −40° the crystal's glint washed the N pink, run 50274972688). New brass (patina 0), and the bezel reads BINNACLE with a small engraved star where the number was. The sign-off reads "Binnacle", with no serial (`docs/social.md`).

The words come from the core: `CardLines` (`Keepsakes.swift`) and `Rendezvous` (`Rendezvous.swift`). VoiceOver reads a card's proof in the order it's printed. On the keepsake and Rendezvous sheets the proof has a hairline edge, since the card has no frame.

## The sheet

Units are points on the 360 pt card. Story values first, Post values in brackets.

- No frame. One axis at x 180. The rules run from 24 to 336 pt. Text keeps to a 300 pt measure; citations and the paper's body balance within 280.
- Ground: navyDeep, with a field that falls from #1D2C43 at the light to navyDeep at the corners (an ellipse 80% × 62% of the card), and a pool of light (46% × 26%) that leans 18 pt toward the key light, so it agrees with the shadows. The light's height is the pin's centre, the record's compass centre, a quarter of the way down the Rendezvous's compass, or 0.4 of the way down the paper.
- Grain: a 128 pt tile (384 px) of fine grey noise with a faint 45° twill, laid over the ground at soft light, 55%. It replaces the room's wool twill, whose regular lines turn to moiré when WhatsApp or Instagram re-encode a card. `design/art/tools/grain.py` writes it, the same every time.
- Header: caps in brass, baseline 104 pt (59). The title rule, one pixel of sea grey at 45%, runs through the middle of the caps and breaks 10 pt either side of them. Every line on a card is centred by its ink, measured with CoreText, and set from its start on a whole pixel (`CardFaces.placement`), so that SwiftUI, which appears to round a centred frame and its place to pixels (inference from run 50274972688), has nothing left to round. Run 50366107284 bore that out, every line starting on a whole pixel, and showed what was left: the glyphs are drawn with their origins brought down to whole pixels, which leans a line up to half a pixel left, and CoreText's glyph-path bounds take in the curves' control points (inference), 2 px past the curve of Suffix's "e" at 40 pt, so 62 to 65 of 169 line measurements (eight sit right at −0.50; 44 clearly beyond −0.55) still sat more than half a pixel left, "Café de Kade" by 1.56 px. So each line is placed by its ink as it's drawn (`CardFaces.drawnInk`): each glyph's outline, by its own points, at its origin on a whole pixel; that model gave 117 of the run's line centres to 0.06 px, and run 50407458982 bore it out, every measurement within 0.55 px of its axis (−0.53 to +0.48), each modelled line within 0.012 px of the model. For caps that matters most: SwiftUI's tracking adds its space after the last letter too, which put their ink 1.08 pt left of the axis and the breaks 26 and 33 px wide in run 50236439048. Other lines move by their end letters' side bearings and italic overhangs, under about a point. The lines are measured with CoreText's tracking key (`kCTTrackingAttributeName`), documented to behave as the tracking SwiftUI draws with: until run 50274972688 they were measured with `kern` at each style's tracking, and a `kern` of 0 turns the font's pair kerning off (Apple's CoreText reference), so the lines with no tracking (the italics, the figures, the paper's body) were measured without kerning and drawn with it. Centring a line's own frame left it to SwiftUI too, which appears to round the frame and its place to pixels (every line moved by whole pixels; inference, as Apple doesn't document it): in run 50274972688 most lines sat left of the axis, by up to 1.56 px, the imprint rule's break 29.4 px on its left and 31.75 on its right; four of about 40 other lines sat right of it by 0.06 to 0.31 px, and one caps line, `pin-fit`'s second pub line, by 0.20 to 0.24. The kerning the old measure left out cancels when a line's own frame is centred, so it wasn't the cause; it matters once a line is placed from its start, as now.
- Sign-off: caps in sea grey, baseline 524 pt (399), on the imprint rule, broken the same way: "Binnacle · No. 0417", or "Binnacle" on the Rendezvous. It never moves. On the pin and record cards the words above it are laid from the bottom up, their last ink 22 pt (20) above its cap top, so longer words lift the title and the hero takes the room that's left. On a pin card with Google's logo, the logo is the last ink, about 27 pt (25) above the cap top: its 5 pt of clear space comes before the gap.
- Lubber mark: a brass triangle, 6 × 5 pt, point down, its top at 113 pt (68). Pin cards only.
- Hero zone, on the pin and record cards: from 125 pt (80) down to 16 pt (14) above the title's first ink. On the Rendezvous the words come first, from a name whose first baseline is 170 pt (110), and the compass sits under them, its foot 4 pt above the gap over the sign-off. The paper's top is on the title rule's line, 100 pt (55). Hero sizes, at most: a pin's frame 228 pt (200), the piece filling 0.86 of it; the record's compass 200 pt (170); the Rendezvous's compass 184 pt (150), shrinking to 84 pt on either format before its bearing goes under 30 pt; the paper 288 × 384 pt (228 × 304).
- Rose ring, behind roundel, shield and lozenge pins: radius 0.5625 of the frame, an outer circle at 2/3 pt, an inner circle 10 pt inside it, ticks every 5°, 10° and 30°. A roundel's ring has no inner circle and no 5° ticks. The two star pins, Boxing the Compass and Sixty North, have no ring and are sized by their points.
- On compass cards, a parallel hairline through the compass's centre, from the rules' ends to 6 pt from the bezel.
- Shadows: the studio light, falling down and to the right, casts a key shadow and a broad ambient one, each scaled by the piece's lift: pin 1.0, compass 1.2, insignia 0.6, the record's small pins 0.5, seal 0.35.
- Colour: ivory at 100% for titles and figures, 86% for the pub line and the address, 82% for italics. Sea grey for the sign-off, the units and the commission year. Brass only for the header, the lubber mark and the bearing. Ink and rose on the paper.

### Type

`docs/type.md` ("The share cards") has the type in full. In short:

- One caps style for every caps line: Suffix Semibold 12 pt, tracked 0.18 em (2.16 pt), upper-cased, figures in Charter Bold, and the middle dot raised 0.066 em onto the capitals' middle. Caps lines sit 16 pt apart (15).
- 12 pt is the floor for caps, with one exception. The Post's paper is the Story's paper drawn at 0.79, as an object on the card, so its kind line is about 9.5 pt. A pub line too long for the measure breaks onto two 12 pt lines; it never shrinks.
- One title size for a pin's title, the rank and a pub's name: Suffix Semibold 40 pt, ivory. A title that fits sets on one line. A name that opens with "The" puts it on a small italic line above. A title that misses the measure by 8% or less sets on one line at that scale ("Chief Petty Officer", about 39 pt). On a Story, "and" or "&" between two halves gets a small italic line of its own if both halves fit at 0.94 or more. Anything else breaks into two balanced lines, down to 0.6, then three. `CardTitle` has the rule.
- Small italic ("The", "and"): Suffix Italic 20 pt. Citations: Suffix Italic 20 pt on 25 (18 on 22). Italics keep Suffix's old-style figures unless a run holds a 1, which takes Charter's.
- The record's figures: Charter Regular 32 pt (28), lining and tabular. The commission year: Suffix Italic 15 pt, baseline 540 (415).
- The paper, at Story size: the kind in caps, the body in Suffix Italic 15 on 20 in rose, the rank in Suffix Semibold 36 pt on one line, down to 0.7.
- The app measures each line with CoreText in the very fonts it draws (`CardFaces`), so a fit worked out is a fit drawn.

### Safe zones

`KeepsakeFormat.safe` in `Keepsakes.swift`. On a Story, the header's caps top at about 95 pt (286 px) clears Meta's 14% top zone for story ads (269 px). The sign-off's baseline at 524 pt keeps the key ink 113 pt (340 px) clear of the foot, the stricter of the bands third-party guides give for organic stories. Only the record's commission year sits inside that band, about 96 pt from the foot, clear of the roughly 250 px a reply field covers. On a Post everything stays inside the centred 3:4 a profile grid crops to.

## Google's credit

Only a card that prints a Google pub's name carries it: a pin card with the pub named, and the Rendezvous for a Google pub. It is Google's own white Google Maps logo, unmodified, 16 pt high, centred directly under the last line of Google's content: the pub line on a pin card, the address on the Rendezvous. 10 pt is kept clear above it and 5 pt below. Without the logo in the bundle, the card prints the words "Google Maps" in white, in the system's sans, regular, 12 pt.

Why there: at the foot, under Binnacle's sign-off, the logo read as crediting the whole card. Google's policy asks that it be clear which content is Google's, and that the credit sit near that content. The room it takes costs the hero 31 pt. On the Rendezvous the compass gives that room first, down to 84 pt, and only then the bearing (`CardMetrics.rendezvousCompass`). `docs/google.md` ("The cards' credit") quotes the policy and gives the reasons in full; they are Claude's reading of it, not a lawyer's. In code: `CardMetrics.creditGap`, `CardPlan.Credit` and `CardCredit`.

## Where things live

- `BinnacleCore/Sources/BinnacleCore/CardSheet.swift`: `CardMetrics` (every number), `CardTitle` (how titles break), `CardBreak` (balanced lines) and `CardPlan` (where every line, rule and picture sits on each card). Platform-free, and tested on Linux with a stand-in measure (`CardSheetTests`).
- `Binnacle/Screens/CardSheet.swift`: `CardFaces` (measures and draws the faces), `CardLayout` (with `compassShaders`), `CardColour`, and the pieces every card is drawn from: `CardGround`, `CardGrain`, `CardLinework`, `CardWords`, `CardCredit`, `CardCompass`.
- `Binnacle/Screens/ShareCards.swift`: `KeepsakeCard` (pin, promotion and record) and the CI export. `Binnacle/Screens/RendezvousCard.swift`. `CardPaper` in `Binnacle/Screens/PromotionPaper.swift`.
- `Binnacle/Design/Pins.swift`: the grain over code-drawn pins and the ambient shadow (`PinLight.ambient`). `Binnacle/Design/CompassView.swift`: the bezel's star when there's no serial.
- `Binnacle/Assets.xcassets/Cards/`: the grain tile and Google's logo.
- `design/keepsakes.html`: a browser sketch of the sheet in stand-in fonts. Its spacing is near the app's, not equal to it; CI's cards are the reference.

## What CI writes, and how to check it

With `-export-cards`, the demo writes every card to `Library/Caches/Cards/` (emptied first), then a file named `export-done`. `scripts/screenshots.sh` waits for that file and copies the cards out:

- `cards/`: 28 files. Each format has 13 cards, named `{story|post}-{name}.png`: `pin` and `pin-named` (Scapa Flow, code-drawn; the demo's log holds Apple pubs, so `pin-named` has no credit), `pin-first` (First Watch, generated), `pin-overland` (the generated lozenge, to set beside Scapa Flow), `promotion`, `service-record`, `rendezvous` (the demo's nearest pub, which is Google's, so with the logo), and six cards for particular cases.
- Four of them push the layout: `pin-fit` (Boxing the Compass, the longest citation, named at a long Google pub, "The Royal Hotel and Station Bar, Brora"), `promotion-cpo` (the longest rank), `record-fit` (Chief Petty Officer, 104 countries, all 12 pins) and `rendezvous-fit` (a 40-character Google pub). Two show a case: `rendezvous-apple` (an Apple pub, so no credit) and `rendezvous-numbered` ("11 Commercial Quay", for Charter's figures in the address).
- The compass probe pair, Story only: `story-compass-shaders.png` and `story-compass-painted.png`, the record card with the compass's Metal shaders on and off. Run 50236439048's showed that `ImageRenderer` draws the shaders, so `CardLayout.compassShaders` is now true: the shaders file is the record card as the cards draw it, and the painted one shows what they drew before.
- `cards-code/`: the same 28 files with `-art code`, every keepsake code-drawn, which shows the fallback.

The `build.yml` step "Check the share cards" measures every file with `sips` (Story 1080 × 1920, Post 1080 × 1350) and wants at least 28 in each folder. It fails only itself, so the shots after it still run.

To check a run, download the shots outside the repo (`gh run download <id> -n screenshots`) and look at `default/cards/` and `default/cards-code/`. The log's entry says what each card should show, in pixels: on a Story the header's baseline at 312 px with its rule on row 300, and the sign-off's baseline at 1572 px with its rule on row 1560; on a Post the baselines at 177 and 1197 px, the rules on rows 165 and 1185. On Linux, `scripts/check.sh` runs `CardSheetTests`: titles break by rule and fit the measure, the foot never moves, the rules break round their caps on one pixel, Google's credit keeps its clear space, the Rendezvous's compass gives way before its bearing, and no caps line is under 12 pt but the Post paper's kind.

## The critique

An independent critic reviewed the study's design and build plan before the cards were built. Comments in the code cite its items by these numbers and letters: 1 to 19 are about the design, A to H about the build plan. "Claude's default" marks a choice the owner can change.

### The design

1. Google's credit hung off the sign-off, right-aligned in sea grey, and missed Google's rules (the logo where possible; white, black or grey words; 10 dp clear). Applied, then moved by a later review: Google's white logo, centred directly under the Google lines, not under the sign-off as the critique proposed. Claude's default.
2. The study's mock-ups drew the compass with its shaders, as on the live screen, while the cards draw the painted one. Applied after run 50236439048, whose probe pair showed `ImageRenderer` drawing the shaders: every card's compass is the app's, turned brass, the knurled crown, the crystal and the lubber pyramid, so the painted bezel's planned upgrade isn't needed. The sender's Increase Contrast and Reduce Transparency don't reach a card's compass (`CompassView.forPicture`). Run 50274972688 showed it on every record and Rendezvous card. Its crystal's glint, fixed to the card's light at about −39° and 0.6 of the bezel's radius (measured in run 50366107284), washed the Rendezvous's N pink on a card turned −40°, so the Rendezvous takes the record's turn, −18°, the N about 61 px clear of it, centre to the glint's peak (the Story, run 50366107284). Claude's default.
3. At the spec's 240 pt Story frame every hero pin was drawn 1.05 times larger than its art. Applied: the Story frame stops at 228 pt (684 px, the art's largest file, drawn 1:1), rather than adding a larger art file. Claude's default.
4. The studio light's two shadows existed only in the mock-up. Applied: every piece on a card casts a second, ambient shadow by its lift (`PinLight.ambient`). Claude's default.
5. Suffix's middle dot sits low among caps. Applied: raised 0.066 em, 0.8 pt at 12 pt (`middleDotRise`). Claude's default.
6. The light pool, centred on the hero, disagreed with shadows falling down and to the right. Applied: the pool leans 18 pt toward the key light (`poolLean`). Claude's default.
7. Code-drawn Scapa Flow looked flat beside the generated pins. Applied: under the studio light the card's grain lies over it as an overlay; CI's `pin-overland` puts the generated lozenge beside it. Changed after run 50236439048, where at 0.35 over the whole pin it read matte and sanded beside Overland's brushed brass: the grain lies on the metal only, the rim and the raised emblem, at 0.22, and the enamel stays smooth, as the generated enamels are. Run 50274972688 showed it so, but for the raised cloison line inside the field, left smooth with the enamel: it takes the grain as the rim does (`PinCloisonMetal`). Claude's default.
8. A joining-word line split the set phrase "Boxing / the / Compass". Applied: only "and" and "&" take a joining line, and never as the first or last word. After run 50236439048, where it set "Boxing the / Compass", no line ends on a weak word ("the", "a", "of", "and" and the like, `CardTitle.weakEnds`) when a break that avoids it costs at most 3% of the title's size: "Boxing / the Compass". Claude's default.
9. On roundel pins the rose ring made four concentric circles and read as a dial. Applied: a roundel's ring has no inner circle and no 5° ticks. Claude's default.
10. The pub line and the sign-off share size, weight and tracking. Left: the critique found it acceptable. Its option, a 10.5 pt sign-off, would go under the 12 pt caps floor; it's the owner's to ask for.
11. The paper's ink looked pasted on, and the sheet took none of the card's light. Applied: the ink is multiplied into the stock, and the sheet takes the light, 1.0 at the light to 0.93 at its far corners. Claude's default.
12. On a Post the paper's foot nearly touched the sign-off. Applied: the Post paper is 228 × 304 pt. Claude's default.
13. At #EAE2D0 the paper is the brightest thing in the set. Left: the critique kept it for the owner to judge, and the stock's own colour stays, Claude's default.
14. "Commissioned 2025" under the rank read as the rank's commission, though ratings are rated, not commissioned. Applied: it sits under the sign-off in sea grey italic and is read after it; the rank drops straight to the figures. Claude's default.
15. On compass cards, the card's lubber mark stuttered against the bezel's own. Applied: the card's lubber mark is on pin cards only. Claude's default.
16. The Rendezvous's italic street grouped with the name's small "The", and a street number would print Suffix's I-shaped 1. Applied: one caps line, "11 COMMERCIAL QUAY · LEITH", figures in Charter Bold, street over town when it's long; CI's `rendezvous-numbered` shows it. Claude's default.
17. The Post Rendezvous was crowded at the top. Applied through item 15.
18. "BINNACLE" alone left the bezel lopsided once the serial came off. Applied: a small engraved star where the number was. Made larger after run 50236439048, where at 3.9 pt with a 0.31 pt waist it read as a speck: 0.95 of the type size, its short points and waist fuller: 14.4 px along its axis in run 50274972688, as designed. Claude's default.
19. The study's before-and-after picture compared two different pins. Deferred: it was presentation only, and no before-and-after has been made since. Claude's default.

### The build plan

- A. The named pin card couldn't know whether its pub was Google's. Applied: `EarnedBadge.pubSource`, taken from the log entry's `google:` place ID (old saves read as Apple's), and `CardLines.credit`; tests check that an Apple pub's card carries none.
- B. A Rendezvous test asserted that no digit is printed, which a street number breaks. Applied: it checks that the serial is absent.
- C. In the shot script, `cards-code` would never be reached after `*-code`, and an earlier launch's files could be copied. Applied: `cards-code` sits above `*-code`, and the export empties its folder first.
- D. Reusing the app's `PaperSheet` would bring back the rope, the room's level and the app's shadow. Applied: it's split into `PaperStock` and `RopeBorder`, and `CardPaper` takes the stock, filled and clipped, with its own neatline.
- E. `Readout` has no italic, so an italic year with a 1 would show Suffix's I-shaped 1. Applied in `CardFaces` instead: an italic run that holds a 1 takes Charter Italic. Claude's default.
- F. Making the compass's serial optional reaches the core, and `ImageRenderer` may draw at scale 1. Applied: `serial ?? 0` where the brass needs a number, and a card's render sets a display scale of 3.
- G. The paper's rank shrank by SwiftUI's own fitting while the layout computed another scale. Applied: the plan computes the rank's size and the card draws exactly that, and the layout measures with the faces it draws.
- H. A note on what holds up: `ImageRenderer` handles the canvas, gradients, tiled images, soft light and blur, and only the hero pin was upscaled (item 3). Nothing to apply. How `ImageRenderer` draws the cards stays unverified until CI shows them.

## Open to the owner

All of it is his to change. These are the choices most worth his look:

- The direction: the refined Admiralty sheet, with no frame.
- The paper at the stock's own colour, #EAE2D0, which makes the promotion the brightest card (item 13). The study also sketched the promotion printed full bleed on the paper, brighter still; that isn't built.
- The pin's hero at 228 pt on a Story. A bigger pin needs a larger art file (item 3).
- Google's credit directly under the Google lines, at a cost of 31 pt to the hero (`docs/google.md`).
- Under a long Google name the Rendezvous's compass shrinks before its bearing does, down to 84 pt on either format, keeping the bearing's 30 pt to the bezel (32 to the line's end) until then. The cost is a smaller compass: under about 90 pt the bezel's 5 pt engraving closes up, its lower line runs up past the compass's sides, and at 84 pt the ends of its two lines sit nearly two word spaces apart, their end letters' centres 19° apart each side. Under about 82 pt the bezel is left plain (`BezelEngraving.fits`, 15° at least), so no card's compass goes that small. Holding the compass at 100 pt (Story 120), as before, gives an ordinary long Google card a bearing as short as 14.5 pt. Once the compass is down to 84 pt the bearing shortens again: "The Royal Hotel and Station Bar, Brora" over a two-line address already does on a Post (28.5 pt to the bezel), and a very long name more.
- The cards' compass with its shaders, as in the app, since run 50236439048 showed `ImageRenderer` draws them (item 2). One constant, `CardLayout.compassShaders`, brings back the painted compass. On the navy card its brass reads olive beside the pins' warm gilt, and darker than the painted brass (the bezel's value 0.32 to 0.39 against 0.58 to 0.70), as the app's own compass is. Its colour comes from the brass shader, `Brass.metal`, which another change owns, and from what the card gives it: the still pose's flat attitude (`Instrument.Pose.still`, BinnacleCore's `Instrument.swift`), the studio light (`Lighting.studio`, `Lighting.swift`), and on the Rendezvous new brass (patina 0). A light of the card compass's own (the pins stay under `Lighting.studio`, as approved) or the patina can change outside `Brass.metal`. Which of these dominates isn't known.
- A Story's sign-off sits at 1572 px, leaving 348 px of navy under it (the record's year sits there): the safe zone inside a story's chrome, but a card saved to Photos or sent on WhatsApp can look top-heavy. Run 50274972688's reading found it in proportion: 1.21 times the top margin, the classical page's, and a story's reply field covers about 250 px of it.
- The Rendezvous carries no serial and shows new brass with a star on its bezel (`docs/social.md`). He can put the serial back.
- What came off the cards: the ribbon (kept in the app), the insignia on the record, "Promoted" on the promotion card, and the rope round the paper.
- The record shows every earned pin: one row up to 7, two rows up to 12.
- One title size, and joining lines only for "and" and "&".
- More separation between the pub line and the sign-off (item 10).
- A pub's name that ends in its town, over an address that ends in it too, says the town twice: "Commercial Hotel / and Lounge Bar, Ayr" over SANDGATE · AYR on the fit Rendezvous (run 50366107284; the CI's 40-character stand-in name, and a real Google name may do the same). The card shows the name as the charts give it; dropping the town from one of them is his call.
- The fit Rendezvous breaks a long name before its "and" in both formats, but the Story sets the "and" on a small italic line of its own, like "The", while the Post puts a roman "and" at the head of the second line ("and Lounge Bar, Ayr") (run 50407458982's designer's reading). Joining lines are set on Stories only (`CardTitle`, Claude's default); on the Post the title breaks into two balanced lines, and the weak-end rule keeps "and" off a line's end. One rule for both would read more deliberate: joining lines on Posts too, or none on Stories. Which one is his call.
- The crystal's glint sits where the card's light puts it, at about −39° and 0.6 of the bezel's radius (0.78 of the dial's): clear of every letter on the Rendezvous, but its faint halo lifts the "330" figure beside it, on the record too, most on the fit cards (run 50366107284).
