import XCTest

/// An element as the audit's issue and the screen's snapshot both see it: its type, label
/// and frame (to a tenth of a point). The two snapshots are taken a moment apart of a screen
/// held still (`-still`), so an element reads the same in both.
struct ElementKey: Hashable, Sendable {
    let type: UInt
    let label: String
    let x: Int, y: Int, width: Int, height: Int

    @MainActor init(_ element: any XCUIElementAttributes) {
        type = element.elementType.rawValue
        label = element.label
        let frame = element.frame
        x = Int((frame.minX * 10).rounded())
        y = Int((frame.minY * 10).rounded())
        width = Int((frame.width * 10).rounded())
        height = Int((frame.height * 10).rounded())
    }
}

/// Where the screen's containers are, from one snapshot of the app's elements taken before
/// the audit: each one's frame and the elements inside it, itself included. The containers
/// are the app's elements with these accessibility identifiers (`KnownIssues.containers`):
/// the join card and the passenger order (modal, over a shade), the switch board, the plate's
/// harbour row, and the plate's small row (one element to VoiceOver, whose words XCTest most
/// likely audits one by one). A container that isn't on the screen isn't there.
@MainActor struct ScreenLayout {
    struct Container {
        let frame: CGRect
        let members: Set<ElementKey>
    }

    /// The app's frame: the screen.
    let screen: CGRect
    let containers: [String: Container]

    init(_ app: XCUIApplication, containers identifiers: Set<String>) {
        guard let root = try? app.snapshot() else {
            screen = .zero
            containers = [:]
            return
        }
        var found: [String: Container] = [:]
        var stack: [any XCUIElementSnapshot] = [root]
        while let node = stack.popLast() {
            let id = node.identifier
            if identifiers.contains(id), found[id] == nil {
                found[id] = Container(frame: node.frame, members: Self.members(of: node))
            }
            stack.append(contentsOf: node.children)
        }
        screen = root.frame
        containers = found
    }

    private static func members(of node: any XCUIElementSnapshot) -> Set<ElementKey> {
        var keys: Set<ElementKey> = []
        var stack: [any XCUIElementSnapshot] = [node]
        while let next = stack.popLast() {
            keys.insert(ElementKey(next))
            stack.append(contentsOf: next.children)
        }
        return keys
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

    /// The element lies at least partly under the container `id` without being inside it.
    func element(_ element: any XCUIElementSnapshot, isUnder id: String) -> Bool {
        guard let container = containers[id], self.element(element, isOutside: id) else { return false }
        let overlap = container.frame.intersection(element.frame)
        return !overlap.isNull && overlap.width > 0.5 && overlap.height > 0.5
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
