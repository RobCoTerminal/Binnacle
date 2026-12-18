import Foundation

// The share cards' sheet, worked out in the core so it can be tested on Linux:
// every number of the layout (`CardMetrics`), the rule that breaks a title
// (`CardTitle`), balanced lines (`CardBreak`), and where every line, rule and
// picture sits on each card (`CardPlan`). The app measures the words with the
// faces it draws them in (`CardFaces` and `CardLayout` in
// Binnacle/Screens/CardSheet.swift) and draws the plan; nothing here knows a
// font. Units are points on a 360 pt wide card, drawn at 3x.
//
// Every value is Claude's default, the owner's to change (the design is
// docs/cards.md). Where a value differs from the design study's spec, an item
// of its critique moved it (docs/cards.md lists them), and the comment says which.

// MARK: - Metrics

/// Every number of the cards' layout, for one format.
public struct CardMetrics: Sendable {
    public let format: KeepsakeFormat

    public init(_ format: KeepsakeFormat) { self.format = format }

    var story: Bool { format == .story }

    // The sheet: no frame; one axis, the rules from 24 to 336, a 300 pt measure.

    public var width: Double { format.width }
    public var height: Double { format.height }
    public var axis: Double { width / 2 }
    public let ruleLeft = 24.0
    public let ruleRight = 336.0
    public let measure = 300.0
    /// Citations, and the paper's body, balance within this.
    public let italicMeasure = 280.0
    /// The header's baseline.
    public var head: Double { story ? 104 : 59 }
    /// The sign-off's baseline. It never moves: the words above it are laid
    /// from the bottom.
    public var foot: Double { story ? 524 : 399 }
    /// The brass lubber mark under the header: its top, its width and height.
    /// Drawn on pin cards only (docs/cards.md, critique item 15: on the compass
    /// cards the bezel's own lubber mark sat just under it and stuttered).
    public var lubberTop: Double { story ? 113 : 68 }
    public let lubberWidth = 6.0
    public let lubberHeight = 5.0
    /// The hero's zone starts here, and ends this far above the title's ink.
    public var heroTop: Double { story ? 125 : 80 }
    public var heroGap: Double { story ? 16 : 14 }
    /// The words' last ink sits this far above the sign-off's cap top.
    public var flowGap: Double { story ? 22 : 20 }
    /// A rule is broken this far either side of the caps it runs through.
    public let ruleBreak = 10.0
    /// The rules, the ring's inner circle and the hairlines: one pixel at 3x.
    public let hairline = 1.0 / 3.0

    // Type: one caps style, one title size.

    /// Every caps line: Suffix Semibold 12 pt, 0.18 em, figures in Charter Bold.
    public var caps: CardStyle { CardStyle(.caps, size: 12, tracking: 0.18 * 12) }
    /// Between two caps lines' baselines.
    public var capsAdvance: Double { story ? 16 : 15 }
    /// Suffix's middle dot sits low among caps; raised this much (em) it
    /// centres on them (docs/cards.md, critique item 5: 0.8 pt at 12 pt).
    public let middleDotRise = 0.066
    /// The title, the rank and the pub's name: Suffix Semibold 40 pt at `scale`.
    public func title(_ scale: Double = 1) -> CardStyle {
        CardStyle(.title, size: 40 * scale, tracking: -0.005 * 40 * scale)
    }
    public let titleSize = 40.0
    /// A title that misses the measure by 8% or less is set that much smaller on one line.
    public let titleNearFit = 0.92
    /// A joining word's line is used only when both halves fit at this or more.
    public let titleJoinFit = 0.94
    /// Two balanced lines go down to this before a third is tried.
    public let titleFloor = 0.6
    /// Baseline to baseline inside a title, × its size: big to big, big to
    /// small, small to big.
    public let titleAdvance = (bigToBig: 1.0, bigToSmall: 0.70, smallToBig: 0.88)
    /// "The" and joining words: Suffix Italic 20 pt.
    public var smallItalic: CardStyle { CardStyle(.italic, size: 20, tracking: 0) }
    /// Citations: Suffix Italic 20 pt on 25 (post 18 on 22).
    public var italic: CardStyle { CardStyle(.italic, size: story ? 20 : 18, tracking: 0) }
    public var italicAdvance: Double { story ? 25 : 22 }
    /// The citation's first baseline under the title's last.
    public var italicDrop: Double { story ? 28 : 27 }
    /// A caps line's first baseline under the italic's last (the pub line).
    /// A pub line too long for the measure never shrinks: on either format
    /// it breaks onto two balanced 12 pt lines, `capsAdvance` apart.
    public var capsDrop: Double { story ? 22 : 20 }

    // The service record.

    /// Charter Regular 32 pt (post 28), lining and tabular.
    public var figures: CardStyle { CardStyle(.figures, size: story ? 32 : 28, tracking: 0) }
    /// The figures' baseline under the rank's last. With "Commissioned" moved
    /// under the sign-off (docs/cards.md, critique item 14), the rank drops
    /// straight to the figures: 44 pt (post 40) leaves about 13 pt between a
    /// descender of the rank and the figures' tops.
    public var figureDrop: Double { story ? 44 : 40 }
    /// The units' baseline under the figures'.
    public var unitDrop: Double { story ? 17 : 16 }
    /// Each figure is centred in a column this wide, either side of the axis.
    public var columnWidth: Double { story ? 130 : 120 }
    /// Stories only: the row of pins starts this far under the units' baseline.
    public let pinRowGap = 15.0
    /// "Commissioned 2026", under the sign-off: Suffix Italic 15 pt, sea grey.
    public var commissioned: CardStyle { CardStyle(.italic, size: 15, tracking: 0) }
    public var commissionedBaseline: Double { story ? 540 : 415 }

