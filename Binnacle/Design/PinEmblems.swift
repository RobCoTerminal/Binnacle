import SwiftUI
import BinnacleCore

/// What's struck on each pin, the binnacle pressed into sealed orders' wax,
/// and the rank's anchor. Each is one silhouette on the 100-unit grid the
/// board's marks use, with thin cuts where an engraver would cut a line, so
/// the switches and the pins read as one hand. Code-drawn stand-ins until the
/// engraver's artwork replaces them (`docs/engraver-brief.md`, where the
/// geometry is written out step by step, as it is here and in
/// `design/emblems.js`).
enum Emblem: Hashable, CaseIterable, Sendable {
    case firstWatch, chartedWaters, oldHand, shoreLeave, overland, boxingTheCompass
    case allWeathers, courtesyFlag, northernWaters, scapaFlow, sixtyNorth, arcticCircle
    /// The binnacle that sealed orders are pressed with.
    case sealMatrix
    /// The rank's mark, `AnchorShape`.
    case anchor

    init(_ badge: BadgeID) {
        switch badge {
        case .firstWatch: self = .firstWatch
        case .chartedWaters: self = .chartedWaters
        case .oldHand: self = .oldHand
        case .shoreLeave: self = .shoreLeave
        case .overland: self = .overland
        case .boxingTheCompass: self = .boxingTheCompass
        case .allWeathers: self = .allWeathers
        case .courtesyFlag: self = .courtesyFlag
        case .northernWaters: self = .northernWaters
        case .scapaFlow: self = .scapaFlow
        case .sixtyNorth: self = .sixtyNorth
        case .arcticCircle: self = .arcticCircle
        }
    }

