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
    /// Main actor: `XCUIApplication`, `XCUIElement` and `performAccessibilityAudit(for:_:)`
    /// are main-actor API, and XCTest runs a synchronous test on the main thread.
    @MainActor func check(_ screen: Screen, audits: XCUIAccessibilityAuditType) {
        let name = "\(screen.name).\(TextSize.current)"
        let app = XCUIApplication()
        app.launchArguments = ["-demo"] + screen.arguments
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
    /// `<screen>.<size>.audit`, so a run shows the whole inventory.
    @MainActor private func audit(_ app: XCUIApplication, for audits: XCUIAccessibilityAuditType, screen: String, named name: String) {
        let log = AuditLog()
        do {
            try app.performAccessibilityAudit(for: audits) { issue in
                let known = KnownIssues.match(issue, on: screen)
                log.record(issue, known: known)
                return known != nil
            }
        } catch {
            // Seen on Apple's forums as "Audit failed to complete in time" (code -56).
            XCTFail("\(name): the audit couldn't finish: \(error)")
        }
        let attachment = XCTAttachment(string: log.text(heading: "\(name): \(log.count) issue(s) from \(AuditLog.names(audits))"))
        attachment.name = "\(name).audit"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

/// Every issue one audit raised, let through or not, one line each.
@MainActor final class AuditLog {
    private var lines: [String] = []
    var count: Int { lines.count }

    func record(_ issue: XCUIAccessibilityAuditIssue, known: KnownIssue?) {
        var element = "no element"
        if let found = issue.element, found.exists {
            element = "\(Self.name(found.elementType)) id \"\(found.identifier)\" label \"\(found.label)\" frame \(found.frame)"
        }
        lines.append([
            known == nil ? "FAILED" : "let through",
            Self.names(issue.auditType),
            issue.compactDescription,
            element,
            issue.detailedDescription,
            known.map { "why: \($0.why)" } ?? "",
        ].filter { !$0.isEmpty }.joined(separator: " | "))
    }

    func text(heading: String) -> String {
        ([heading] + lines).joined(separator: "\n")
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
