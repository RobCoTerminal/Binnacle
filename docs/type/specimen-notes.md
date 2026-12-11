# Suffix Serif specimen sheets: what they show

Made 11 December 2026 for Binnacle's type study. There are six sheets, rendered in Chromium 158.0.8127.88 through Playwright on Linux at deviceScaleFactor 2. They use the app's own palette from `Binnacle/Design/Theme.swift`: navy `#111C2E` (the header lifts toward navyLift `#1A273C`), ivory `#ECE3CE`, North Sea grey `#8A949E`, brass `#B89458` and brass light `#EAD59D`, ink `#1A1917` and rose `#3B362E` on the ivory paper, and engraving `#24190B` on the brass plate. One CSS px equals 1 pt on iPhone.

**Read these as a guide, not the final word.** Chromium on Linux rasterises differently from Core Text on iOS: hinting, gamma and the apparent weight of light text on a dark ground all differ. These PNGs are 2×, while a Pro iPhone is 3×. Inter stands in for SF Pro, which is not on this machine. Where I say something "reads well", that is my judgement of these renders, not a measurement.

## Files

- Sheets: `docs/type/specimens/` holds family.png, sizes.png, features.png, figures.png, italics.png and pairs.png.
- Render log: the study's scratch folder (not kept); its findings are summarised below.
- HTML sources: the study's scratch folder (not kept). specimen.css holds the @font-face rules (`file:///…/suffix/otf/`) and the palette; specimen.js loads every face, waits for `document.fonts.ready`, then measures.
- Scripts: the study's scratch folder (not kept).
  - feat.py writes the features and metrics to fontinfo.json.
  - shape.py shapes text with HarfBuzz to get widths and kerning.
  - stems.py writes the stroke measurements to stems.json.
  - build.py writes the HTML.
  - render.js makes the PNGs and the log.
  - crop.js makes inspection crops.
- Inspection crops, not deliverables: the study's scratch folder (not kept).

## Verification (render log)

- **Fonts loaded.** On all six pages, all twelve Suffix FontFace objects reported `loaded` after `document.fonts.ready`.
- **Right face drawn.** For every specimen element, Chrome DevTools Protocol (`CSS.getPlatformFontsForNode`) confirmed that Chromium drew it with the web font whose PostScript name matches: SuffixSerif-Thin, -ThinItalic, and so on through -BoldItalic.
- **Nothing fell back.** No Suffix text fell back to a system font.
- **Layout clean.** No element runs past the margins or out of its column.
- **Looked at by eye.** I viewed every PNG whole, and 2× and 4× crops of the small sizes, each feature row, the readouts and the pairings. I fixed two bugs that the first renders hid:
  - The feature settings were quoted wrongly in the inline styles.
  - The `font` shorthand reset `font-feature-settings` and `font-kerning`, so "on" and "off" first looked the same.
- **Features checked twice.** I confirmed every feature both in Chromium and directly with HarfBuzz, by the glyph names it outputs.

## 1. family.png

All twelve styles, with their weight class and PostScript name, set at 44 px and 20 px. The digits are in brass light.

- **Weight classes** (from the OS/2 table): 100, 300, 400, 500, 600 and 800 (Bold is 800, not 700).
  - In CSS, `font-weight: bold` still lands on Bold, because a request for 700 looks heavier first.
  - How SwiftUI's `.bold()` resolves a custom family that has no 700 was not tested. Naming faces by PostScript name avoids the question.
- **The light end is narrow.** Thin is not a hairline display weight: its stems are 63 units against Light's 83 (1,200 units to the em). At 44 px on navy it reads as a slightly lighter Light.
  - The steps from Medium to Semibold to Bold are clearer.
- **The italics are true cursives** with their own letterforms (single-storey a, a looped h), slanted 12° (`post.italicAngle` −12).
- **The figures are old-style in every style.** "Suffix" in the title shows the ffi ligature at work.
- **Legacy family names:** Chromium reports "Suffix Serif Thin", "Suffix Serif Light", "Suffix Serif Medium" and "Suffix Serif Semibold". Regular, Italic, Bold and Bold Italic share "Suffix Serif", as a regular/italic/bold/bold-italic group.
  - The typographic family (name ID 16) is "Suffix Serif" throughout.
  - How iOS groups these in `UIFont.fontNames(forFamilyName:)` was not checked.

## 2. sizes.png