    // Google's credit.

    /// Google's credit sits in the flow, centred directly under the last line
    /// of Google's content it credits: a pin card's pub line, the Rendezvous's
    /// address (its name and address are Google's). At the card's foot, under
    /// Binnacle's sign-off, it read as crediting the whole card, and Google
    /// asks that it be clear which content is Google's (docs/google.md, "The
    /// cards' credit"). The white Google Maps logo: its top this far under
    /// that line's ink (Google's least clear space above, 10 dp), this high
    /// (Google allows 16 to 19 dp), and this much clear under it (Google's 5
    /// dp) before anything else; the flow's gap to the sign-off comes after
    /// that. The placement and the sizes are Claude's defaults, the owner's
    /// to change.
    public let creditGap = 10.0
    public let creditHeight = 16.0
    public let creditClearBelow = 5.0
    /// Without the logo, Google's words: a sans, regular, 12 pt, white.
    public var creditText: CardStyle { CardStyle(.sans, size: 12, tracking: 0) }

    // The hero.

    /// A pin's frame, at most. Story 228 pt, not the spec's 240 (docs/cards.md,
    /// critique item 3): 228 pt at 3x is the 684 px of the art's largest class, so the
    /// approved piece is never drawn larger than it was written.
    public var pinFrameMax: Double { story ? 228 : 200 }
    /// The printed rose ring behind roundel, shield and lozenge pins: its
    /// radius × the frame, its inner circle this far inside, its ticks.
    public let ringRadius = 0.5625
    public let ringInset = 10.0
    public let ringTicks = (five: 3.0, ten: 5.0, thirty: 8.0)
    /// A star pin, with no ring, is sized by its points.
    public let starExtent = 0.92
    /// The record's compass, at most.
    public var recordCompassMax: Double { story ? 200 : 170 }
    /// The Rendezvous's compass: at most `max`. Under that it takes the room
    /// the words leave it, keeping the bearing's `bearingMin`, down to
    /// `floor`. Only past the floor does the bearing give. Before, the compass
    /// stopped at 100 pt (Story 120) and the bearing gave first, so Google's
    /// 31 pt credit cut an ordinary long name's bearing to as little as
    /// 14.5 pt (docs/cards.md, "Open to the owner").
    ///
    /// The floor, 84 pt on either format, is the smallest compass the bezel
    /// bears. Under 200 pt its engraving stays 5 pt (`CompassBezel` and
    /// `BrassBezel` give `BezelEngraving` max(5, r × 0.05)), so
    /// its two lines close up round the ring as it shrinks. At 84 pt the
    /// ends of "BINNACLE" and "TRUE BEARING TO THE NEAREST PINT" sit nearly
    /// two of their word spaces apart; at 80, less than one, and the ring
    /// reads as one line. The card's 30° numerals are marks at either size
    /// (2.3 pt at 84, 2.7 at 100). With the core tests' stand-in measure, the
    /// longest ordinary Google card, a long name on two lines over a two-line
    /// address, gets the floor on a Post, 84 pt, and 28.5 pt from the fix to
    /// the bezel (30.5 to the line's end), 1.5 under `bearingMin`; on a Story,
    /// 112.5 pt and the full 30 (32 to the line's end). Claude's default, the
    /// owner's to change.
    public var rendezvousCompass: (floor: Double, max: Double) { (84, story ? 184 : 150) }
    /// The compass's parallel runs from the rules' ends to this far outside the bezel.
    public let parallelGap = 6.0
    /// The record's compass: its card turned this far, no pointer.
    public let recordCard = -18.0
    /// The Rendezvous's compass: its card turned as the record's, -18°, and
    /// the pointer +18° on it, so the needle stands straight up under the
    /// bezel's own lubber mark, where the bearing line comes down from the
    /// pub's name. The crystal's glint is fixed to the card's light, at about
    /// -39° and 0.6 of the bezel's radius (measured in run 50366107284): at
    /// -40° the card's N sat 24 px from it and read washed pink (run
    /// 50274972688), and turning the card +40° would have put the W there.
    /// At -18° the N is about 61 px clear, centre to the glint's peak (the
    /// Story, run 50366107284), and every other letter further. Claude's
    /// default.
    public let rendezvousPose = (card: -18.0, pointer: 18.0)

    // The Rendezvous.

    /// The name's first baseline; higher when it opens with a small "The".
    public var nameFirst: Double { story ? 170 : 110 }
    public var nameFirstAfterThe: Double { story ? 160 : 94 }
    /// The address's caps line under the name's last baseline (docs/cards.md,
    /// critique item 16: one caps line, "12 THE SHORE · LEITH", in place of an italic
    /// street that grouped with the name's small "The" and printed Suffix's
    /// I-shaped 1).
    public var addressDrop: Double { story ? 28 : 27 }
    /// The bearing's fix, a brass ring, this far under the words' last ink.
    public var fixDrop: Double { story ? 14 : 12 }
    public let fixRadius = 2.0
    /// At least this much bearing line between the fix and the compass,
    /// unless the compass is at its floor (`rendezvousCompass`).
    public let bearingMin = 30.0
    /// The compass's foot sits this far above the words' gap over the sign-off.
    public let compassLift = 4.0
    /// The bearing line ends this far inside the compass's top.
    public let bearingInset = 2.0

