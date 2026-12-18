# Type: Suffix Serif

Binnacle's words are set in Suffix Serif by Jen Wagner Co. (2025), the owner's licensed family. This guide sums up what the twelve files offer and suggests how to cast the app's roles; the full detail is in the study's inventory. The facts about the files were measured (see "How we know" below); general knowledge, untested points and Claude's own readings say so. The role map in section 7 is a recommendation, and the owner can change it.

**Built, 17 December 2026.** Suffix Serif is the app's type in every launch (the owner's call, `docs/decisions.md`), cast by section 7's map with Medium for small words (`TypePairing.suffix` in `Binnacle/Design/Theme.swift`). Two parts go another way, both Claude's defaults that the owner can change. The compass card is Charter, the bezel's face: Charter Roman numerals and Charter Bold points, as in pairing A, because Suffix's numerals didn't line up around the ring in run 49672612135's `compass-type-suffix` (section 7, the card); Charter Bold numerals are the other option. And the live readouts set their figures in Charter's lining, tabular ones rather than in cells (section 4, fix 3). A build without the fonts shows the system's type throughout (`-type now`).

**In short**

- Six weights, each with a true cursive italic: Thin, Light, Regular, Medium, Semibold and Bold. That is the whole family; the foundry makes nothing more.
- The lowercase is small (x-height 0.417 em) and the lines are tall (1.53 em in Regular, against 1.29 for the system's body). Small text wants a little more size or weight than the system faces get, and rows will be taller.
- There is one set of figures, old-style and proportional, and nothing in the font makes them even. Live readouts need even figures from somewhere else: the app sets theirs in Charter's (section 4, fix 3).
- No small caps, fractions, superscripts or case-sensitive punctuation. The caps labels already use real capitals spaced by hand, which suits this font.
- Two botanical ornaments, a sprig and a rose, sit on A and B behind a stylistic set and at their own code points.
- Latin only: English and nearly every European language written in Latin script. No Vietnamese, Greek or Cyrillic.
- Suggested: register Regular, Italic, Medium, Medium Italic, Semibold and Bold (six faces), and hold Thin, Light and the heavier italics in reserve.

How we know: the files were read with fontTools, shaped with HarfBuzz and rendered in Chromium on Linux. Anything not yet checked on an iPhone says so. The specimen sheets named below (family.png, sizes.png, features.png, figures.png, italics.png, pairs.png) are in `docs/type/specimens/`, reduced to 256 colours; the full technical inventory is `docs/type/inventory.md`, the foundry notes `docs/type/foundry.md` and what the sheets showed `docs/type/specimen-notes.md`. The scripts, the glyph sheets and the raw web captures stayed in the study's scratch folder and aren't kept: the glyph sheets draw every outline large, which is too close to handing out the font. The sheets were drawn at 2× with 1 CSS px = 1 pt, so their pixel measurements read as points.

## 1. What we have

| Style | Weight class | PostScript name | File in `fonts/` |
|---|---|---|---|
| Thin | 100 | `SuffixSerif-Thin` | `SuffixSerif-Thin.otf.gpg` |
| Thin Italic | 100 | `SuffixSerif-ThinItalic` | `SuffixSerif-ThinItalic.otf.gpg` |
| Light | 300 | `SuffixSerif-Light` | `SuffixSerif-Light.otf.gpg` |
| Light Italic | 300 | `SuffixSerif-LightItalic` | `SuffixSerif-LightItalic.otf.gpg` |
| Regular | 400 | `SuffixSerif-Regular` | `SuffixSerif-Regular.otf.gpg` |
| Italic | 400 | `SuffixSerif-Italic` | `SuffixSerif-Italic.otf.gpg` |
| Medium | 500 | `SuffixSerif-Medium` | `SuffixSerif-Medium.otf.gpg` |
| Medium Italic | 500 | `SuffixSerif-MediumItalic` | `SuffixSerif-MediumItalic.otf.gpg` |
| Semibold | 600 | `SuffixSerif-Semibold` | `SuffixSerif-Semibold.otf.gpg` |
| Semibold Italic | 600 | `SuffixSerif-SemiboldItalic` | `SuffixSerif-SemiboldItalic.otf.gpg` |
| Bold | 800 | `SuffixSerif-Bold` | `SuffixSerif-Bold.otf.gpg` |
| Bold Italic | 800 | `SuffixSerif-BoldItalic` | `SuffixSerif-BoldItalic.otf.gpg` |

The PostScript name is what `Font.custom` takes (Apple, Applying custom fonts to text). `UIFont(name:size:)` takes "the fully specified name of the font" (Apple's `UIFont` documentation), and the PostScript name works there too (general knowledge). CI decrypts each file to `Binnacle/Fonts/<PostScript name>.otf`. All twelve are version 1.000 (Glyphs 3.3.1), © Jen Wagner LLC 2025, with the same 371 glyphs, character set and OpenType features. They were converted from the owner's WOFF files to OpenType, with the CFF outlines unchanged (`fonts/README.md`). Each file is 43–48 KB, about 550 KB for all twelve.

**Weight classes that don't exist: 200, 700 and 900.** The file named Bold declares 800 (its CFF weight string says ExtraBold), so nothing sits at 700. The gaps are in the labels only. The stems step evenly (the l's stem is 63, 83, 103, 120, 135 and 153 units, at 1,200 units to the em), so Semibold to Bold (+18 units) is an ordinary step, within the range of the others (+15 to +20). It's safer to name each face by its PostScript name than to ask for a weight. How SwiftUI resolves `.bold()` or `.fontWeight(.bold)` (700) in this family hasn't been tested.

**Family names.** Name ID 16, the typographic family, is "Suffix Serif" in every file. The legacy name ID 1 is split: "Suffix Serif Thin", "Suffix Serif Light", "Suffix Serif Medium" and "Suffix Serif Semibold" for those weights and their italics, and plain "Suffix Serif" for Regular, Italic, Bold and Bold Italic, the old four-style group. How iOS groups them in `UIFont.fontNames(forFamilyName:)` hasn't been checked, which is another reason to use PostScript names.

**What the foundry sells** (from the study's foundry notes, checked 11 December 2026):

- The product page, "Suffix Serif | A 6-Weight Text Serif Family" (jenwagner.co/products/suffix-serif-a-6-weight-text-serif-family/), lists "Suffix Serif Thin, Light, Regular, Medium, Semibold, Bold, & their Italic counterparts (12 fonts total)". That matches the files one for one. Its "Essentials" bundle is Light, Regular and Bold.
- There are no sibling families. The foundry's store lists 75 font products and this is the only one named Suffix (the site's own store API and its search). There's nothing more for the owner to send.
- The foundry names two features: "Botanical illustrations via A + B alternates" and, in its blog post, "old-style numerals". It says nothing about small caps, lining or tabular figures, ligatures, or which languages its "Foreign language support" covers.
- Background, in the foundry's words: a revival of a letterpress book found in a Nashville antique shop. The original was "printed in a single weight", and the designer "only had 5 or 6 italic letters" to work from, so the italic is largely her own. The foundry dates the book to 1912; a handwritten note inside its cover reads "August 1915".
- Unverified: Fontspring and Creative Fabrica blocked automated access, and only the first page of the foundry's Creative Market shop was checked, so what those marketplaces list under the name isn't confirmed. A family called "Suffix" on MyFonts is by Obelisk Gestalt and unrelated; a search summary said it has a monospaced member, but that page wasn't opened. Search snippets of the foundry's social posts pair Suffix with her Apéritif Serif; the posts weren't fetched.

**Licence.** Settled by the owner on 17 December: his package covers the app (`docs/decisions.md`). The files carry no licence text of their own (name ID 13 says only "from Jen Wagner Co."). `docs/type/foundry.md` keeps the foundry's published licence pages as background.

## 2. Shape and metrics

| Measure | Font units | em | At 17 pt |
|---|---|---|---|
| x-height | 500 | 0.417 | 7.1 pt |
| Cap height | 820 | 0.683 | 11.6 pt |
| Ascender (top of h) | 826 | 0.688 | 11.7 pt |
| Descender (foot of p, Regular) | −276 | 0.230 | 3.9 pt |
| Default line height, Regular (hhea) | 1,835 | 1.529 | 26.0 pt |
| … of which line gap | 300 | 0.250 | 4.3 pt |
| Italic angle | | 12° | |

The x-height and cap height are the same in every weight (the italics' x-height measures 510). hhea and typo agree in every file (ascent, descent and a 300-unit line gap), the Windows ascent and descent match them, and USE_TYPO_METRICS is set. The Windows metrics can't carry a line gap, so a renderer that uses them gets 1,535 units in Regular (1.279 em), not 1,835; Core Text isn't expected to use them (general knowledge).

What this means on a phone:

- **The lowercase reads small.** Suffix has the smallest x-height of the serifs measured. It needs 1.1× the point size to match the lowercase of a Times-metric serif, and 1.31× to match Inter, which stood in for SF Pro. Suffix at 17 pt has Inter's lowercase at about 13, and Suffix 22 matches Inter 17 (the "apparent size" strip in sizes.png). SF Pro's and New York's own x-heights weren't measured, because their files weren't on the study machine, so how far to size Suffix up is still open. Expect a step or so.
- **Capitals stand tall.** The x-height is 0.61 of the cap height; a Times-metric serif's is about 0.70. Spaced capitals look large next to lowercase of the same size, and an all-caps word in a sentence stands out more than it would in SF.
- **Lines are taller than the system's.** The default line height comes from the font's hhea metrics. Core Text using those as the line height is general knowledge and wasn't measured on a phone. At the default text size, against the line heights in Apple's Human Interface Guidelines (Typography, the iOS table):

  | Text style | Size | Suffix line | System line |
  |---|---|---|---|
  | Body (Regular) | 17 | 26.0 | 22 |
  | Callout (Regular) | 16 | 24.5 | 21 |
  | Footnote (Regular) | 13 | 19.9 | 18 |
  | Caption 2 (Semibold) | 11 | 17.0 | 13 |
  | Title 3 (Semibold) | 20 | 30.8 | 25 |
  | Title 2 (Semibold) | 22 | 33.9 | 28 |

  Rows, the plate and the board grow by 2–6 pt a line unless their frames are fixed. The extra is the 0.25 em line gap: without it, Suffix's body line would be 21.7 pt, about the system's.
- **Vertical metrics change with weight.** The default line height runs 1.467 em (Thin), 1.498, 1.529, 1.536, 1.542 and 1.55 (Bold). Between neighbouring weights the difference is a fraction of a point, so a weight change for a selected state or Bold Text hardly moves a label. Across the range it adds up: Light against Semibold at 28 pt is 1.2 pt a line.
- **Heavier weights set wider.** The mean lowercase width grows 9.8% from Thin to Bold. The Italic sets 3.7% wider than the Regular, and Semibold Italic and Bold Italic wrap a word earlier than their romans in the same measure (italics.png).
- **Contrast grows with weight; the hairlines barely do.** Stems go from 63 to 153 units, the thin strokes only from 41 to 62. At 11 pt every weight's hairline is 0.4–0.6 pt, 1.1–1.7 device pixels at 3×. A heavier weight makes small text darker, not much sturdier.
- **The italics are true cursives**, slanted 12°: a single-storey a, an h whose right leg curls in, an f with a descender, a looped k, and round-bottomed v and w. Italic capitals carry the roman's stem weight. From Medium up, the italic lowercase is a little lighter than its roman.

## 3. OpenType features

All twelve files carry the same features. Substitution (GSUB): `aalt`, `calt`, `ccmp`, `liga`, `locl`, `salt` and `ss01`. Positioning (GPOS): `kern`, `mark` and `mkmk`. features.png shows each one off and on.

On by default. Standard shaping applies these, and Chromium and HarfBuzz both did; we expect Core Text to as well, but that hasn't been checked on a phone.

| Feature | What it does | Letters it touches |
|---|---|---|
| `kern` | Class kerning: about 660–710 non-zero class pairs per style (657–712), plus 0–4 glyph pairs in the romans and 27–29 in the italics. | Letter pairs such as AVA, To, Ye, Wi and P. Among the romans' figures, only 3-7, 7-2, 7-4 (−70 units, about 1 pt at 17 pt), 7-6 and 7-8, plus a hyphen, en dash or em dash before 1. |
| `liga` | Thirteen f-ligatures. | fb ff fh fi fj fk fl ffb ffh ffi ffj ffk ffl |
| `calt` | A hyphen with a capital on each side rises to the capitals' middle. | NORTH-EAST and A-B; not north-east or NE-by-E. The file also has raised en and em dashes, but no feature reaches them. |
| `ccmp` | i and j drop their dots before a separate combining accent. | Decomposed text only; precomposed letters such as í and ï are untouched. |
| `locl` | Local forms, only when the text is tagged with the language. | Turkish, Azeri, Crimean Tatar, Kazakh and Tatar: i takes a lower dot. Romanian and Moldovan: Ş ş Ţ ţ become Ș ș Ț ț. Dutch: j after í (and J after Í) takes an acute. |
| `mark`, `mkmk` | Place combining accents on letters, and stack them. | 15 combining marks on about 230 base letters. The app's strings are precomposed, so it never relies on these. |

Off by default:

| Feature | What it does | Letters it touches |
|---|---|---|
| `ss01` and `salt` | Both make the same swap: A becomes a leafy sprig (1.41 em wide), B a rose (0.67 em); in the italic files they're 1.50 and 0.70 em wide. Nothing else. | Every capital A and B, so they can't be used on words: "Able Seaman" becomes a sprig followed by "ble Seaman". |
| `aalt` | Every alternate at once, for design apps' glyph pickers. Not for text. | A, B, J, j, i, Ş ş Ţ ţ and the hyphen. |

**The ornaments** are the same drawing in every weight; the italic files carry the same upright drawing, shifted, on those wider advances, so a typed border spaces a little wider in italic. They also sit at their own Private Use code points, U+E238 (sprig) and U+E239 (rose), so a border or divider can be typed directly with no feature switched on, like the brass band at the foot of features.png. That's the simpler route in SwiftUI too: SwiftUI's `Font` has no OpenType-feature modifier we know of, so `ss01` would most likely need a `UIFontDescriptor` feature setting (not checked against current SDKs). Two cautions. Without Suffix registered, a fallback font decides what those code points show, most likely nothing useful, so draw the ornaments only when Suffix is present. And hide them from VoiceOver, which has nothing meaningful to say about a Private Use character (not tested).

The ligature glyphs also have Private Use code points (U+E22B–E22E, E230–E232, E234–E236 and E23C–E23E; E22F and E233 are empty) and none at the standard U+FB01 and U+FB02. That's harmless: the app's strings keep a plain f and i, and the font joins them. The `locl` alternates have Private Use code points too: the Dutch J and j with an acute at U+E237 and U+E23B, and the Turkish low-dotted i at U+E23A. That makes 18 Private Use code points: 13 ligatures, 2 ornaments and 3 local forms.

**What's absent, and what that means**

- **Small caps** (`smcp`, `c2sc`): none. Use real capitals at a smaller size with tracking, as `capsLabel` already does. SwiftUI's `Font.smallCaps()` "adjusts the font to enable all small capitals" (Apple); with no small caps in the font, expect no change (not tested). Chromium fakes them by shrinking capitals, and the strokes go thin (features.png).
- **Case-sensitive forms and capital spacing** (`case`, `cpsp`): none. In all-caps text, parentheses, brackets, en and em dashes and the middle dot stay at lowercase height; only the hyphen lifts, through `calt`. The middle dot's centre is 316 units up in Regular, against the capitals' middle at 410, so in "PUB · ON FOOT" it sits 0.08 em low, about 0.9 pt at 11 pt. In Semibold, the caps labels' face, its centre is at 330.5, 0.066 em low, about 0.7 pt at 11 pt. Tracking for capitals is set by hand (0.14 em today).
- **Figure styles and slashed zero** (`lnum`, `onum`, `tnum`, `pnum`, `zero`): none. See section 4.
- **Fractions** (`frac`, `numr`, `dnom`): none, and no ½ ¼ ¾ or fraction slash either. Write decimals ("1.5 km"), as the app does.
- **Superscripts, subscripts and ordinals** (`sups`, `subs`, `sinf`, `ordn`): none, and no ª º ¹ ² ³. "1st" is set plain, and Spanish and Portuguese ordinals (1.º, 1.ª) can't be set in Suffix.
- **Extras** (`dlig`, `hlig`, `swsh`, `titl`, `ss02`–`ss20`, `cv01`–`cv99`): none. There are no discretionary or historical ligatures, swashes, titling forms, further stylistic sets or character variants.

## 4. Figures

Every style has one set of figures, old-style and proportional, and nothing in the font switches them.

- 0, 1 and 2 sit a little above the x-height (top at 560). 3, 4, 5, 7 and 9 hang below the baseline, to about −270. 6 and 8 rise to about 830, just above the cap height of 820 (figures.png).
- Widths vary a lot. In Regular the 1 is 393 units and the 0 is 705, 1.79 times wider. Thin's spread is 1.87×, Bold's 1.66× and the italics' 1.59–1.73×.
- The upright 1 is drawn like a small-capital I, so "11:11" reads like roman numerals at a glance, and a time like 21:12 reads oddly at 11–13 pt.

To Claude's eye, these figures are the face at its best in running text: dates, counts and distances sit in the line like words. The trouble is numbers that change in place.

**The jitter.** A live readout changes width, and shape, as its digits change. Measured right-aligned in figures.png:

| Strings | Regular 34 pt | Semibold 34 pt | Semibold 20 pt (the plate's figure today) |
|---|---|---|---|
| 111° / 188° / 047° | 44.1 / 52.5 / 63.5 pt | 47.0 / 55.0 / 65.6 pt | 27.6 / 32.4 / 38.6 pt |
| 1.1 km / 8.8 km | 80.5 / 88.9 pt | 85.3 / 93.3 pt | 50.2 / 54.9 pt |

From 111° to 047°, a Semibold 20 pt heading grows by 11 pt. Right-aligned, the left edge and every digit move as the needle turns, and the three overlaid blur into a smear. The readout also bounces: 047° hangs below the baseline, 111° doesn't, and 188° rises. No spacing fix changes that.

The live figures are the plate's big figure (a distance or a heading), the heading in the board's answer line in north mode, and the right-hand side of the plate's caps row. Static numbers, like the logbook's counts and the dates and times in the log, are fine proportional.

**`.monospacedDigit()` won't help.** Apple's documentation for `Font.monospacedDigit()`: "If the base font doesn't support fixed-width, or monospace digits, the font remains unchanged." Suffix has no tabular figures: no `tnum`, no alternate digits, and no AAT tables either. So expect no effect. In Chromium, asking for tabular lining figures measured exactly the same width as plain text. This hasn't been seen on a phone yet. The plate's big figure and the right side of its caps row still apply `.monospacedDigit()` for the system's type, and the logbook's counts do too; in Suffix the readouts' figures are Charter's (fix 3), and the counts' call does nothing.

**Fix 1: a cell per digit.** Centre each digit in a frame as wide as the face's widest digit, the zero, and leave the degree sign, point and unit at their own widths. Then every heading measures the same (42.7 pt for 111°, 188° and 047° in Semibold 20), and the digits hold their columns (the "fixed cells" columns in figures.png). The cell is 0.588 em in Regular, 0.598 in Medium, 0.606 in Semibold and 0.616 in Bold (705, 717, 727 and 739 units): 12.1 pt for Semibold at 20 pt.

It has costs. Narrow figures float in wide cells, so 111° looks letterspaced (each 1 gains about 0.26 em of air), and readouts get wider: 047° at 20 pt goes from 38.6 to 42.7 pt. The bounce stays. Separate views don't kern against each other, which is what we want here.

A sketch in SwiftUI, not yet built:

```swift
/// A live figure in Suffix: each digit centred in a cell as wide as the
/// face's zero, so the readout holds still as it changes.
struct CelledFigure: View {
    let text: String           // "047°", "1.2"
    let face: String           // "SuffixSerif-Semibold"; Bold under Bold Text
    let zero: CGFloat          // that face's zero in em: 727/1200, or 739/1200
    let style: Font.TextStyle  // .title3, as the plate's figure
    @ScaledMetric private var size: CGFloat

    init(_ text: String, face: String, zero: CGFloat, style: Font.TextStyle) {
        self.text = text; self.face = face; self.zero = zero; self.style = style
        _size = ScaledMetric(wrappedValue: TypeRole.size(of: style), relativeTo: style)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, c in
                Text(String(c)).frame(width: c.isWholeNumber ? size * zero : nil)
            }
        }
        .font(.custom(face, size: TypeRole.size(of: style), relativeTo: style))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)   // or keep the plate's own label
    }
}
```

**Fix 2: the system face's figures, for live numbers only.** SF Pro offers fixed-width digits through `.monospacedDigit()` (Apple's example for the modifier uses the system font, whose default digits are proportional), so a live number in the system font with `.monospacedDigit()` holds still with no layout work. Its default figures are lining (general knowledge), so it doesn't bounce either. Pairing D in pairs.png sketches this; Chromium drew Inter there in place of SF Pro. The cost is a change of voice: lining sans-serif figures beside old-style serif words.

Claude's lean was to try fix 1 first, since it keeps one voice, and the owner accepted Claude's leans on 17 December.

**Fix 3, built instead: Charter's figures, for live numbers only.** Charter, the bezel's face and an iOS system font, has lining, tabular figures: in the free Bitstream Charter metrics every digit is 556 units wide in Roman and 581 in Bold, about 683 tall against a cap height of 672 (iOS's Charter is assumed to match; the CI shots are the check). So a readout's digits in Charter hold still with no cells and don't bounce, and its 1 reads as a 1, where Suffix's reads as a small capital I ("BEARING I OF 5"). Fix 1 would have kept the I and the bounce. The words around the figures stay Suffix. `Readout` in `Theme.swift` sets them, with `FigureRuns` in the core saying which characters count as figures (digits, a point, comma or colon between two, a degree sign after one). It's used for the plate's caps row, big figure, small row and harbour row, the board's answer line, and the serials in the cards' and the paper's caps. This replaced fix 1 after the owner's answer, so it's Claude's default, not his: fix 1 or fix 2 is a change inside `Readout` if he prefers either.

## 5. Coverage

Latin only: 349 characters outside the Private Use Area (367 code points in all), the same in every file.

**Languages fully covered:** English, Scottish Gaelic, Irish, Welsh, Scots, Cornish, Manx, Breton, French, German (with capital ẞ), Dutch, Danish, Norwegian, Swedish, Finnish, Icelandic, Faroese, Spanish, Portuguese, Italian, Basque, Galician, Polish, Czech, Slovak, Hungarian, Romanian (comma-below letters), Croatian, Bosnian, Serbian Latin, Slovenian, Estonian, Latvian, Lithuanian, Maltese, Albanian, Turkish and Azerbaijani. Each language's letters were compiled from general knowledge of its alphabet, close to CLDR's exemplar sets but not read from CLDR.

**Not covered:** Vietnamese, which is missing 88 letters (the horn letters ơ ư and the dot-below and hook-above tones), with no combining marks to build them. Esperanto, which is missing ĉ ĝ ĥ ĵ ŝ ŭ. Catalan's rare Ŀ ŀ are missing too, though the usual spelling, l·l, works. Northern Sami, which is missing Ŋ ŋ Ŧ ŧ. There's no Greek, Cyrillic or any other non-Latin script.

**Symbols in the font:** ° · • – — … ’ ‘ “ ” ‚ „ « » ‹ › − × ÷ ± ≈ ≠ ≤ ≥ ← ↑ → ↓ £ € $ ¢ ¥ © ® ™ § ¶ † ‡ ‰ %, and the no-break space (it shares the space's glyph).

**Symbols missing:**

- Measurement and number signs: ′ ″ (minutes and seconds of arc), ½ ¼ ¾ ⅓, the fraction slash, № ª º, superscript and subscript digits, µ ¬ ¤.
- Arrows and marks: the diagonal arrows ↖ ↗ ↘ ↙ (a compass bearing arrow has to be drawn, or taken from SF Symbols), and ✓ ✔ ✗ ★ ☆ ⚓ ● ○ ◆.
- Spaces: thin, hair, figure and narrow no-break (U+2009, U+200A, U+2007, U+202F).
- The ligature code points ﬁ ﬂ.

**What the app uses.** When the study scanned the app's string literals (the Swift files under `Binnacle/` and `BinnacleCore/Sources/` at the time, comments excluded; `inventory.md` has the method), every non-ASCII character in them was in the font: · ° … – é and the no-break space. θ and ′ appear only in a code comment in `Pins.swift`. The scan is a snapshot of code that was being edited at the time.

**What can't be checked ahead of time** is text made at runtime. Pub names from map providers can be in any script, and a Greek, Cyrillic, Vietnamese or CJK name will be drawn in a system font for the characters Suffix lacks. Core Text substitutes one character at a time; that's general knowledge, not checked on a device. Nothing breaks, but the stray letters won't match. System formatters can do the same: recent iOS time formats in some locales put a narrow no-break space (U+202F) before AM/PM, and Suffix doesn't have it (unverified).

One typographic note: some literals use the straight apostrophe inside words (can't, I'm), which Suffix draws as a straight tick. The curly ’ (U+2019) is in the font and looks right in a serif. The study's inventory lists where they were at the time of its scan.

## 6. How the weights behave at phone sizes

These are readings of the Chromium renders in sizes.png and italics.png, at 2× on flat navy, without the wool's vignette and twill. The colours tested were ivory (13.4:1) and North Sea grey (5.5:1) on navy, and ink (13.8:1) and rose (9.4:1; #3B362E, the dark warm grey-brown of the paper's italic lines, not pink) on the ivory paper; the ratios are WCAG figures computed from the hex values. Core Text at 3× may differ, especially for light text on a dark ground. The first real check was the CI screenshots named `*-type-suffix` (compass, settings, switches and logbook, plus settings at accessibility XL). Since 17 December every plain shot is in Suffix whenever the build has the fonts, with `*-type-now` beside the same four screens for the system's type.

| Weight | 11 pt on navy | 13 pt on navy | 15 pt and up on navy | Sea grey on navy, 11–17 |
|---|---|---|---|---|
| Thin | Readable but spindly; hairlines break up | Thin | Fine from 20; best kept to 28 and up | The faintest of all at 11–13 |
| Light | Like Thin, a little firmer | Weak | Comfortable from about 17; good at 28–34 | Close to Thin; faint at 11–13 |
| Regular | Legible but small (the x-height) | Acceptable | Comfortable from 15 | Readable at 11 but light; fine from 13 |
| Medium | The best balance on dark: firm stems, open counters | The best balance | Firm | Clearly better than Regular at 11–13 |
| Semibold | Crisp, counters still open | Crisp | Starts to look heavy for running text | Solid |

Bold wasn't set in the sizes sheet. family.png shows it at 20 and 44 pt, and pairing C's Bold titles on the brass read as strong, perhaps heavy.

**On paper** (Regular and Semibold were rendered), ink on ivory looks a touch heavier than ivory on navy at the same weight. Regular at 11 holds up better on paper than on navy, and rose reads well from 13.

**The lightest weights at small sizes.** Thin and Light are light text weights, not hairline display weights. Thin's stem is more than twice Inter Thin's and, measured against its own x-height, matches Inter Light, so on screen Thin reads as a slightly lighter Light. Both go spindly on navy at 11–13 pt and are the faintest in sea grey. To Claude's eye, Light looks its best large: the Light rank heading in pairs.png was the most elegant thing on that sheet. Claude's suggestion is to keep both to about 28 pt and up.

**Italics.** In sea grey at 13 pt on navy, Italic and Medium Italic read fine, Light Italic goes faint (pairing B's weak point) and Thin Italic is fainter still. Ivory Italic at 13 reads clearly. To Claude's eye, an Italic body in rose on the ivory paper was one of the strongest uses on any sheet (the promotion paper in italics.png). One snag: the italic h curls its leg in, so "The" can read as "Tbe" at a glance at 13–17 pt. Many pub names start with "The".

## 7. A recommended role map

This is a recommendation for the owner to change as he likes, not a rule.

Three weights (Regular, Medium and Semibold) and one italic carry the app, Bold steps in for Bold Text, and the light weights wait in reserve for a display moment. Claude's reading is that fewer faces make the app read as one voice. Each face is also one more file to register and load. At 43–48 KB a file the cost is probably small, but it wasn't measured, and it grows with every face.

`TypePairing.suffix` in `Binnacle/Design/Theme.swift` wires this map, close to pairing A, "Book", in pairs.png, with Medium for small words on dark grounds (pairing C's strength) since 17 December. Registering six faces instead of twelve is still open.

| Role | In code today | Face | Under Bold Text |
|---|---|---|---|
| Titles: menu titles, logbook and pin headings, the plate's pub name | `menuTitle`, `menuHeading`, `plateTitle`, `.serif` at semibold | Semibold | Bold |
| The rank heading, 28 pt and up | `menuHeading` | Semibold; Light is the reserve option for a finer heading | Bold (Regular, if Light) |
| Body: menu rows, the terms, logbook lines, the board's answer line | `menuBody`, `.serif(.body)`, `boardReadout` | Regular | Medium |
| Small words on dark grounds, 13 pt and below: notes, footers, the log's times | `menuNote`, `menuFooter` | Medium | Semibold |
| Small words on brass or paper: the plate's small row, the paper's foot | `plateSmall` | Regular | Medium |
| Italics: logbook meta lines, the standing line, pin captions, the paper's body | `standingLine`, `.serif(…, italic: true)` | Italic | Medium Italic |
| Spaced capitals: section heads, the board's labels, the plate's caps row | `capsLabel` | Semibold at 11–12 pt, tracked 0.14 em | Bold |
| Buttons | `button` | Semibold on brass, Regular on the ghost button | Bold on brass, Medium on the ghost |
| Live readouts: the plate's figure, the heading in north mode | `plateFigure`, `boardReadout`, through `Readout` | Semibold on the plate, Regular in the answer line, digits in Charter's lining, tabular figures (section 4, fix 3) | One step up; Charter Bold, or Black on the bold rows |
| The logbook's counts | `.serif(.title2, weight: .semibold)` | Semibold, proportional (they don't move) | Bold |
| Share cards | `CardMetrics` and `CardFaces` (the cards' own faces, measured and drawn alike) | One caps style (Semibold 12 pt at 0.18 em, digits Charter Bold), one title size (Semibold 40 pt), Italic 20 pt (18 on a post), figures Charter Regular | As without it: a card is a picture |
| The promotion paper in the app | `.fixed`, `.fixedCaps` | The same map: Semibold title and rank, Italic body, Semibold caps | As without it: the paper is a picture |

The other caps weights tried in pairs.png were Medium at +0.16 em (B) and Bold at +0.12 em (C). Both work; Semibold at 0.14 em is what's wired.

Role by role:

- **The logbook.** Pub names in roman (Regular, or Semibold where they're headings), with the place, date and time under them in Italic. That separates the two cleanly (italics.png). Claude would avoid italic pub names at 13–17 pt, because the italic h can read as b.
- **The plate.** An engraved Semibold title at 22 pt and figure at 20 (its digits Charter's), a Regular small row at 13, and Semibold caps.
- **The board.** A Regular answer line at 16 pt, an Italic standing line at 13 (it reads in ivory or sea grey), and Semibold caps labels.
- **The compass card** is part of the object, at fixed sizes. Old-style numerals won't line up around a ring: 120 and 210 sit at x-height, 60 rises, and 30, 150, 240, 300 and 330 hang below. Run 49672612135's `compass-type-suffix` showed just that with Suffix Medium numerals. The owner's answer on 17 December was Suffix "if it works", else Claude's lean, the bezel's face. So the card is Charter: Roman numerals and Bold N, E, S and W, as pairing A set them and as the system's type did (medium and bold). Roman for the numerals is Claude's call, lighter than the bezel's engraved Charter Bold, as printing is next to engraving; Charter Bold numerals are a one-word change (`TypePairing.suffixSerif`).
- **The share cards** (rebuilt 18 December 2026; the design is in docs/cards.md, and every value is Claude's default, the owner's to change). One caps style for every caps line on every card: the header, the sign-off, the pub line, the Rendezvous's address, the record's units and the paper's kind are all Suffix Semibold at 12 pt, tracked 0.18 em (2.16 pt), upper-cased, with any figures in Charter Bold (lining, so "No. 0417" and "11 COMMERCIAL QUAY" never show Suffix's I-shaped 1) and the middle dot raised 0.066 em onto the capitals' middle, where Suffix's sits low. 12 pt is the floor, with one exception: the post's paper is the story's paper drawn at 0.79, as an object on the card, so its kind line is about 9.5 pt. A pub line too long for the measure never shrinks: on a post, as on a story, it breaks onto two balanced 12 pt lines (`testNoCapsUnder12PointsButThePostPapersKind` checks every caps line). One title size, Semibold 40 pt, for a pin's title, the rank and a pub's name: a title that misses the 300 pt measure by 8% or less sets on one line at that scale ("Chief Petty Officer"), a name that opens with "The" puts it on a small italic line above, on a story "and" or "&" between two halves takes a small italic line of its own, and anything else breaks into two balanced lines (`CardTitle` in the core). Italics, Suffix Italic 20 pt on 25 (18 on 22 on a post), keep Suffix's old-style figures unless a run holds a 1, which takes Charter's in the same slant. The record's figures are Charter Regular 32 pt (28), lining and tabular. Google's credit in words, where its logo is missing, is the system's sans, regular, 12 pt, white, as Google asks. The layout measures each line with CoreText in the very fonts it draws with (`CardFaces` in `Binnacle/Screens/CardSheet.swift`), so a fit worked out is a fit drawn; in a build without the fonts the same code measures the system's faces.
- **The ornaments.** The sprig and the rose suit the promotion paper and the share cards as a rule or a border, typed as U+E238 and U+E239. Claude's reading is that their botanical character sits a little apart from the naval look, so the paper is the place to try them first.
- **Size.** If Suffix reads small beside the system faces in the CI screenshots, scale its sizes by one factor in `TypeRole.size(of:)`, rather than retuning roles one by one. A factor of 1.1 matches a Times-metric serif's lowercase. Larger sizes make the tall lines taller still, so check the plate and the list rows afterwards.

**Suggested to register (six faces):** Regular, Italic, Medium, Medium Italic, Semibold and Bold.

**Suggested to hold in reserve:**

- Light and Light Italic, for display at 28 pt and up.
- Thin and Thin Italic, which add little over Light.
- Semibold Italic and Bold Italic, since no role uses a heavy italic.

"In reserve" means they stay encrypted in `fonts/` and aren't decrypted or registered until a role uses them. Today CI decrypts all twelve and `FontShelf` registers every bundled file. Trimming that is a small change to the CI step or to `FontShelf`. `TypeFaces` has the small words' face (Medium) since 17 December; dropping the heavy italics (`boldItalic`, `blackItalic`), which no role uses, is still open.

## 8. Using it in the app

- **Follow Dynamic Type.** `Font.custom(postScriptName, size:, relativeTo:)` "scales relative to the given textStyle" (Apple). Give it the system style's size at the default text size, and the style it stands in for, as `TypeRole` does. `Font.custom(_:size:)` alone scales with body, and `Font.custom(_:fixedSize:)` doesn't scale with Dynamic Type (Apple's `Font.custom` documentation), which is right only for the compass card.
- **Name every face.** Claude's suggestion: pass the PostScript name of the exact weight and slant, and leave `.bold()`, `.fontWeight()` and `.italic()` off Suffix fonts. Apple's documentation says SwiftUI doesn't synthesize bold or italic for custom fonts (Applying custom fonts to text), so `.italic()` shouldn't fake a slant; whether it reaches `SuffixSerif-Italic`, given the split legacy family names, is untested. How SwiftUI picks a weight when the family has no 700 is untested too, and Apple's `Font.bold()` page says `.bold()` can mean emphasized styling rather than the bold weight. Naming `SuffixSerif-Italic` gets the real cursive without relying on either.
  The app already puts `.italic()` on a Suffix italic in three places in `Binnacle/Screens/LogbookView.swift` (line numbers as of 11 December 2026): the progress line (lines 80–81, `.typeface(.serif(.subheadline, italic: true))` then `.italic()`), the empty logbook's line (149–150) and a pin's citation (286–287), both `.typeface(.serif(.body, italic: true))` then `.italic()`. In the Suffix pairing those roles already resolve to `SuffixSerif-Italic` (`Theme.swift`), so `.italic()` is applied to a face that is already italic. Since 17 December the same pattern, an italic role and then `.italic()` for the system's type, is also on onboarding's tagline, the award's citation, the paper's body and dates and the pin card's citation. Run 49672612135's `switches-type-suffix` shows it on the board's standing line, which does the same: the true cursive, not slanted twice.
- **Bold Text.** Step each face up one weight when `legibilityWeight` is `.bold`, as `TypeFaces.words(bold:italic:bolder:)` does: Regular to Medium, Italic to Medium Italic, Medium to Semibold, Semibold to Bold.
- **Register at launch, fall back quietly.** `FontShelf.registerBundled()` registers each `.otf` the build bundled from `Binnacle/Fonts/` with `CTFontManagerRegisterFontsForURL(url, .process, nil)`. The font is "available to the current process for the duration of the process" (Apple), and nothing is installed on the phone. It runs before the first face is looked up (`Typography.faces`), at every launch since 17 December, Suffix being the app's type. `TypeFaces.checked()` then drops any name `UIFont(name:size:)` can't find, logs it, and that role keeps the system face; if the words face (`SuffixSerif-Regular`) is missing, the whole app keeps the system's type, card and figures too. A build without the fonts, such as a fork or a local build, looks like the app before Suffix (`-type now`).
- **Text UIKit draws itself**, such as the segmented pickers, doesn't appear to take SwiftUI's `.font` (seen in the app, not documented by Apple). The segmented pickers get Suffix through `UISegmentedControl.appearance()` (`Typography.dressUIKit()`), and menu titles through a title toolbar item (`typesetTitle`).
- **Missing characters** fall back to a system font one character at a time (general knowledge; not checked on a device). Draw the ornaments only when Suffix is registered.
- **The files.** The fonts are never in the repo in the clear: each is encrypted in `fonts/*.otf.gpg`, and CI's "Licensed fonts" step decrypts them into the git-ignored `Binnacle/Fonts/` with the private key from the `BINNACLE_FONTS_KEY` secret before it builds. `fonts/README.md` explains how to add or replace a font and what happens without the secret.

**Still to check on a phone** (the CI shots are the first look: every plain shot is in Suffix since 17 December):

- Core Text's rendering at 3× on navy, above all Thin and Light, and anything at 11–13 pt.
- That `.monospacedDigit()` does nothing with Suffix.
- SwiftUI's line heights against the hhea figures above.
- Suffix's x-height on screen beside SF Pro and New York.
- That Core Text applies `liga`, `kern` and `calt` by default.
- How iOS groups the legacy family names.
- How `.bold()` and `.italic()` resolve in this family, including `.italic()` on top of `SuffixSerif-Italic` at the sites in section 8 (in the simulator the standing line's renders as the true cursive).