Thin, Light, Regular, Medium and Semibold at 11, 13, 15, 17, 20, 28 and 34 pt.

- **Colours tested.** On navy: ivory at 13.4:1, and North Sea grey at 5.5:1 for 11–17. On the paper, Regular and Semibold: ink at 13.8:1, rose at 9.4:1. The contrast ratios are WCAG figures I computed from the hex values.

**The small x-height is the main finding.** The x-height is 500/1200 = 0.417 em (OS/2, confirmed by the glyph bounds of x and o).

- Inter's is 0.546 em, so at the same point size Suffix's lower case is about a quarter smaller.
- Suffix at 17 pt has the x-height of Inter at about 13. Suffix's 13 pt footnote has an x-height of 5.4 pt, which is Inter's at about 10.
- The sheet's "apparent size" strip shows Suffix 17, Inter 17 and Suffix 22. Suffix 22 matches Inter 17's x-height.
- SF Pro's and New York's x-heights were not measured, because their files are not here. So how much Suffix must be sized up to match today's type is still open. On this evidence, expect a step or two.

**Strokes** (stems.py: the stem of l, and the thinnest point of o):

| Weight | Stem | Hairline |
|---|---|---|
| Thin | 63 | 41 |
| Light | 83 | 43 |
| Regular | 103 | 46 |
| Medium | 120 | 51 |
| Semibold | 135 | 56 |
| Bold | 153 | 62 |

- Heavier weights thicken the stems, but the hairlines barely change. At 11 pt every weight's hairline is about 0.4–0.6 pt, which is 1.1–1.7 device px at 3×.
- So a heavier weight makes small text darker, but not much more robust.

**How the weights hold on navy**, my reading of the 2× render:

| Weight | 11 pt | 13 pt | 15 pt and up | Sea grey (11–17) |
|---|---|---|---|---|
| Thin | Readable but spindly; hairlines break up | Thin | Fine at 20 and up; I'd keep it to 28 and up | Faint and the weakest of all at 11–13 |
| Light | Much like Thin, slightly firmer | Weak | Comfortable from about 17; good at 28–34 | Close to Thin; faint at 11–13 |
| Regular | Legible but small, because of the x-height | Acceptable | Comfortable from 15 | Readable at 11 but light; fine from 13 |
| Medium | Best balance on dark: firm stems, counters stay open | Best balance | Firm | Holds clearly better than Regular at 11–13 |
| Semibold | Still crisp, counters not clogged | Crisp | Starts to look heavy for running text | Solid |

- **Times read oddly.** In "21:12" the old-style 1 looks like a small-capital I, so the time can read oddly at 11–13.
- **On paper**, ink on ivory looks a touch heavier than ivory on navy at the same weight in this render. Regular at 11 on paper holds up better than Regular at 11 on navy. Rose at 13 and up reads well.

## 3. features.png

Every feature in the files, read with fontTools. The set is identical in all twelve styles.

**Substitution features (GSUB):**

- **ss01 and salt.** Both swap A and B for the two botanical ornaments (A.ss01 is 1693 units wide, B.ss01 is 808). They do nothing else.
  - They act on every capital A and B, so "Able Seaman · Boatswain" turns into sprigs. They are not safe for words.
  - The ornaments also sit at Private Use codepoints U+E238 and U+E239. A border can be typed with no feature on; the brass band at the foot of the sheet is built that way.
- **aalt.** On in text, it takes every first alternate at once: the ornaments, J and j with an acute, a lower-dotted i, comma-below Ș and Ț, and the raised hyphen. It is a picker feature for design apps, not for text.
- **liga** (on by default). Thirteen f-ligatures: fi, fl, ffi, ffl, ff, fb, fh, fj, fk, ffb, ffh, ffj and ffk.
  - Off, the dot of the i stays separate from the f's hook. On, they join.
  - Each ligature glyph also has a Private Use codepoint (U+E22B to U+E23E).
- **calt** (on by default). A hyphen between two capitals rises to the middle of the capitals: in NORTH-EAST and A-B it rises, in NE-by-E it doesn't.
  - Only the hyphen. The file also has endash.alt, emdash.alt and uni030C.alt, but no feature reaches them.
- **ccmp** (on by default). i and j lose their dot before a separate combining accent.
  - It only shows with pairs that have no precomposed letter, because the shaper uses ï or î where they exist. The sheet uses ǰ, i̋, j̈ and ĭ.