    // The promotion.

    /// The paper, 3:4, the stock's own proportions. Post 228 × 304, not the
    /// spec's 240 × 320 (docs/cards.md, critique item 12): its foot now sits as far
    /// above the sign-off as the story's does.
    public var paperSize: (width: Double, height: Double) { story ? (288, 384) : (228, 304) }
    /// Its top: on the story's title-rule line.
    public var paperTop: Double { story ? 100 : 55 }

    // The ground.

    /// The light's pool and the field round it, as radii × the card's width
    /// and height, both centred on the light's height (`CardPlan.lightY`).
    public let pool = (width: 0.46, height: 0.26)
    public let field = (width: 0.80, height: 0.62)
    /// The pool's centre is moved this far toward the key light, so the pool
    /// and the pieces' shadows agree (docs/cards.md, critique item 6).
    public let poolLean = 18.0
    /// The grain over the ground: soft light at this opacity.
    public let grainOpacity = 0.55

    /// How high each piece stands over the card, × a pin's height
    /// (`Relief.Pin.pin` in the app): its shadows grow with it.
    public static let lift = (pin: 1.0, compass: 1.2, insignia: 0.6, rowPin: 0.5, seal: 0.35)

    /// A pin drawn at `frame` (the art's frame) has this span, as `PinView`'s size.
    public static let pieceFill = 0.86

    /// The rank insignia on a card shows its studs from this size up (the
    /// app's `RankInsignia.studsFrom`; in the app they start at 44 pt, so the
    /// header's 38 pt insignia stays bare). The post's paper draws the
    /// insignia at 64 × 0.79 × `pieceFill`, about 43.6 pt, which lost its
    /// studs at 44. Claude's default, the owner's to change.
    public static let studsFrom = 40.0

    /// `y` moved to the middle of the pixel row it falls in at 3x, so a one-pixel
    /// line drawn there is one pixel, not two half-lit ones.
    public static func onPixel(_ y: Double) -> Double {
        ((y * KeepsakeFormat.scale).rounded() + 0.5) / KeepsakeFormat.scale
    }

    /// `y` on the 3x pixel grid.
    public static func toPixel(_ y: Double) -> Double {
        (y * KeepsakeFormat.scale).rounded() / KeepsakeFormat.scale
    }

    /// `y` on the 3x pixel grid, never above it, so rounding `y` never cuts
    /// short a clear space measured down to it. That holds only if the space
    /// was measured from the ink as drawn: `Flow` takes the words' ink from
    /// their rounded baselines, which can sit up to a sixth of a point below
    /// the unrounded ones.
    public static func upToPixel(_ y: Double) -> Double {
        (y * KeepsakeFormat.scale - 1e-9).rounded(.up) / KeepsakeFormat.scale
    }
}

// MARK: - Styles and measuring

/// A line's face, size and tracking: what the app measures and draws it with.
public struct CardStyle: Hashable, Sendable {
    public enum Face: Hashable, Sendable {
        /// Suffix Semibold caps, upper-cased, figures in Charter Bold.
        case caps
        /// Suffix Semibold.
        case title
        /// Suffix Italic.
        case italic
        /// Charter Regular.
        case figures
        /// The system's sans (Google's credit in words).
        case sans
    }

    public var face: Face
    public var size: Double
    /// Points between letters.
    public var tracking: Double

    public init(_ face: Face, size: Double, tracking: Double) {
        self.face = face
        self.size = size
        self.tracking = tracking
    }

    /// The same face, `scale` times the size and tracking.
    public func scaled(_ scale: Double) -> CardStyle {
        CardStyle(face, size: size * scale, tracking: tracking * scale)
    }
}

/// A line's ink, in points: how far it reaches above and below its baseline,
/// and how wide it is.
public struct CardInk: Hashable, Sendable {
    public var ascent: Double
    public var descent: Double
    public var width: Double

    public init(ascent: Double, descent: Double, width: Double) {
        self.ascent = ascent
        self.descent = descent
        self.width = width
    }
}

/// How the app measures a line, with the faces it draws it in.
public protocol CardMeasure {
    /// The line's advance, without the tracking after its last letter.
    func width(_ text: String, _ style: CardStyle) -> Double
    /// The line's ink.
    func ink(_ text: String, _ style: CardStyle) -> CardInk
}

// MARK: - Titles

