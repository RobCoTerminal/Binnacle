import XCTest

/// An element as the audit's issue and the screen's snapshot both see it: its type, label
/// and frame (to a tenth of a point). The two snapshots are taken a moment apart of a screen
/// held still (`-still`), so an element reads the same in both, but for the case of its
/// label: XCTest reports a caps word drawn from a string sometimes as drawn and sometimes in
/// its own case, even a second apart within one audit (run 50407458982), so the label is
/// kept in capitals.
struct ElementKey: Hashable, Sendable {
    let type: UInt
    let label: String
    let x: Int, y: Int, width: Int, height: Int

    @MainActor init(_ element: any XCUIElementAttributes) {
        type = element.elementType.rawValue
        label = element.label.uppercased()
        let frame = element.frame
        x = Int((frame.minX * 10).rounded())
        y = Int((frame.minY * 10).rounded())
        width = Int((frame.width * 10).rounded())
        height = Int((frame.height * 10).rounded())
    }
}

/// Where the screen's containers are, from one snapshot of the app's elements taken before
/// the audit: each one's frame and the elements inside it, itself included, and every element
/// the snapshot holds. The containers are the app's elements with these accessibility
/// identifiers (`KnownIssues.containers`): the join card and the passenger order (modal, over a
/// shade), the switch board, the plate's harbour row, and the plate's small row (one element to
/// VoiceOver, whose words XCTest most likely audits one by one). A container that isn't on the
/// screen isn't there. With a modal card up, the snapshot most likely holds only the card (in
/// run 50366107284 it found no other container on those screens), so "every element" is the
/// card's there.
@MainActor struct ScreenLayout {
    struct Container {
        let frame: CGRect
        let members: Set<ElementKey>
        /// The frames of its members with nothing in them, its own words included: a switch,
        /// the board's band.
        let leaves: [CGRect]
    }

    /// The app's frame: the screen. Empty where the screen wasn't read.
    let screen: CGRect
    let containers: [String: Container]
    /// Every element in the snapshot.
    let elements: Set<ElementKey>
    /// The navigation bars, with what's in them.
    let bars: [Container]

    init(_ app: XCUIApplication, containers identifiers: Set<String>) {
        guard let root = try? app.snapshot() else {
            self = .unread()
            return
        }
        var found: [String: Container] = [:]
        var all: Set<ElementKey> = []
        var navigation: [Container] = []
        var stack: [any XCUIElementSnapshot] = [root]
        while let node = stack.popLast() {
            all.insert(ElementKey(node))
            if node.elementType == .navigationBar { navigation.append(Self.container(node)) }
            let id = node.identifier
            if identifiers.contains(id), found[id] == nil {
                found[id] = Self.container(node)
            }
            stack.append(contentsOf: node.children)
        }
        screen = root.frame
        containers = found
        elements = all
        bars = navigation
    }

    private init(screen: CGRect, containers: [String: Container], elements: Set<ElementKey>, bars: [Container]) {
        self.screen = screen
        self.containers = containers
        self.elements = elements
        self.bars = bars
    }

    /// The screen's elements not read: no containers and no elements, so nothing matches by
    /// where it is, but the screen's frame where it's given (one query), so a cut element's
    /// line still says how much of it is on the screen. For audits no entry answers
    /// (`KnownIssues.answer(_:)`), and, with no frame, where the snapshot fails.
    static func unread(screen: CGRect = .zero) -> ScreenLayout {
        ScreenLayout(screen: screen, containers: [:], elements: [], bars: [])
    }

    private static func container(_ node: any XCUIElementSnapshot) -> Container {
        var keys: Set<ElementKey> = []
        var leaves: [CGRect] = []
        var stack: [any XCUIElementSnapshot] = [node]
        while let next = stack.popLast() {
            keys.insert(ElementKey(next))
            if next.children.isEmpty { leaves.append(next.frame) }
            stack.append(contentsOf: next.children)
        }
        return Container(frame: node.frame, members: keys, leaves: leaves)
    }

    /// The element is the container `id` or inside it (or carries its identifier).
    func element(_ element: any XCUIElementSnapshot, isInside id: String) -> Bool {
        guard let container = containers[id] else { return false }
        return element.identifier == id || container.members.contains(ElementKey(element))
    }

    /// The container `id` is on the screen and the element is neither it nor inside it.
    func element(_ element: any XCUIElementSnapshot, isOutside id: String) -> Bool {
        containers[id] != nil && !self.element(element, isInside: id)
    }

