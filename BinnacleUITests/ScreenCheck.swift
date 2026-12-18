import XCTest

/// The text size a run is at, as CI names it in `TEST_RUNNER_BINNACLE_TEXT_SIZE` ("default",
/// "ax3", "ax5"); xcodebuild hands a `TEST_RUNNER_` variable to the test runner without its
/// prefix. CI sets the size itself for the whole simulator (`simctl ui content_size`), as the
/// screenshots do, so a run is one size. Run by hand without it, "simulator": whatever size
/// the simulator is at.
enum TextSize {
    static var current: String {
        ProcessInfo.processInfo.environment["BINNACLE_TEXT_SIZE"] ?? "simulator"
    }
}

extension XCUIAccessibilityAuditType {
    /// Every audit Apple lists for iOS: `action` and `parentChild` are macOS only. Named one
    /// by one rather than `.all`, so the log says what ran.
    static let everyIOSAudit: XCUIAccessibilityAuditType = [
        .contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .trait, .dynamicType, .textClipped,
    ]
}

extension XCTestCase {
    /// Opens `screen` in demo mode, waits for one of its proofs, lets it settle, keeps a
    /// screenshot (also when no proof came, to show what did), runs `audits` on it, and checks
    /// the app is still running. Attachments are named `<screen>.<size>` and
    /// `<screen>.<size>.audit`, kept when the test passes too, for CI to export.
    ///
    /// `-still` holds the demo's phone steady (`LaunchOptions`), so the compass settles and the
    /// app can go idle: in run 50236439048 the demo's endless sway kept it drawing while the
    /// audit queried it. `OS_ACTIVITY_DT_MODE` NO asks for the app's log lines not to be copied
    /// to its standard error, where, in that run's spindumps, XCTest's own lines in the app
    /// waited on a lock in most of the samples. Both are Claude's defaults, and the second is
    /// an experiment: the variable is the logging system's, and what NO does there is
    /// unverified.
    ///
    /// Main actor: `XCUIApplication`, `XCUIElement` and `performAccessibilityAudit(for:_:)`
    /// are main-actor API, and XCTest runs a synchronous test on the main thread.
    @MainActor func check(_ screen: Screen, audits: XCUIAccessibilityAuditType) {
        let name = "\(screen.name).\(TextSize.current)"
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-still"] + screen.arguments
        app.launchEnvironment["OS_ACTIVITY_DT_MODE"] = "NO"
        app.launch()
        defer { app.terminate() }

        let proof = waitForProof(of: screen, in: app)
        if proof != nil { pause(screen.settle) }
        keep(XCUIScreen.main.screenshot(), named: name)
        guard proof != nil else {
            let looked = screen.proofs.map(\.description).joined(separator: ", ")
            XCTFail("\(name): nothing proved it open within \(Int(screen.timeout)) s. Looked for \(looked).")
            return
        }
        if !audits.isEmpty {
            audit(app, for: audits, screen: screen.name, named: name)
        }
        XCTAssertEqual(app.state, .runningForeground, "\(name): Binnacle quit or crashed")
    }

    @MainActor private func waitForProof(of screen: Screen, in app: XCUIApplication) -> Proof? {
        let deadline = Date().addingTimeInterval(screen.timeout)
        while true {
            if let proof = screen.proofs.first(where: { $0.element(in: app).exists }) { return proof }
            if Date() >= deadline { return nil }
            pause(0.5)
        }
    }