/// How a title, a rank or a pub's name is set: one size, broken by rule,
/// never shrunk unless a line can't fit. In order:
/// 1. If it fits the measure, one line.
/// 2. A name that opens with "The" puts "The" on a small italic line above,
///    and the rest is set by these rules.
/// 3. If it misses by 8% or less, one line at that scale ("Chief Petty Officer").
/// 4. Stories only: a joining word, "and" or "&", gets a small italic line of
///    its own between the halves, if both fit at 0.94 or more. Never the first
///    or last word. (docs/cards.md, critique item 8: the spec's longer list
///    split set phrases, "Boxing / the / Compass".)
/// 5. Two lines balanced by width, down to 0.6, judged on the most balanced
///    break. A break that leaves no article, preposition or conjunction at a
///    line's end ("Boxing / the Compass", not "Boxing the / Compass") is taken
///    over the most balanced one if it costs 3% of the scale or less and
///    doesn't take the title under 0.6 when the balanced break was over it.
/// 6. Past that, three balanced lines, at whatever scale fits, by the same
///    preference, if they come out larger than the balanced two.
/// The returned lines at the returned scale always fit the measure.
public enum CardTitle {
    public enum Run: Hashable, Sendable {
        /// The title's own size, × the scale.
        case big(String)
        /// A small italic line: "The", or a joining word.
        case small(String)

        public var text: String {
            switch self {
            case .big(let t), .small(let t): t
            }
        }

        public var isBig: Bool {
            if case .big = self { return true }
            return false
        }
    }

    /// The words that get a small line of their own on a story.
    public static let joins: Set<String> = ["and", "&"]

    /// Words a display line shouldn't end on: each belongs with what follows
    /// it. Claude's default.
    public static let weakEnds: Set<String> = ["the", "a", "an", "of", "and", "&", "to", "at", "in", "on", "by", "for", "with", "or"]

    /// The most a sounder break may cost: 3% of the scale. Claude's default.
    static let soundBreakCost = 0.97

    /// `width` is a line's width in the title's style at scale 1.
    public static func runs(_ title: String, story: Bool, measure: Double,
                            nearFit: Double = 0.92, joinFit: Double = 0.94, floor: Double = 0.6,
                            width: (String) -> Double) -> (runs: [Run], scale: Double) {
        let words = title.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard !words.isEmpty else { return ([], 1) }
        let line = words.joined(separator: " ")
        let full = width(line)
        if full <= measure { return ([.big(line)], 1) }
        if words.count > 1, words[0] == "The" {
            let rest = runs(words.dropFirst().joined(separator: " "), story: story, measure: measure,
                            nearFit: nearFit, joinFit: joinFit, floor: floor, width: width)
            return ([.small("The")] + rest.runs, rest.scale)
        }
        let fit = measure / full
        if fit >= nearFit || words.count == 1 { return ([.big(line)], fit) }
        func joined(_ part: ArraySlice<String>) -> String { part.joined(separator: " ") }
        if story && words.count > 2 {
            for i in 1..<(words.count - 1) where joins.contains(words[i].lowercased()) {
                let a = joined(words[..<i]), b = joined(words[(i + 1)...])
                let scale = min(1, measure / max(width(a), width(b)))
                if scale >= joinFit { return ([.big(a), .small(words[i]), .big(b)], scale) }
            }
        }
        func weak(_ word: String) -> Bool { weakEnds.contains(word.lowercased()) }
        func scale(_ widest: Double) -> Double { min(1, measure / widest) }
        var balanced: (lines: [String], widest: Double)?
        var soundTwo: (lines: [String], widest: Double)?
        for i in 1..<words.count {
            let a = joined(words[..<i]), b = joined(words[i...])
            let widest = max(width(a), width(b))
            if balanced == nil || widest < balanced!.widest { balanced = ([a, b], widest) }
            if !weak(words[i - 1]), soundTwo == nil || widest < soundTwo!.widest { soundTwo = ([a, b], widest) }
        }
        // The floor, and whether three lines do better, are judged on the
        // balanced break, so preferring a sound one never sends a title to
        // three lines; a sound break takes the title under the floor only
        // when the balanced one was under it too.
        let balancedScale = scale(balanced!.widest)
        var two = balanced!
        if let soundTwo {
            let soundScale = scale(soundTwo.widest)
            if soundScale >= balancedScale * soundBreakCost, soundScale >= floor || balancedScale < floor { two = soundTwo }
        }
        let twoScale = scale(two.widest)
        if balancedScale >= floor || words.count < 3 { return (two.lines.map(Run.big), twoScale) }
        var three: (lines: [String], widest: Double)?
        var soundThree: (lines: [String], widest: Double)?
        for i in 1..<(words.count - 1) {
            for j in (i + 1)..<words.count {
                let parts = [joined(words[..<i]), joined(words[i..<j]), joined(words[j...])]
                let widest = parts.map(width).max()!
                if three == nil || widest < three!.widest { three = (parts, widest) }
                if !weak(words[i - 1]), !weak(words[j - 1]), soundThree == nil || widest < soundThree!.widest {
                    soundThree = (parts, widest)
                }
            }
        }
        if let soundThree, scale(soundThree.widest) >= scale(three!.widest) * soundBreakCost { three = soundThree }
        let threeScale = scale(three!.widest)
        return threeScale > balancedScale ? (three!.lines.map(Run.big), threeScale) : (two.lines.map(Run.big), twoScale)
    }
}

// MARK: - Balanced lines