    /// The emblem fitted to `rect` as `Grid` fits the board's marks: 100 units
    /// to the shorter side, centred.
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 100
        let place = CGAffineTransform(translationX: rect.midX - 50 * s, y: rect.midY - 50 * s).scaledBy(x: s, y: s)
        return (Self.unit[self] ?? Path()).applying(place)
    }

    /// Every emblem on the bare grid, built once: the boolean steps are the
    /// costly part, and the pins only scale the result.
    private static let unit: [Emblem: Path] = Dictionary(uniqueKeysWithValues: allCases.map { ($0, $0.build()) })

    private func build() -> Path {
        var e = Etching()
        switch self {
        case .firstWatch:
            // A ship's bell under a crescent moon.
            e.add(.rrect(38.5, 9, 11, 12, 4))
            e.cut(.circle(44, 14.5, 2.4))
            e.add(.svg("M 30 34 C 30 24 36 19 44 19 C 52 19 58 24 58 34 L 59.5 56 C 60.5 64 64 69 70 71 L 70 77 L 18 77 L 18 71 C 24 69 27.5 64 28.5 56 Z"))
            e.add(.circle(44, 84, 5))
            e.cut(.rect(16, 36, 46, 2.6))
            e.cut(.rect(16, 65, 58, 2.6))
            e.add(.circle(77, 22, 12.5))
            e.cut(.circle(83, 17.5, 11))

        case .chartedWaters:
            // A pair of chart dividers.
            e.add(.polygon([(39.5, 16), (53.5, 21), (27.5, 84), (24, 93), (22.5, 84)]))
            e.add(.polygon([(60.5, 16), (46.5, 21), (72.5, 84), (76, 93), (77.5, 84)]))
            e.add(.circle(50, 15, 10))
            e.cut(.circle(50, 15, 3.4))
            e.cut(.stroke("M 45 27 L 30 66", 2))
            e.cut(.stroke("M 55 27 L 70 66", 2))
            e.cut(.rect(18, 75, 64, 2.4))

        case .oldHand:
            // A sextant: the frame and its graduated arc, the index arm from the
            // pivot to the arc, the index mirror over the pivot, the horizon
            // mirror on the frame and the telescope that looks into it.
            e.add(.svg("M 10.3 74.9 C 34.3 91 65.7 91 89.7 74.9 L 83.3 65.3 C 63.2 78.9 36.8 78.9 16.7 65.3 Z"))
            e.add(.stroke("M 50 16 L 16.2 68", 6.4))
            e.add(.stroke("M 50 16 L 83.8 68", 6.4))
            e.add(.stroke("M 29.3 47.9 C 41.9 56 58.1 56 70.7 47.9", 4))
            e.cut(.stroke("M 16 72.6 C 36.9 85.1 63.1 85.1 84 72.6", 1.6))
            e.cut(.stroke("M 20.8 76.2 L 19.4 78.6 M 31.4 81.2 L 30.6 83.8 M 42.6 83.4 L 42.3 86.2 M 57.4 83.4 L 57.7 86.2 M 68.6 81.2 L 69.4 83.8 M 79.2 76.2 L 80.6 78.6", 1.6))
            e.add(.stroke("M 50 16 L 65.2 87.4", 5.4))
            e.add(.polygon([(58.5, 72.9), (65.4, 71.4), (69.9, 87.8), (61, 89.7)]))
            e.add(.circle(50, 16, 7))
            e.cut(.circle(50, 16, 2.6))
            e.add(.rrect(41, 1.5, 18, 8.5, 1.5))
            // The telescope runs in front of the frame and the arm, with a gap round it.
            e.cut(.rrect(38.5, 32.5, 50, 16, 3))
            e.add(.rrect(42, 36, 34, 9, 2.5))
            e.add(.rrect(74.5, 34, 11, 13, 2.5))
            e.add(.rrect(28.5, 30.5, 8, 20, 1.5))
            e.cut(.stroke("M 32.5 34 L 32.5 47", 1.6))

        case .shoreLeave:
            // A quayside bollard with a line made fast in a figure of eight.
            e.add(.rrect(14, 73, 72, 9, 2))
            e.add(.rect(25, 38, 14, 35))
            e.add(.rrect(22, 31, 20, 8, 3.5))
            e.add(.rect(61, 38, 14, 35))
            e.add(.rrect(58, 31, 20, 8, 3.5))
            e.cut(.rect(14, 71.6, 72, 1.6))
            // The line that runs over the other carries a gap round it, so the crossing reads.
            e.cut(.stroke("M 39 47 L 61 60", 9, cap: .butt))
            e.add(.stroke("M 39 47 L 61 60", 5, cap: .butt))
            e.cut(.stroke("M 6 80 Q 9 62 24 60 L 39 60 L 61 47 L 76 47", 9))
            e.add(.stroke("M 6 80 Q 9 62 24 60 L 39 60 L 61 47 L 76 47", 5))

        case .overland:
            // A cairn on the brow of a hill, and the path that winds up the
            // hillside to it. The path starts inside the hill, so the hill
            // stays one piece, and breaks into two dots below the cairn.
            e.add(.svg("M 3 84 C 8 72 16 58 26 53.6 C 36 50.6 54 50.6 66 54 C 78 57.5 89 65 95 76 C 97.5 80.5 97 84.5 94 85.5 C 66 89.5 30 89.5 6 88 C 3.5 87.7 2.5 86 3 84 Z"))
            e.cut(.svg("M 36.5 85.3 C 44 84.2 51.5 83.5 58.8 81.5 C 64.3 80 71.6 78.1 73.3 72.7 C 74.6 68.7 66.2 67.8 63.2 64.8 C 62.3 63.9 61.9 62.5 61.4 61.2 Q 60.1 60.2 59.6 61.8 C 60.1 63.6 59.5 65.9 60.8 67.2 C 62.9 69.3 69.6 68.4 68.7 71.3 C 67.5 75.2 61.1 74.4 57.2 75.5 C 50.2 77.4 42.7 76.8 35.5 77.7 Q 39.6 80.8 36.5 85.3 Z"))
            e.cut(.circle(61.2, 58.2, 0.9))
            e.cut(.circle(62.4, 55.4, 0.9))
            // The gap under the cairn.
            e.cut(.stroke("M 19 52.2 L 74 52.2", 2.4, cap: .butt))
            // The stones: rough, of different sizes, laid dry and not in
            // courses, each with a 1.6 gap round it.
            e.add(.svg("M 21.6 49.8 Q 21 47.2 23.5 46 Q 24.1 44.9 25.3 44.7 L 28.5 44.1 Q 29.8 43.9 29.8 45.2 L 30.1 49.7 Q 30.2 51 28.9 51 L 22.3 51 Q 21 51 21.6 49.8 Z"))
            e.add(.svg("M 31.7 49.7 L 31.4 44.5 Q 31.3 43.2 32 42.1 L 33.7 39.4 Q 34.4 38.4 35.7 38.5 L 41 39.1 Q 42.3 39.2 42.5 40.5 L 44 49.7 Q 44.2 51 42.9 51 L 33.1 51 Q 31.8 51 31.7 49.7 Z"))
            e.add(.svg("M 45.6 49.7 L 44.3 41.3 Q 44 40 45.2 40.6 L 47.8 42 Q 48.9 42.6 49.6 43.7 L 53.4 49.9 Q 54.1 51 52.8 51 L 47.1 51 Q 45.8 51 45.6 49.7 Z"))
            e.add(.svg("M 55.3 49.9 L 51.5 43.7 Q 50.8 42.6 52.1 42.3 L 58.7 41.1 Q 59.9 40.8 61.2 41.3 L 67.7 43.6 Q 68.9 44 69.5 45.2 Q 72 46.8 71.5 49.8 Q 72 51 70.7 51 L 57.2 51 Q 55.9 51 55.3 49.9 Z"))
            e.add(.svg("M 25.6 42 Q 25.3 38.9 28 37.4 Q 28.6 36.2 29.8 36.7 L 31.6 37.4 Q 32.8 37.9 32.1 39 L 30.7 41.2 Q 30 42.3 28.7 42.5 L 26.3 42.9 Q 25 43.1 25.6 42 Z"))
            e.add(.svg("M 44.2 36.8 L 44.8 33.8 Q 45.1 32.5 46.4 32.8 L 54.3 34.9 Q 55.5 35.2 56.3 36.3 L 57.8 38.4 Q 58.6 39.5 57.3 39.7 L 50.9 40.9 Q 49.6 41.2 48.5 40.5 L 45.1 38.7 Q 43.9 38.1 44.2 36.8 Z"))
            e.add(.svg("M 59.7 38.3 L 58.4 36.4 Q 57.6 35.4 58.9 35.5 L 63.6 35.7 Q 64.9 35.8 65.5 37 Q 68 38.1 67.4 40.8 Q 68 42 66.8 41.5 L 61.7 39.8 Q 60.5 39.3 59.7 38.3 Z"))
            e.add(.svg("M 30 33.6 Q 29.7 30.6 32.4 29.1 Q 33 28 34.2 27.6 L 38.4 26.3 Q 39.7 25.9 40.4 27 L 42.9 30.6 Q 43.6 31.7 43.4 32.9 L 42.6 36.4 Q 42.4 37.6 41.1 37.5 L 35.5 36.9 Q 34.2 36.7 33 36.2 L 30.6 35.3 Q 29.4 34.8 30 33.6 Z"))
            e.add(.svg("M 44.2 29.7 L 42.2 26.7 Q 41.4 25.7 42.7 25.5 L 48 25 Q 49.3 24.8 50.4 25.5 L 53.6 27.3 Q 54.7 28 54.8 29.3 L 55 32.1 Q 55.1 33.4 53.9 33.1 L 46.2 31.1 Q 45 30.8 44.2 29.7 Z"))
            e.add(.svg("M 56.7 32.4 L 56.4 29.5 Q 56.4 28.2 57.6 28.1 L 59.6 27.9 Q 60.9 27.8 61.5 28.9 Q 64 30.2 63.5 33 Q 64.1 34.2 62.8 34.1 L 58 33.8 Q 56.7 33.7 56.7 32.4 Z"))
            e.add(.svg("M 34.8 24.9 Q 34.3 22.3 36.8 21.5 Q 37.5 20.4 38.8 20.2 L 43.4 19.5 Q 44.7 19.4 45.5 20.4 L 47.1 22.4 Q 47.9 23.4 46.6 23.5 L 41.1 24.1 Q 39.8 24.2 38.6 24.6 L 35.4 25.6 Q 34.1 26 34.8 24.9 Z"))
            e.add(.svg("M 49.2 22.4 L 47.7 20.5 Q 46.8 19.5 48.1 19.6 L 54.8 20.2 Q 56.1 20.4 56.8 21.4 Q 59.4 22.4 59.3 25.2 Q 60 26.2 58.7 26.4 L 57 26.5 Q 55.7 26.7 54.6 26 L 51.2 24 Q 50 23.4 49.2 22.4 Z"))
            e.add(.svg("M 39.3 17.5 Q 38.9 15.1 41.3 14.6 Q 42 13.5 43.3 13.3 Q 45.8 11.3 48.7 12.7 Q 50 12.5 50.8 13.5 Q 53.7 14.5 54 17.6 Q 54.8 18.6 53.5 18.5 L 46.3 17.8 Q 45 17.7 43.7 17.9 L 39.9 18.4 Q 38.6 18.6 39.3 17.5 Z"))

        case .boxingTheCompass:
            // An eight-point rose: the cardinal points split half solid, half
            // in outline, like the card's own rose and the board's north mark.
            for k in 0..<4 {
                let a = 45 + 90 * Double(k)
                e.add(.polygon([Self.centre, Self.at(a - 45, 8), Self.at(a, 31), Self.at(a + 45, 8)]))
            }
            for k in 0..<4 {
                let a = 90 * Double(k)
                e.cut(.polygon([Self.centre, Self.at(a - 45, 13.5), Self.at(a, 49), Self.at(a + 45, 13.5)]))
                e.add(.polygon([Self.centre, Self.at(a - 45, 11), Self.at(a, 46)]))
                e.add(Prim.outline([Self.centre, Self.at(a + 45, 11), Self.at(a, 46)])
                    .strokedPath(StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)))
            }
            e.add(.circle(50, 50, 6.5))
            e.cut(.circle(50, 50, 2.6))

        case .allWeathers:
            // A sou'wester, its back brim long to shed the rain, and the rain.
            e.add(.svg("M 30 59 C 29 45 37 35 50 35 C 63 35 71 45 70 59 Z"))
            e.add(.svg("M 7 67 C 11 61 22 58 34 58 L 66 58 C 78 58 86 63 92 71 C 96 77 97 85 96 93 C 89 85 80 79 69 75 C 54 70 30 69 17 70 C 12 70.5 8.5 69.5 7 67 Z"))
            e.cut(.stroke("M 28 60 C 40 57 60 57 72 60", 2.4))
            e.cut(.stroke("M 50 38 L 50 56", 1.8))
            e.add(.stroke("M 38 71 Q 41 80 37 90", 2.8))
            e.add(.stroke("M 46 71.5 Q 50 81 47 91", 2.8))
            e.add(.stroke("M 18 18 L 13 31", 3.4))
            e.add(.stroke("M 29 10 L 24 23", 3.4))
            e.add(.stroke("M 78 14 L 73 27", 3.4))
            e.add(.stroke("M 89 24 L 84 37", 3.4))

        case .courtesyFlag:
            // A yacht side on, seen from starboard: the hull and its strake,
            // the mast, the forestay and the spreaders, and a small flag
            // hoisted close up under the starboard spreader. Its hoist is on
            // the mast's line and it flies aft, so the mast stands behind it.
            e.add(.svg("M 4 74 C 30 78.5 66 78.5 96 70.5 L 87 88 C 64 91.5 34 91.5 15 89.5 C 10 89 6.5 83 4 74 Z"))
            e.cut(.stroke("M 9 80.5 C 32 84.2 66 84 90.5 77.5", 1.6))
            e.add(.polygon([(45.5, 79), (51.5, 79), (50.7, 7), (46.3, 7)]))
            e.add(.rrect(45.3, 4, 6.4, 4, 1.2))
            e.add(.stroke("M 49 6 L 94 71.5", 2.6))
            e.add(.stroke("M 41.5 34 L 56 30.8", 3.2))
            let flag = "M 54 37.5 C 49 33 43 41.5 37.5 37.5 C 33 34.5 28.5 35 24 37.5 L 24 51.5 C 28.5 49 33 48.5 37.5 51.5 C 43 55.5 49 47 54 51.5 Z"
            e.cut(.stroke(flag, 4.4))
            e.add(.svg(flag))

        case .northernWaters:
            // A saltire, with a lozenge at the crossing.
            e.add(.polygon([(17, 6), (94, 83), (83, 94), (6, 17)]))
            e.add(.polygon([(83, 6), (94, 17), (17, 94), (6, 83)]))
            e.cut(.polygon([(50, 38), (62, 50), (50, 62), (38, 50)]))
            e.add(.polygon([(50, 43), (57, 50), (50, 57), (43, 50)]))

        case .scapaFlow:
            // The Old Man of Hoy on its one leg, a low headland and the sea.
            e.add(.svg("M 2 82 L 2 56 Q 8 52 14 54 L 20 62 L 23 72 L 27 82 Z"))
            e.add(.svg("M 40 82 L 38.5 62 C 37.5 50 40 38 42 27 L 43.5 16 C 45 11.5 53 11.5 55 16 L 57 30 C 59 42 61 54 60.5 66 L 62 82 Z"))
            // The sandstone's bedding.
            e.cut(.stroke("M 41.5 28.5 L 57 29.5", 1.6))
            e.cut(.stroke("M 39 41 L 59 42", 1.6))
            e.cut(.stroke("M 38.5 53 L 60.5 54.5", 1.6))
            e.cut(.stroke("M 38.5 65 L 61 66", 1.6))
            e.cut(.stroke("M 3 68 L 22 70", 1.6))
            e.add(.stroke("M 4 89 C 14 84 22 84 32 89 C 42 94 50 94 60 89 C 70 84 80 84 96 89", 4.6))

        case .sixtyNorth:
            // A lighthouse on its rock, the sixtieth parallel behind it.
            e.add(.rect(3, 51, 94, 2.6))
            e.cut(.svg("M 37.5 33 L 62.5 33 L 66.5 79 L 33.5 79 Z"))
            e.add(.svg("M 41 33 L 59 33 L 63 78 L 37 78 Z"))
            e.add(.rect(37.5, 29, 25, 4.5))
            e.add(.rect(42.5, 18, 15, 11))
            e.add(.svg("M 42.5 18.5 Q 50 8 57.5 18.5 Z"))
            e.add(.rect(49, 6, 2, 5))
            e.cut(.rect(44.8, 20.2, 4.4, 6.6))
            e.cut(.rect(50.8, 20.2, 4.4, 6.6))
            e.cut(.rrect(47, 67, 6, 11.5, 3))
            e.cut(.rect(48.5, 43, 3, 5))
            e.add(.svg("M 12 93 L 22 81 L 33 77.5 L 67 77.5 L 79 81 L 89 93 Z"))
            e.cut(.rect(30, 76.4, 40, 1.6))

        case .arcticCircle:
            // An ice crystal: six arms, two pairs of branches on each.
            for k in 0..<6 {
                let a = 60 * Double(k)
                e.add(Prim.line(Self.centre, Self.at(a, 44), width: 6))
                for (r, length) in [(22.0, 14.0), (34.0, 10.0)] {
                    let base = Self.at(a, r)
                    for side in [-1.0, 1.0] {
                        let direction = (a + side * 55 - 90) * .pi / 180
                        let tip = (base.0 + CGFloat(length * cos(direction)), base.1 + CGFloat(length * sin(direction)))
                        e.add(Prim.line(base, tip, width: 4.5))
                    }
                }
            }
            e.add(.polygon((0..<6).map { Self.at(30 + 60 * Double($0), 11) }))
            e.cut(.polygon((0..<6).map { Self.at(30 + 60 * Double($0), 5.5) }))

        case .sealMatrix:
            // A binnacle: the hood with its window, the two correcting spheres
            // on their arms, the pedestal and its foot.
            e.add(.circle(50, 18.5, 3.2))
            e.add(.svg("M 32 44 C 32 30 40 21 50 21 C 60 21 68 30 68 44 Z"))
            e.cut(.rrect(44, 29, 12, 8, 2))
            e.add(.rrect(28.5, 43, 43, 7.5, 1.5))
            e.add(.rect(21, 45, 10, 3.8))
            e.add(.rect(69, 45, 10, 3.8))
            e.add(.circle(14.5, 46.9, 9))
            e.add(.circle(85.5, 46.9, 9))
            e.add(.svg("M 38.5 50.5 L 61.5 50.5 L 58.5 58 C 56 66 56 72 60 80 L 40 80 C 44 72 44 66 41.5 58 Z"))
            e.add(.rrect(27, 80, 46, 8.5, 2))
            e.cut(.rect(28.5, 49.6, 43, 1.6))
            e.cut(.rect(27, 79.2, 46, 1.6))

        case .anchor:
            e.add(AnchorShape().path(in: CGRect(x: 0, y: 0, width: 100, height: 100)))
        }
        return e.path
    }

    private static let centre: (CGFloat, CGFloat) = (50, 50)

    /// The point at `degrees` clockwise from north and `radius` from the grid's centre.
    private static func at(_ degrees: Double, _ radius: Double) -> (CGFloat, CGFloat) {
        let a = degrees * .pi / 180
        return (CGFloat(50 + radius * sin(a)), CGFloat(50 - radius * cos(a)))
    }
}