    /// The element lies within a navigation bar's width, under the bar or above its foot, and
    /// isn't part of the bar: content scrolled under it, or past it beyond the sheet's top
    /// edge, as harbour you's crowd footer was in run 50407458982.
    func elementIsUnderABar(_ element: any XCUIElementSnapshot) -> Bool {
        let key = ElementKey(element), frame = element.frame
        return bars.contains { bar in
            let edges = bar.frame.insetBy(dx: -0.5, dy: -0.5)
            return !bar.members.contains(key)
                && frame.minX >= edges.minX && frame.maxX <= edges.maxX && frame.maxY <= edges.maxY
        }
    }

    /// The element lies at least partly under the container `id`: outside it, and not one of
    /// its own words. XCTest audits the words inside an element that keeps them to itself (a
    /// switch with its children ignored) one by one, and those words aren't in the snapshot,
    /// so they read as outside it: on switches in run 50366107284 the selected options PUB
    /// and ON FOOT, and the lip's words in the band, were let through as under the board. A
    /// word that isn't in the snapshot and lies within one of the container's members with
    /// nothing in it is taken to be that member's. What the board covers of the plate is in
    /// the snapshot (the plate row's words matched as inside it there).
    func element(_ element: any XCUIElementSnapshot, isUnder id: String) -> Bool {
        guard let container = containers[id], self.element(element, isOutside: id) else { return false }
        let frame = element.frame
        let overlap = container.frame.intersection(frame)
        guard !overlap.isNull, overlap.width > 0.5, overlap.height > 0.5 else { return false }
        if elements.contains(ElementKey(element)) { return true }
        return !container.leaves.contains { $0.insetBy(dx: -0.5, dy: -0.5).contains(frame) }
    }
}

/// One issue as the handler sees it: its element read once, as a snapshot, the screen's
/// containers, and the contrast of what's drawn in the part of the element's frame on the
/// screen, measured from its own screenshot only when an entry asks for it (one query more).
@MainActor final class SeenIssue {
    let issue: XCUIAccessibilityAuditIssue
    let element: (any XCUIElementSnapshot)?
    let layout: ScreenLayout
    private var measuredYet = false
    private(set) var measured: Contrast.Reading?

    init(_ issue: XCUIAccessibilityAuditIssue, layout: ScreenLayout) {
        self.issue = issue
        self.element = try? issue.element?.snapshot()
        self.layout = layout
    }

    /// The part of the element's frame on the screen, if at least a point of it each way.
    var visible: CGRect? {
        guard let element, !layout.screen.isEmpty else { return nil }
        let part = element.frame.intersection(layout.screen)
        return !part.isNull && part.width >= 1 && part.height >= 1 ? part : nil
    }

    /// Whether the screen's edge cuts the element's frame, with at least a point of it on the
    /// screen each way.
    var cut: Bool {
        guard let element, let visible else { return false }
        let frame = element.frame
        return visible.minX > frame.minX + 0.01 || visible.maxX < frame.maxX - 0.01
            || visible.minY > frame.minY + 0.01 || visible.maxY < frame.maxY - 0.01
    }

    /// Cut, and less than half of the frame on the screen across or down, on an axis the edge
    /// cuts (at a corner, the axis with less of it on the screen decides).
    var mostlyOffScreen: Bool {
        guard cut, let element, let visible else { return false }
        let frame = element.frame
        let across = visible.minX > frame.minX + 0.01 || visible.maxX < frame.maxX - 0.01
        let down = visible.minY > frame.minY + 0.01 || visible.maxY < frame.maxY - 0.01
        return (across && visible.width < frame.width / 2) || (down && visible.height < frame.height / 2)
    }

    /// For the log's line: how much of a cut element is on the screen.
    var onScreenNote: String? {
        guard cut, let visible else { return nil }
        return String(format: "%.1f by %.1f pt of it on the screen", visible.width, visible.height)
    }

    /// Measured once, from the part of the element on the screen; nil when less than a point
    /// of it is on the screen, across or down, or the shot can't be read.
    func contrast() -> Contrast.Reading? {
        if !measuredYet {
            measuredYet = true
            if let element, let visible, let live = issue.element {
                measured = Contrast.reading(of: live.screenshot(), frame: element.frame, visible: visible)
            }
        }
        return measured
    }
}