/// A paragraph broken at the narrowest width that needs no more lines than
/// the measure would: lines of even length, and no last line left with one
/// word. The app draws each line as its own line, so what's drawn is what
/// was measured. (`Balanced` in the app does the same for SwiftUI's own
/// wrapping, elsewhere.)
public enum CardBreak {
    /// `width` is a line's width in its style.
    public static func balanced(_ text: String, measure: Double, width: (String) -> Double) -> [String] {
        let words = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard !words.isEmpty else { return [] }
        let count = greedy(words, within: measure, width: width).count
        if count == 1 { return [words.joined(separator: " ")] }
        var low = measure * 0.4, high = measure
        for _ in 0..<12 {
            let middle = (low + high) / 2
            if greedy(words, within: middle, width: width).count <= count { high = middle } else { low = middle }
        }
        return greedy(words, within: high, width: width)
    }

    /// Lines filled one word at a time; a word wider than the limit has a line to itself.
    static func greedy(_ words: [String], within limit: Double, width: (String) -> Double) -> [String] {
        var lines: [String] = []
        var current = ""
        for word in words {
            let next = current.isEmpty ? word : current + " " + word
            if current.isEmpty || width(next) <= limit {
                current = next
            } else {
                lines.append(current)
                current = word
            }
        }
        if !current.isEmpty { lines.append(current) }
        return lines
    }
}

// MARK: - The plan

/// A pin's form, as far as the card cares: the ring behind it, or none.
public enum CardPinForm: Hashable, Sendable {
    case roundel, shield, lozenge, star
}

/// Where everything on one card sits, in points from its top left: what the
/// app draws. Words by their baselines; pictures by their centres.
public struct CardPlan: Hashable, Sendable {
    /// What a line is, so the app can colour it.
    public enum Role: Hashable, Sendable {
        /// The caps over the picture, in brass.
        case header
        /// The sign-off, in sea grey.
        case signOff
        /// A title line, in ivory.
        case title
        /// "The" or a joining word, ivory at 82%.
        case smallItalic
        /// A citation's line, ivory at 82%.
        case italic
        /// The pub line, the Rendezvous's address: caps in ivory at 86%.
        case pubLine
        /// The record's figures, ivory, and their units, caps in sea grey.
        case figure
        case unit
        /// "Commissioned 2026" under the sign-off, in sea grey.
        case commissioned
        /// The paper's kind (caps), body (italic, rose) and rank, in ink.
        case paperKind
        case paperBody
        case paperRank
    }

    public struct Line: Hashable, Sendable {
        public var text: String
        public var style: CardStyle
        public var role: Role
        public var baseline: Double
        /// The line's centre.
        public var x: Double
    }

    /// A horizontal rule: its height (on a pixel's middle) and its pieces.
    public struct Rule: Hashable, Sendable {
        public struct Piece: Hashable, Sendable {
            public var from: Double
            public var to: Double
        }
        public var y: Double
        public var pieces: [Piece]
    }

    /// The hero: a pin's frame, or a compass's diameter, centred on the axis at `y`.
    public struct Hero: Hashable, Sendable {
        public var y: Double
        public var size: Double
    }

    /// The printed rose ring: outer circle, and for shields and lozenges an inner
    /// circle and ticks every 5°; a roundel keeps the outer circle and the ticks
    /// every 10° and 30° (docs/cards.md, critique item 9: four concentric
    /// circles read as a dial).
    public struct Ring: Hashable, Sendable {
        public var y: Double
        public var radius: Double
        public var inner: Double?
        public var fiveDegreeTicks: Bool
    }

    /// The compass's parallel: from the rules' ends to `gap` either side of the axis.
    public struct Parallel: Hashable, Sendable {
        public var y: Double
        public var gap: Double
    }

    /// The Rendezvous's bearing: a fix (a ring at `fix`) and a line from `from` down to `to`.
    public struct Bearing: Hashable, Sendable {
        public var fix: Double
        public var radius: Double
        public var from: Double
        public var to: Double
    }

    /// The record's divider between its figures, on the axis.
    public struct Divider: Hashable, Sendable {
        public var top: Double
        public var bottom: Double
    }

    /// One of the record's pins: which one (its place in the earned order) and where.
    public struct PinSlot: Hashable, Sendable {
        public var index: Int
        public var x: Double
        public var y: Double
        public var frame: Double
    }

    /// The promotion's paper: its rectangle, its scale against the story's
    /// paper, and what's on it (its words are lines of the plan).
    public struct Paper: Hashable, Sendable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var scale: Double
        /// The neatline: outer and inner rules, inset from the paper's edge, and their widths.
        public var neatline: (outer: Double, inner: Double, outerWidth: Double, innerWidth: Double) {
            (11 * scale, 14 * scale, 1 * scale, 1.0 / 3.0)
        }
        /// The insignia's centre and frame.
        public var insignia: Hero
        /// The rule under the rank: its height and length.
        public var rule: (y: Double, width: Double) { (ruleY, 60 * scale) }
        public var ruleY: Double
        /// The seal's centre and frame.
        public var seal: Hero
    }

    /// Google's credit, centred on the axis directly under the Google content
    /// it credits: the logo's top and height (the words, without the logo).
    public struct Credit: Hashable, Sendable {
        public var text: String
        public var top: Double
        public var height: Double
    }

    public var format: KeepsakeFormat
    public var lines: [Line] = []
    /// The title rule and the imprint rule.
    public var rules: [Rule] = []
    /// The lubber mark's top, on pin cards.
    public var lubberTop: Double?
    public var hero: Hero?
    public var ring: Ring?
    public var parallel: Parallel?
    public var bearing: Bearing?
    public var divider: Divider?
    public var pins: [PinSlot] = []
    public var paper: Paper?
    public var credit: Credit?
    /// The height of the ground's light: the hero's centre, or near it.
    public var lightY: Double = 0

    init(format: KeepsakeFormat) { self.format = format }
}