    /// Waits without failing the test: a waiter made by the class method has no delegate, so
    /// its timeout is only a result, and the expectation isn't the test case's.
    @MainActor private func pause(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "pause")], timeout: seconds)
    }

    @MainActor private func keep(_ screenshot: XCUIScreenshot, named name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Apple's audit. The handler returns true to let an issue through and false to fail the
    /// test with it (WWDC23 session 10035). Only the issues in `KnownIssues.all` are let
    /// through. Every issue, let through or not, goes in a text attachment,
    /// `<screen>.<size>.audit`, and in the log as it comes, so a test the time allowance stops
    /// still leaves its inventory.
    ///
    /// The handler reads each issue's element once, as a snapshot: each read of a property of
    /// an `XCUIElement` finds it in the app again, and in run 50236439048 the handler's eleven
    /// reads an issue took 4 to 6 s (in run 50274972688, with one, a median 0.04 to 0.39 s).
    /// Before the audit, one snapshot of the whole app says where the join card, the passenger
    /// order and the board are, and what's in them (`ScreenLayout`), unless no entry answers
    /// the audits run (the accessibility sizes audit clipped text alone), where only the
    /// screen's frame is read. When an issue that failed
    /// has no element, the app's element tree goes in `<screen>.<size>.tree`, so what was
    /// clipped can be looked for.
    @MainActor private func audit(_ app: XCUIApplication, for audits: XCUIAccessibilityAuditType, screen: String, named name: String) {
        let log = AuditLog(name: name)
        let layout: ScreenLayout
        if KnownIssues.answer(audits) {
            layout = ScreenLayout(app, containers: KnownIssues.containers)
            let containers = layout.containers.keys.sorted()
            log.note("containers on the screen: \(containers.isEmpty ? "none" : containers.joined(separator: ", ")); the screen \(layout.screen)")
        } else {
            layout = .unread(screen: app.frame)
            log.note("no entry answers \(AuditLog.names(audits)), so the screen's elements weren't read first; the screen \(layout.screen)")
        }
        do {
            try app.performAccessibilityAudit(for: audits) { issue in
                let seen = SeenIssue(issue, layout: layout)
                let known = KnownIssues.match(seen, on: screen)
                log.record(seen, known: known)
                return known != nil
            }
        } catch {
            // Seen on Apple's forums as "Audit failed to complete in time" (code -56).
            XCTFail("\(name): the audit couldn't finish: \(error)")
        }
        let attachment = XCTAttachment(string: log.text(heading: "\(name): \(log.count) issue(s) from \(AuditLog.names(audits)); \(log.failedWithoutElementCount) failed with no element"))
        attachment.name = "\(name).audit"
        attachment.lifetime = .keepAlways
        add(attachment)
        if log.failedWithoutElement {
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = "\(name).tree"
            tree.lifetime = .keepAlways
            add(tree)
        }
    }
}

/// Every issue one audit raised, let through or not, one line each.
@MainActor final class AuditLog {
    private let name: String
    private var lines: [String] = []
    private var notes: [String] = []
    private(set) var failedWithoutElementCount = 0
    var failedWithoutElement: Bool { failedWithoutElementCount > 0 }
    var count: Int { lines.count }

    init(name: String) { self.name = name }

    /// A line about the audit itself, in the log and under the heading.
    func note(_ text: String) {
        notes.append("note: \(text)")
        print("audit \(name): note: \(text)")
    }

    func record(_ seen: SeenIssue, known: KnownIssue?) {
        let issue = seen.issue
        let found = seen.element.map {
            "\(Self.name($0.elementType)) id \"\($0.identifier)\" label \"\($0.label)\" frame \($0.frame)\($0.isEnabled ? "" : " disabled")"
        }
        if known == nil && found == nil { failedWithoutElementCount += 1 }
        let line = [
            known == nil ? "FAILED" : "let through",
            Self.names(issue.auditType),
            issue.compactDescription,
            found ?? "no element",
            seen.onScreenNote ?? "",
            seen.measured.map { "measured \($0.text)" } ?? "",
            issue.detailedDescription,
            known.map { "why: \($0.why)" } ?? "",
        ].filter { !$0.isEmpty }.joined(separator: " | ")
        lines.append(line)
        // In the log as well, for when the test is stopped before its attachment is added.
        print("audit \(name): \(line)")
    }

    func text(heading: String) -> String {
        ([heading] + notes + lines).joined(separator: "\n")
    }

    nonisolated static func names(_ types: XCUIAccessibilityAuditType) -> String {
        let all: [(XCUIAccessibilityAuditType, String)] = [
            (.contrast, "contrast"), (.elementDetection, "elementDetection"), (.hitRegion, "hitRegion"),
            (.sufficientElementDescription, "sufficientElementDescription"), (.trait, "trait"),
            (.dynamicType, "dynamicType"), (.textClipped, "textClipped"),
        ]
        let named = all.filter { types.contains($0.0) }.map(\.1)
        return named.isEmpty ? "raw \(types.rawValue)" : named.joined(separator: ", ")
    }

    nonisolated static func name(_ type: XCUIElement.ElementType) -> String {
        switch type {
        case .button: "button"
        case .staticText: "text"
        case .switch: "switch"
        case .toggle: "toggle"
        case .image: "image"
        case .other: "other"
        case .navigationBar: "navigation bar"
        case .cell: "cell"
        case .link: "link"
        case .scrollView: "scroll view"
        case .textField: "text field"
        default: "element type \(type.rawValue)"
        }
    }
}