- **locl** (by language):
  - Turkish, Azeri, Crimean Tatar, Kazakh and Tatar: i becomes idotaccent, with the dot set a little lower.
  - Romanian and Moldovan: cedilla Ş, ş, Ţ, ţ become comma-below Ș, ș, Ț, ț. This is clear on the sheet.
  - Dutch: j after í, and J after Í, take an acute.
  - It is driven by the text's language (`lang` here). It is irrelevant to the app's English text.

**Positioning features (GPOS):**

- **kern** (on by default). Class kerning (a 6,078-cell class table in Regular). AVA, To, Ye, Wi and P. tighten visibly.
  - Among the figures, only 3-7, 7-2, 7-4, 7-6 and 7-8 are kerned in the romans: 7-4 by 70 units (about 1 px at 17 pt), the rest by 10–40. The italics kern a few other pairs.
- **mark and mkmk** (on by default). They place combining accents on base letters (m̀, g̃, q́), and stack an acute on ê. Off, the accents fall after their letters.
  - The app's strings use precomposed letters, so it never relies on these.

**What the font does not have:**

- **No figure alternates.** There is no tnum, pnum, lnum or onum.
  - `font-variant-numeric: tabular-nums lining-nums` measured the same width, 134.5 px, as plain text.
  - SwiftUI's `.monospacedDigit()`, which the plate's `BigFigure` applies today (`Binnacle/Screens/CompassScreen.swift`), asks for the same feature. I expect no effect on iPhone (not tested on a device).
- **No small caps** (smcp, c2sc). Chromium fakes them by shrinking capitals, which come out with thin strokes. Letterspaced real capitals, as the app's caps labels are built today, look better.
- **None of these:** case, frac, sups, sinf, ordn, zero, dlig, swsh, cvNN, or ss02 and up.
- **Missing characters.** There are no thin, hair, figure or narrow no-break spaces (U+2009, U+200A, U+2007, U+202F), no primes, no fractions, no superscripts and no №. The font does have °, ·, −, …, ←↑→↓, § and ¶, and the no-break space.
  - I checked every non-ASCII character in the app's Swift sources. All are covered except θ and ′, which appear only in a code comment in `Pins.swift`.
- **Not tested on iPhone.** I expect Core Text to apply liga, kern, calt, ccmp, locl and mark by default, as standard OpenType shaping does. Switching on ss01 from SwiftUI would need a font-descriptor feature setting.

## 4. figures.png

There is one set of figures: old-style and proportional.

- **Where they sit.** 0, 1 and 2 sit within the x-height; 3, 4, 5, 7 and 9 descend to about −279 units; 6, 8 and ° rise to about 830, near the cap height of 820.
- **Widths vary a lot.** The zero is the widest figure and the one the narrowest, in every style:

  | Style | One | Zero | Ratio |
  |---|---|---|---|
  | Regular | 393 | 705 | 1.79× |
  | Thin | 373 | 699 | 1.87× |
  | Bold | 445 | 739 | 1.66× |

  The italics have a little less spread (1.59–1.73×). The sheet lists every advance width under its digit.

**The jitter, measured in the page** (each string right-aligned):