extension CardPlan {
    /// A pin's card: the header, the lubber mark, the pin on its ring, the
    /// title, the citation, the pub when named with Google's credit directly
    /// under it for a Google pub, and the sign-off.
    public static func pin(_ words: CardLines, form: CardPinForm, format: KeepsakeFormat, measure m: some CardMeasure) -> CardPlan {
        let k = CardMetrics(format)
        var plan = CardPlan(format: format)
        plan.frame(label: words.label, signOff: words.serial, k, m)
        plan.lubberTop = k.lubberTop

        var flow = Flow()
        let title = flow.title(words.title, at: 0, k, m)
        var last = title.last
        if let body = words.body {
            let lines = CardBreak.balanced(body, measure: k.italicMeasure) { m.width($0, k.italic) }
            last = flow.lines(lines, style: k.italic, role: .italic, from: last + k.italicDrop, advance: k.italicAdvance, k, m)
        }
        if let pub = words.pubLine {
            var lines = [pub]
            if m.width(pub, k.caps) > k.measure {
                lines = CardBreak.balanced(pub, measure: k.measure) { m.width($0, k.caps) }
            }
            last = flow.lines(lines, style: k.caps, role: .pubLine, from: last + k.capsDrop, advance: k.capsAdvance, k, m)
        }
        // Google's credit directly under the pub line, the Google content it credits.
        let creditTop = words.credit == nil ? nil : flow.credit(k)
        let shift = plan.settle(&flow, k, m)
        if let text = words.credit, let top = creditTop {
            plan.credit = Credit(text: text, top: CardMetrics.upToPixel(top + shift), height: k.creditHeight)
        }

        let bottom = title.inkTop + shift - k.heroGap
        let zone = max(0, bottom - k.heroTop)
        let star = form == .star
        let extent = min(zone, star ? k.pinFrameMax * k.starExtent : k.pinFrameMax * 2 * k.ringRadius)
        let size = star ? extent / k.starExtent : extent / (2 * k.ringRadius)
        let y = k.heroTop + zone / 2
        plan.hero = Hero(y: y, size: size)
        if !star {
            plan.ring = Ring(y: y, radius: extent / 2, inner: form == .roundel ? nil : extent / 2 - k.ringInset,
                             fiveDegreeTicks: form != .roundel)
        }
        plan.lightY = y
        return plan
    }

    /// The service record: the header, the compass, the rank, the figures,
    /// stories' row of every earned pin, the sign-off and under it the year
    /// the compass was commissioned. No lubber mark: the bezel has its own.
    public static func serviceRecord(_ words: CardLines, pins: Int, format: KeepsakeFormat, measure m: some CardMeasure) -> CardPlan {
        let k = CardMetrics(format)
        var plan = CardPlan(format: format)
        plan.frame(label: words.label, signOff: words.serial, k, m)
        if let year = words.footnote {
            plan.lines.append(Line(text: year, style: k.commissioned, role: .commissioned, baseline: k.commissionedBaseline, x: k.axis))
        }

        var flow = Flow()
        let title = flow.title(words.title, at: 0, k, m)
        let figures = title.last + k.figureDrop
        let units = figures + k.unitDrop
        for (i, figure) in words.figures.prefix(2).enumerated() {
            let x = k.axis + (i == 0 ? -1 : 1) * k.columnWidth / 2
            flow.add(Line(text: "\(figure.value)", style: k.figures, role: .figure, baseline: figures, x: x), m)
            flow.add(Line(text: figure.unit, style: k.caps, role: .unit, baseline: units, x: x), m)
        }
        var rows: [Int] = []
        if format == .story && pins > 0 {
            let n = min(12, pins)
            rows = n <= 7 ? [n] : [(n + 1) / 2, n / 2]
            let frame = rows.count == 1 ? 36.0 : 32.0
            let pitch = rows.count == 1 ? (n <= 5 ? 48.0 : 42.0) : 40.0
            let step = 36.0
            let top = units + k.pinRowGap
            var index = 0
            for (r, count) in rows.enumerated() {
                let x0 = k.axis - Double(count - 1) * pitch / 2
                for c in 0..<count {
                    plan.pins.append(PinSlot(index: index, x: x0 + Double(c) * pitch, y: top + frame / 2 + Double(r) * step, frame: frame))
                    index += 1
                }
            }
            // The pins' ink, with their shadows, reaches 0.95 of the frame.
            flow.bottom = max(flow.bottom, top + 0.95 * frame + Double(rows.count - 1) * step)
        }
        let shift = plan.settle(&flow, k, m)
        for i in plan.pins.indices { plan.pins[i].y = CardMetrics.toPixel(plan.pins[i].y + shift) }
        if words.figures.count > 1 {
            plan.divider = Divider(top: CardMetrics.toPixel(figures + shift - 0.7 * k.figures.size - 2),
                                   bottom: CardMetrics.toPixel(units + shift + 3))
        }

        let bottom = title.inkTop + shift - k.heroGap
        let zone = max(0, bottom - k.heroTop)
        let size = min(k.recordCompassMax, zone)
        let y = k.heroTop + zone / 2
        plan.hero = Hero(y: y, size: size)
        plan.parallel = Parallel(y: CardMetrics.onPixel(y), gap: size / 2 + k.parallelGap)
        plan.lightY = y
        return plan
    }