/// An emblem as a shape, for a flat fill (the specimen tray, a preview).
struct EmblemShape: Shape {
    let emblem: Emblem

    func path(in rect: CGRect) -> Path { emblem.path(in: rect) }
}

/// The binnacle pressed into sealed orders' wax.
struct BinnacleMarkShape: Shape {
    func path(in rect: CGRect) -> Path { Emblem.sealMatrix.path(in: rect) }
}

/// One silhouette built step by step: `add` is a union, `cut` subtracts.
private struct Etching {
    var path = Path()

    mutating func add(_ p: Path) { path = path.union(p) }
    mutating func cut(_ p: Path) { path = path.subtracting(p) }
    mutating func add(_ p: Prim) { add(p.path) }
    mutating func cut(_ p: Prim) { cut(p.path) }
}

/// The steps' primitives, on the bare 100-unit grid (y down).
private enum Prim {
    case rect(CGFloat, CGFloat, CGFloat, CGFloat)
    case rrect(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)
    case circle(CGFloat, CGFloat, CGFloat)
    case polygon([(CGFloat, CGFloat)])
    /// SVG path data in absolute M, L, Q, C and Z only.
    case svg(String)
    /// That path stroked, with round joins.
    case stroke(String, CGFloat, cap: CGLineCap = .round)