| Strings | Regular 34 pt | Semibold 34 pt | Semibold 20 pt (the plate figure's size today) |
|---|---|---|---|
| 111° / 188° / 047° | 44.1 / 52.5 / 63.5 px | 47.0 / 55.0 / 65.6 px | 27.6 / 32.4 / 38.6 px |
| 1.1 km / 8.8 km | 80.5 / 88.9 px | 85.3 / 93.3 px | 50.2 / 54.9 px |

- Between 111° and 047° the readout is 19.4 px wider at 34 pt, and 10.9 px wider at 20 pt.
- That is bad for a live heading. Right-aligned, the left edge and every digit move as the heading turns. Overlaid on the sheet, the three headings blur into a smear.
- **The figures also bounce vertically.** Old-style figures change the readout's silhouette as well as its width: 047° hangs below the baseline, 111° doesn't, and 188° rises. A turning heading will look like it bounces. This is my reading of the render, and the fixed cells don't change it.

**The fix: fixed cells.** Each digit is centred in a cell as wide as the style's widest digit, the zero: 705/1200 em in Regular, 727/1200 em in Semibold.

- All three headings then measure exactly the same: 70.6 px (Regular 34), 72.6 px (Semibold 34) and 42.7 px (Semibold 20).
- Both distances match too: 98.2, 102.3 and 60.2 px.
- In the overlay the digits hold their columns.
- **The cost.** Narrow figures float in wide cells, so 111° looks letterspaced: each 1 gains about 0.26 em of air. Readouts also get wider overall: 047° at 20 pt goes from 38.6 to 42.7 px.
- **On iPhone**, this means each digit in its own fixed-width frame, because there is no tabular feature to switch on.
- **The other route** is pairing D: the system face's own tabular, lining figures.

## 5. italics.png

Each roman beside its italic: a place name at 26 pt, a sentence at 17, a caption at 13 in sea grey. Below that, logbook, standing-line, pin-caption and promotion-paper sketches.

- **The italics have character.** They are true cursives with a letterpress flavour (the foundry says the original book gave her only 5–6 italic letters to work from; see foundry.md).
- **The italic h is a reading snag.** Its right leg curls in, so in "The" and "three hundred" it can read as a b ("Tbe Ferry Inn") at a glance, most of all at 13–17 pt. That matters for pub names starting "The" if they go in italic.
- **Heavier italics run wider.** Semibold and Bold Italic wrap a word earlier than their romans in the same measure.
- **On navy at 13 in sea grey:**
  - Italic and Medium Italic read fine.
  - Light Italic gets faint.
  - Thin Italic is the faintest of all.
  - The passenger line in ivory Italic 13 reads clearly.
- **Where italics help, in my reading:**
  - Logbook meta lines (place, date, time) in italic under roman pub names separate the two cleanly.
  - Italic pub names inside a sentence ("Entered 24 November 2026 at *The Ferry Inn*, Stromness.") also work, apart from the h-in-"The" snag.
  - For pin captions, roman and italic both work. Italic gives a softer, inscribed feel.
- **The promotion paper**, recast in Suffix with the app's own roles, looks at home: Semibold letterspaced caps, Italic body in rose, Semibold 33 rank, and an Italic 13 foot on ivory. The italic body on ivory is one of the strongest uses on any sheet.

## 6. pairs.png

Four phone-width sketches. Each casts the same words: the lip's caps, the engraved brass plate (title 22, figure 20, small row 13), the answer line 16, the italic standing line 13, buttons 17, a section head, logbook rows, a rank heading 28, and live figures at 34 and 20. Every choice here is a default to change, not a recommendation set in stone.

- **A, Book.** Semibold titles, Regular body, Italic captions, Semibold caps at +0.14 em, Semibold figures in cells.
  - It is the closest to New York's roles today, and calm and cohesive. Engraved Semibold reads well on the brass.
  - The weakest point is the cell-spaced "1 1 1°".
- **B, Light display.** Light at 28 and up, Regular body, Light Italic captions, Medium caps at +0.16 em, Regular figures in cells.
  - The Light rank heading is the most elegant thing on the sheet.
  - Light Italic captions at 13 in sea grey are faint, and that is where B is weakest.
- **C, Sturdy on navy.** Bold titles, Medium body, Medium Italic captions, Bold caps at +0.12 em, Semibold figures in cells.
  - The body and captions hold best on navy at 13–17, which offsets the small x-height.
  - The Bold titles on brass are strong, perhaps heavy.
- **D, Suffix words with system figures.** The stack `-apple-system, "SF Pro Text", "SF Pro", system-ui, sans-serif` with tabular-nums. On iPhone that would be SF Pro, which is not rendered here.
  - **What Chromium actually drew** (per CDP): Inter SemiBold (Inter-SemiBold). None of the first three names exist on Linux, and `system-ui` resolved to Inter through fontconfig.
  - The live figures hold perfectly still, but they switch to lining sans figures beside old-style serif words. The change of voice is visible, and the owner should judge whether it is acceptable.
- **Caps throughout.** Letterspaced real capitals in Semibold or Medium make good caps labels, in brass and sea grey, at 11–12 pt.

## Caveats and open questions

- **Not checked on a phone:**
  - Core Text's rendering at 3×, and on navy in particular.
  - How SwiftUI resolves weights in a family that has no 700.
  - Whether `.monospacedDigit()` really does nothing with this font.
  - How iOS groups the legacy family names.
  - How SF Pro's and New York's x-heights compare.
- **The sheets use flat navy.** They do not reproduce the wool's vignette, twill or lighting.
- **Licensing is not covered here.** Licensing questions (App vs Web licence, the converted files) are in foundry.md in this folder, written separately. These sheets don't address them.