    /// The Rendezvous: the header, the pub's name, its address on a caps line,
    /// Google's credit directly under the address for a Google pub (the name
    /// and the address are Google's), the bearing from a fix under them down
    /// to the compass's own lubber mark, the compass with its needle straight
    /// up, and the sign-off ("Binnacle").
    public static func rendezvous(_ r: Rendezvous, format: KeepsakeFormat, measure m: some CardMeasure) -> CardPlan {
        let k = CardMetrics(format)
        var plan = CardPlan(format: format)
        plan.frame(label: r.label, signOff: r.signOff, k, m)

        var flow = Flow()
        let (runs, _) = CardTitle.runs(r.name, story: format == .story, measure: k.measure,
                                       nearFit: k.titleNearFit, joinFit: k.titleJoinFit, floor: k.titleFloor) { m.width($0, k.title()) }
        let first = runs.first.map { $0.isBig ? k.nameFirst : k.nameFirstAfterThe } ?? k.nameFirst
        let name = flow.title(r.name, at: first, k, m)
        if let address = r.addressLine {
            var lines = [address]
            if m.width(address, k.caps) > k.measure {
                // Street over town; either still too long is balanced on its own.
                lines = [r.street, r.town].compactMap { $0 }.flatMap { part in
                    m.width(part, k.caps) > k.measure ? CardBreak.balanced(part, measure: k.measure) { m.width($0, k.caps) } : [part]
                }
            }
            _ = flow.lines(lines, style: k.caps, role: .pubLine, from: name.last + k.addressDrop, advance: k.capsAdvance, k, m)
        }
        // Google's credit directly under the address (or the name, with no
        // address): the bearing's fix goes under it.
        if let attribution = r.attribution {
            plan.credit = Credit(text: attribution, top: CardMetrics.upToPixel(flow.credit(k)), height: k.creditHeight)
        }
        for line in flow.lines { plan.lines.append(line.rounded) }

        let capTop = k.foot - m.ink("H", k.caps).ascent
        let fix = CardMetrics.toPixel(flow.bottom + k.fixDrop)
        let foot = capTop - k.flowGap - k.compassLift
        // The compass gives first, down to its floor; past that, the bearing.
        let limits = k.rendezvousCompass
        let size = max(limits.floor, min(limits.max, foot - (fix + k.bearingMin)))
        let y = foot - size / 2
        plan.hero = Hero(y: y, size: size)
        plan.bearing = Bearing(fix: fix, radius: k.fixRadius, from: fix + k.fixRadius + k.hairline, to: y - size / 2 + k.bearingInset)
        plan.parallel = Parallel(y: CardMetrics.onPixel(y), gap: size / 2 + k.parallelGap)
        plan.lightY = y - size / 4
        return plan
    }

    /// The promotion: the paper alone (no header; its kind opens the card),
    /// at its stock's own colour, and the sign-off under it. The paper's
    /// insignia, kind, body, rank, rule and seal, scaled with the paper.
    public static func promotion(_ words: CardLines, format: KeepsakeFormat, measure m: some CardMeasure) -> CardPlan {
        let k = CardMetrics(format)
        var plan = CardPlan(format: format)
        plan.frame(label: nil, signOff: words.serial, k, m)

        let (w, h) = k.paperSize
        let s = w / 288
        let top = k.paperTop
        func y(_ v: Double) -> Double { CardMetrics.toPixel(top + v * s) }
        if let kind = words.kind {
            plan.lines.append(Line(text: kind, style: k.caps.scaled(s), role: .paperKind, baseline: y(115), x: k.axis))
        }
        var last = top + 144 * s
        if let body = words.body {
            let style = CardStyle(.italic, size: 15 * s, tracking: 0)
            let lines = CardBreak.balanced(body, measure: 220 * s) { m.width($0, style) }
            for (i, line) in lines.enumerated() {
                last = top + (144 + 20 * Double(i)) * s
                plan.lines.append(Line(text: line, style: style, role: .paperBody, baseline: CardMetrics.toPixel(last), x: k.axis))
            }
        }
        // The rank on one line, at the size that fits, measured and drawn alike
        // (docs/cards.md, critique item G): down to 0.7 ("Chief Petty Officer", about 0.8).
        let rankStyle = CardStyle(.title, size: 36 * s, tracking: -0.005 * 36 * s)
        let fit = min(1, 226.7 * s / max(1, m.width(words.title, rankStyle)))
        let rankBaseline = CardMetrics.toPixel(last + 44 * s)
        plan.lines.append(Line(text: words.title, style: rankStyle.scaled(max(0.7, fit)), role: .paperRank, baseline: rankBaseline, x: k.axis))
        plan.paper = Paper(x: k.axis - w / 2, y: top, width: w, height: h, scale: s,
                           insignia: Hero(y: top + 60 * s, size: 64 * s),
                           ruleY: CardMetrics.onPixel(rankBaseline + 20 * s),
                           seal: Hero(y: top + h - 75 * s, size: 76 * s))
        plan.lightY = top + 0.4 * h
        return plan
    }
}