    var path: Path {
        switch self {
        case let .rect(x, y, w, h):
            return Path(CGRect(x: x, y: y, width: w, height: h))
        case let .rrect(x, y, w, h, r):
            return Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .circular)
        case let .circle(cx, cy, r):
            return Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
        case let .polygon(points):
            return Self.outline(points)
        case let .svg(d):
            return Self.parse(d)
        case let .stroke(d, width, cap):
            return Self.parse(d).strokedPath(StrokeStyle(lineWidth: width, lineCap: cap, lineJoin: .round))
        }
    }

    /// A closed polygon through grid points.
    static func outline(_ points: [(CGFloat, CGFloat)]) -> Path {
        var p = Path()
        guard let first = points.first else { return p }
        p.move(to: CGPoint(x: first.0, y: first.1))
        for point in points.dropFirst() { p.addLine(to: CGPoint(x: point.0, y: point.1)) }
        p.closeSubpath()
        return p
    }

    static func line(_ from: (CGFloat, CGFloat), _ to: (CGFloat, CGFloat), width: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: from.0, y: from.1))
        p.addLine(to: CGPoint(x: to.0, y: to.1))
        return p.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    /// The engraver's delivery format (`docs/engraver-brief.md`): absolute
    /// M, L, Q, C and Z, numbers separated by spaces or commas.
    static func parse(_ d: String) -> Path {
        let tokens = d.split { $0 == " " || $0 == "," }
        var path = Path()
        var i = 0
        var command: Character = "M"
        func number() -> CGFloat {
            defer { i += 1 }
            return CGFloat(Double(tokens[i]) ?? 0)
        }
        func point() -> CGPoint {
            let x = number()
            return CGPoint(x: x, y: number())
        }
        while i < tokens.count {
            if let letter = tokens[i].first, letter.isLetter {
                command = letter
                i += 1
                if letter == "Z" {
                    path.closeSubpath()
                    continue
                }
            }
            switch command {
            case "M":
                path.move(to: point())
                command = "L"   // numbers after a move are lines, as in SVG
            case "L":
                path.addLine(to: point())
            case "Q":
                let control = point()
                path.addQuadCurve(to: point(), control: control)
            case "C":
                let first = point(), second = point()
                path.addCurve(to: point(), control1: first, control2: second)
            default:
                assertionFailure("Emblem paths use absolute M, L, Q, C and Z only, not \(command)")
                i = tokens.count
            }
        }
        return path
    }
}
