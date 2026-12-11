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
    case firstWatch, chartedWaters, admiraltyChart, shoreLeave, longHaul, boxingTheCompass
    case allWeathers, crossingTheLine, northernWaters, scapaFlow, sixtyNorth, blueNose
    /// The binnacle that sealed orders are pressed with.
    case sealMatrix
    /// The rank's mark, `AnchorShape`.
    case anchor

    init(_ badge: BadgeID) {
        switch badge {
        case .firstWatch: self = .firstWatch
        case .chartedWaters: self = .chartedWaters
        case .admiraltyChart: self = .admiraltyChart
        case .shoreLeave: self = .shoreLeave
        case .longHaul: self = .longHaul
        case .boxingTheCompass: self = .boxingTheCompass
        case .allWeathers: self = .allWeathers
        case .crossingTheLine: self = .crossingTheLine
        case .northernWaters: self = .northernWaters
        case .scapaFlow: self = .scapaFlow
        case .sixtyNorth: self = .sixtyNorth
        case .blueNose: self = .blueNose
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

        case .admiraltyChart:
            // A chart on its rollers, a four-point rose and rhumb lines inside a neat line.
            e.add(.rect(17, 21, 66, 58))
            e.add(.rrect(11, 14, 78, 10, 5))
            e.add(.rrect(11, 76, 78, 10, 5))
            e.cut(.stroke("M 13 19 L 87 19", 1.4))
            e.cut(.stroke("M 13 81 L 87 81", 1.4))
            e.cut(.stroke("M 22.5 29 L 77.5 29 L 77.5 71 L 22.5 71 Z", 1.8))
            e.cut(.circle(38, 50, 14))
            e.add(.polygon([(38, 38), (41, 47), (50, 50), (41, 53), (38, 62), (35, 53), (26, 50), (35, 47)]))
            e.cut(.stroke("M 52.5 50 L 73 50", 1.8))
            e.cut(.stroke("M 50.5 42.5 L 73 33.5", 1.8))
            e.cut(.stroke("M 50.5 57.5 L 73 66.5", 1.8))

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

        case .longHaul:
            // A capstan with its bars shipped.
            e.add(.stroke("M 8 26 L 33 20", 7))
            e.add(.stroke("M 92 26 L 67 20", 7))
            e.add(.rrect(26, 11, 48, 19, 5))
            e.cut(.rect(26, 18, 48, 2))
            e.add(.svg("M 31 30 L 69 30 C 58 42 58 56 69 68 L 31 68 C 42 56 42 42 31 30 Z"))
            e.add(.rrect(24, 68, 52, 8, 2))
            e.add(.rrect(18, 76, 64, 9, 2.5))
            e.cut(.rect(26, 29.2, 48, 1.8))
            e.cut(.rect(24, 67.2, 52, 1.8))
            e.cut(.rect(18, 75.2, 64, 1.6))
            e.cut(.stroke("M 41 33 C 47 43 47 55 41 65", 2))
            e.cut(.stroke("M 59 33 C 53 43 53 55 59 65", 2))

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

        case .crossingTheLine:
            // The trident of the old line-crossing ceremony over a double rule.
            e.add(.rect(5, 60, 90, 4.6))
            e.add(.rect(5, 67.5, 90, 2))
            e.cut(.rect(43.5, 56, 13, 16))
            e.add(.rect(47.5, 15, 5, 70))
            e.add(.rrect(45, 84, 10, 8, 2))
            e.add(.polygon([(43, 19), (50, 4), (57, 19), (52.5, 16.5), (47.5, 16.5)]))
            e.add(.stroke("M 25 39 Q 50 49 75 39", 5))
            e.add(.stroke("M 26.5 39.5 Q 22.5 28 24.5 17", 5))
            e.add(.polygon([(18.5, 21), (24, 6), (30.5, 20), (26.5, 18.5), (22, 18.5)]))
            e.add(.stroke("M 73.5 39.5 Q 77.5 28 75.5 17", 5))
            e.add(.polygon([(69.5, 20), (76, 6), (81.5, 21), (78, 18.5), (73.5, 18.5)]))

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

        case .blueNose:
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