// MARK: - Building a plan

extension CardPlan {
    /// The header with its title rule, and the sign-off with its imprint rule.
    fileprivate mutating func frame(label: String?, signOff: String, _ k: CardMetrics, _ m: some CardMeasure) {
        let capHeight = m.ink("H", k.caps).ascent
        if let label {
            lines.append(Line(text: label, style: k.caps, role: .header, baseline: k.head, x: k.axis))
            rules.append(Self.rule(at: k.head - capHeight / 2, around: m.ink(label, k.caps).width, k))
        }
        lines.append(Line(text: signOff, style: k.caps, role: .signOff, baseline: k.foot, x: k.axis))
        rules.append(Self.rule(at: k.foot - capHeight / 2, around: m.ink(signOff, k.caps).width, k))
    }

    /// A rule through the middle of a caps line, broken `ruleBreak` either side of its ink.
    static func rule(at y: Double, around inkWidth: Double, _ k: CardMetrics) -> Rule {
        let left = k.axis - inkWidth / 2 - k.ruleBreak, right = k.axis + inkWidth / 2 + k.ruleBreak
        var pieces: [Rule.Piece] = []
        if left > k.ruleLeft { pieces.append(.init(from: k.ruleLeft, to: left)) }
        if right < k.ruleRight { pieces.append(.init(from: right, to: k.ruleRight)) }
        return Rule(y: CardMetrics.onPixel(y), pieces: pieces)
    }

    /// Moves the flow down so its last ink sits `flowGap` above the sign-off's
    /// cap top, and adds its lines. Returns how far it moved.
    fileprivate mutating func settle(_ flow: inout Flow, _ k: CardMetrics, _ m: some CardMeasure) -> Double {
        let capTop = k.foot - m.ink("H", k.caps).ascent
        let shift = CardMetrics.toPixel(capTop - k.flowGap - flow.bottom)
        for line in flow.lines {
            // Rounded where `Flow` measured it, then moved by whole pixels.
            var moved = line.rounded
            moved.baseline += shift
            lines.append(moved.rounded)
        }
        return shift
    }
}

extension CardPlan.Line {
    /// On the 3x pixel grid.
    var rounded: CardPlan.Line {
        var line = self
        line.baseline = CardMetrics.toPixel(baseline)
        return line
    }
}

/// The words under the hero, laid baseline to baseline from wherever they
/// start; then moved as one.
private struct Flow {
    var lines: [CardPlan.Line] = []
    /// The lowest ink so far.
    var bottom = -Double.infinity

    /// The ink is measured from the baseline the line is drawn at, on the 3x
    /// grid (`CardPlan.Line.rounded`), so a clear space laid under it (Google's
    /// 10 pt) is never cut short by the line's rounding. A pin card's flow is
    /// later moved by whole pixels (`settle`), after the same rounding.
    mutating func add(_ line: CardPlan.Line, _ m: some CardMeasure) {
        lines.append(line)
        bottom = max(bottom, CardMetrics.toPixel(line.baseline) + m.ink(line.text, line.style).descent)
    }

    /// Room for Google's credit under the lowest ink so far: `creditGap` clear
    /// above it, `creditHeight` of logo, `creditClearBelow` clear under it.
    /// Returns the logo's top.
    mutating func credit(_ k: CardMetrics) -> Double {
        let top = bottom + k.creditGap
        bottom = top + k.creditHeight + k.creditClearBelow
        return top
    }

    /// Lines of one style, `advance` apart from `from`; returns the last baseline.
    mutating func lines(_ texts: [String], style: CardStyle, role: CardPlan.Role, from: Double, advance: Double,
                        _ k: CardMetrics, _ m: some CardMeasure) -> Double {
        var y = from
        for (i, text) in texts.enumerated() {
            y = from + Double(i) * advance
            add(CardPlan.Line(text: text, style: style, role: role, baseline: y, x: k.axis), m)
        }
        return y
    }

    /// A title by `CardTitle`'s rule, its first baseline at `y`: its lines'
    /// last baseline and its first ink's top.
    mutating func title(_ title: String, at y: Double, _ k: CardMetrics, _ m: some CardMeasure) -> (last: Double, inkTop: Double) {
        let (runs, scale) = CardTitle.runs(title, story: k.format == .story, measure: k.measure,
                                           nearFit: k.titleNearFit, joinFit: k.titleJoinFit, floor: k.titleFloor) { m.width($0, k.title()) }
        var baseline = y
        var inkTop = y
        var previous: CardTitle.Run?
        for (i, run) in runs.enumerated() {
            if let previous {
                let a = k.titleAdvance
                let step = previous.isBig && run.isBig ? a.bigToBig : previous.isBig ? a.bigToSmall : a.smallToBig
                baseline += step * k.titleSize * scale
            }
            let style = run.isBig ? k.title(scale) : k.smallItalic
            add(CardPlan.Line(text: run.text, style: style, role: run.isBig ? .title : .smallItalic, baseline: baseline, x: k.axis), m)
            if i == 0 { inkTop = baseline - m.ink(run.text, style).ascent }
            previous = run
        }
        return (baseline, inkTop)
    }
}
