import Foundation

/// Every word the harbour says, kept in one place like `SurveyText` and
/// `PassageText`. Six words carry it: harbour, under way, at anchor, dark,
/// crew, riding light. Around them are plain verbs: drop anchor, weigh
/// anchor, bound for, heading in, steer for, bring aboard, go dark, moving on.
/// Consent, safety and deletion copy is plain English.
///
/// The harbour describes and never invites (the owner: no racing, no buying
/// rounds, nothing that pushes anyone toward drinking). Counts for strangers
/// are words, never digits, and the plate never carries a crew name or a
/// callsign: its functions don't take one. Lines are written in sentence case;
/// the plate and the stand view set them in capitals. Times and distances
/// come formatted, in the user's clock and units.
public enum HarbourText {
    // MARK: The six words, and the verbs

    public static let harbour = "Harbour"
    public static let underWay = "Under way"
    public static let atAnchor = "At anchor"
    public static let dark = "Dark"
    public static let crew = "Crew"
    public static let ridingLight = "Riding light"
    public static let movingOn = "Moving on"
    public static let dropAnchor = "Drop anchor"
    public static let weighAnchor = "Weigh anchor"
    public static let steerFor = "Steer for"
    public static let stopSteering = "Back to the nearest"
    public static let bringAboard = "Bring aboard"
    public static let bringAboardMore = "Bring aboard…"
    public static let goDarkNow = "Go dark now"
    public static let callsign = "Callsign"
    public static let newCallsign = "New callsign"

    /// The three positions of the sheet's brass switch.
    public static func position(_ way: HarbourWay?) -> String {
        switch way {
        case nil: return dark
        case .underWay?: return underWay
        case .anchored?: return atAnchor
        }
    }

    // MARK: Counts, for strangers: words, never digits

    /// "A few at anchor", "Several at anchor"; nil for nothing.
    public static func anchored(_ count: AnchoredCount) -> String? {
        switch count {
        case .nothing: return nil
        case .few: return "A few at anchor"
        case .several: return "Several at anchor"
        }
    }

    /// "Some heading in", "Several heading in"; nil for nothing.
    public static func heading(_ count: HeadingCount) -> String? {
        switch count {
        case .nothing: return nil
        case .some: return "Some heading in"
        case .several: return "Several heading in"
        }
    }

    /// With crew at anchor there, the plate's left side says so and the
    /// bucket moves right, short: "A few", "Several".
    public static func anchoredShort(_ count: AnchoredCount) -> String? {
        switch count {
        case .nothing: return nil
        case .few: return "A few"
        case .several: return "Several"
        }
    }

    public static let crewAtAnchor = "Crew at anchor"
    /// Crew at anchor, beside the engraved anchor on a narrow plate.
    public static let crewCompact = "Crew"
    public static let aRidingLight = "A riding light"
    public static let nothingToReport = "Nothing to report"
    public static let noWord = "No word from the harbour"
    public static let uncharted = "Not in the harbour's charts"
    /// The plate row while the app has no harbour to ask; the plate sets it in capitals.
    public static let notOpen = "The harbour isn't open yet"
    public static let demo = "DEMO"

    /// The plate's harbour row, left and right, for a pub. Never a name or a
    /// callsign: it takes neither. The anchor and the riding light are
    /// engraved beside the words by the view; the words are always there.
    public struct PlateRow: Hashable, Sendable {
        /// A mark engraved before a side's words, saying what they count.
        public enum Mark: Hashable, Sendable {
            /// A count at anchor, or crew at anchor.
            case anchor
            /// A count heading in.
            case headingIn
        }

        public var left: String
        public var right: String?
        /// Whether the row ends with the engraved riding light, whatever the
        /// right side holds (the pub shows one).
        public var ridingLight: Bool
        /// One sentence for VoiceOver.
        public var spoken: String
        /// The mark before the left words: the anchor for a count at anchor
        /// or crew at anchor, heading in for a count heading in, none for a
        /// line about the harbour itself ("Nothing to report", "No word").
        public var leftMark: Mark? = nil
        /// The mark before the right words: the anchor when crew hold the left
        /// and the count at anchor moves right ("A few").
        public var rightMark: Mark? = nil
        /// The left words shorter, for a plate too narrow for the row at a
        /// readable size (the SE): "Crew" beside the anchor, which already
        /// says at anchor. Nil where there's nothing shorter to say.
        public var leftCompact: String? = nil
    }

    public static func plateRow(_ reading: TallyReading, crewAtAnchor: Bool) -> PlateRow {
        switch reading {
        case .tally(let t):
            var left: String
            var rightParts: [String] = []
            var spokenParts: [String] = []
            if crewAtAnchor {
                left = Self.crewAtAnchor
                spokenParts.append(Self.crewAtAnchor.lowercased())
                if let short = anchoredShort(t.anchored) { rightParts.append(short) }
            } else {
                left = anchored(t.anchored) ?? nothingToReport
            }
            if let a = anchored(t.anchored) { spokenParts.append(a.lowercased()) }
            if let h = heading(t.heading) {
                rightParts.append(h)
                spokenParts.append(h.lowercased())
            }
            if t.anchored == .nothing && !crewAtAnchor, let h = heading(t.heading) {
                // Nothing at anchor: the heading-in count takes the left.
                left = h
                rightParts.removeAll { $0 == h }
            }
            if t.riding { spokenParts.append(aRidingLight.lowercased()) }
            let right = rightParts.isEmpty ? nil : rightParts.joined(separator: " · ")
            let leftMark: PlateRow.Mark?
            if crewAtAnchor || t.anchored != .nothing {
                leftMark = .anchor
            } else if t.heading != .nothing {
                leftMark = .headingIn
            } else {
                leftMark = nil
            }
            let rightMark: PlateRow.Mark? = crewAtAnchor && anchoredShort(t.anchored) != nil ? .anchor : nil
            return PlateRow(left: left, right: right, ridingLight: t.riding,
                            spoken: "Harbour: " + spokenParts.joined(separator: ", ") + ".",
                            leftMark: leftMark, rightMark: rightMark,
                            leftCompact: crewAtAnchor && right != nil ? crewCompact : nil)
        case .nothingToReport, .waiting:
            if crewAtAnchor {
                return PlateRow(left: Self.crewAtAnchor, right: nil, ridingLight: false, spoken: "Harbour: crew at anchor.",
                                leftMark: .anchor)
            }
            if case .waiting = reading { return PlateRow(left: "", right: nil, ridingLight: false, spoken: "Harbour.") }
            return PlateRow(left: nothingToReport, right: nil, ridingLight: false, spoken: "Harbour: nothing to report.")
        case .noWord:
            return PlateRow(left: noWord, right: nil, ridingLight: false, spoken: "Harbour: no word.")
        case .uncharted:
            return PlateRow(left: uncharted, right: nil, ridingLight: false, spoken: "Harbour: not in its charts.")
        case .notOpen:
            return PlateRow(left: notOpen, right: nil, ridingLight: false, spoken: "Harbour: not open yet.")
        }
    }

    // MARK: The harbour sheet

    public static let sheetTitle = "Harbour"
    /// The sheet's first section: "At The Ship's Lantern".
    public static func atPub(_ pub: String) -> String { "At \(pub)" }
    /// Under "A riding light" in the sheet.
    public static let ridingLightThere = "Room at their table. Look for a phone face up, its lamp lit."
    public static let countsFooter = "Rounded, a little late, and never who. Counts start at three, and include your crew."

    public static let yourCrew = "Your crew"
    public static let crewFooter = "Your crew see your pub, never where you are. Remove anyone at any time; they aren't told."
    public static let noCrewYet = "No crew yet. Bring aboard a friend by matching three words on both phones."
    public static let removeFromCrew = "Remove from crew"
    public static let report = "Report"

    /// A crew row's line: "At anchor here · riding light", "Bound for The Old
    /// Customs House · moving on", "Dark". `here` is whether it's the plate's
    /// pub; "bound for" always names its pub.
    public static func crewLine(_ reading: CrewReading, here: Bool) -> String {
        switch reading {
        case .dark:
            return dark
        case .noWord:
            return noWord
        case .showing(let way, let pub, let riding, let movingOn):
            var parts: [String] = []
            switch way {
            case .anchored: parts.append(here ? "At anchor here" : "At anchor at \(pub.name)")
            case .underWay: parts.append("Bound for \(pub.name)")
            }
            if riding { parts.append("riding light") }
            if movingOn { parts.append("moving on") }
            // A no-break space before each dot, so a wrap (bold type, a long
            // pub name) never starts a line with one.
            return parts.joined(separator: PassageText.noBreak + "· ")
        }
    }

    /// What VoiceOver says for a crew row: "Ailsa, Grey Fulmar. At anchor at
    /// The Ship's Lantern, with a riding light."
    public static func spokenCrew(label: String, callsign: String?, reading: CrewReading) -> String {
        let who = [label, callsign].compactMap { $0 }.joined(separator: ", ")
        switch reading {
        case .dark:
            return "\(who). Dark."
        case .noWord:
            return "\(who). No word from the harbour."
        case .showing(let way, let pub, let riding, let movingOn):
            var line = way == .anchored ? "At anchor at \(pub.name)" : "Bound for \(pub.name)"
            if riding { line += ", with a riding light" }
            if movingOn { line += ", moving on" }
            return "\(who). \(line)."
        }
    }

    /// "Aboard since 10 Dec", newest first in the list. `date` comes formatted.
    public static func aboardSince(_ date: String) -> String { "Aboard since \(date)" }

    // MARK: You

    public static let you = "You"
    public static let seenBy = "Seen by"
    public static let crewOnly = "Crew only"
    public static let crewAndHarbour = "Crew and harbour"

    public static func seenBy(_ s: SeenBy) -> String { s == .crew ? crewOnly : crewAndHarbour }

    /// The standing line under the switch. `end` is the time it lapses, formatted.
    public static func standing(_ phase: HarbourPhase, end: String?) -> String {
        switch phase {
        case .dark:
            return "You're dark. No one sees you."
        case .underWay(let pub):
            return end.map { "Bound for \(pub.name). Until \($0), or when you say." } ?? "Bound for \(pub.name)."
        case .anchored(let pub):
            return end.map { "At anchor at \(pub.name). Until \($0), or when you leave." } ?? "At anchor at \(pub.name)."
        }
    }

    /// Why At anchor won't throw. `radius` comes formatted ("60 m").
    public static func anchorNeedsArrival(_ radius: String) -> String { "Within \(radius) of a pub to drop anchor." }
    /// Why Under way won't throw: the needle has no pub, or the pub has no Place ID.
    public static let underWayNeedsPub = "Under way needs a pub on the plate."

    public static let ridingLightNote = "Room at our table. Lowers itself after 3 hours. Lay the phone face up to show the lamp."
    public static let ridingLightAtAnchorOnly = "At anchor only."
    /// While it's up. `time` comes formatted.
    public static func ridingLightLowers(_ time: String) -> String { "Up. Lowers itself at \(time)." }
    public static let ridingLightLowered = "The riding light has lowered itself."

    public static let movingOnNote = "Your crew only. Lowers itself after 30 minutes."

    public static let youFooter = "Binnacle never sends where you are, where you've been, or when you'll get there. Only the pub you choose."
    public static let gettingHome = "Getting home? Messages can Check In with a friend."

    // MARK: Callsign

    public static func callsignSetting(_ s: CallsignSetting) -> String {
        switch s {
        case .off: return "Off"
        case .newEachNight: return "New each night"
        case .kept: return "Kept"
        }
    }

    public static let callsignNote = "Two words from Binnacle's lists, like Grey Fulmar. Your crew see it beside your name. Anyone in the room sees it on your stand view while your riding light is up."
    public static let callsignKeptNote = "Anyone who saw your stand view may know it again."
    /// "Tonight: Grey Fulmar".
    public static func tonight(_ c: Callsign) -> String { "Tonight: \(c.text)" }

    // MARK: At the door

    /// The plate's status after an automatic weigh.
    public static func weighed(at pub: String) -> String { "Weighed anchor at \(pub)." }
    /// After a state lapses on its own.
    public static let lapsed = "You're dark again."

    // MARK: The header lantern (VoiceOver)

    public static func spokenLantern(_ phase: HarbourPhase, seenBy: SeenBy) -> String {
        let by = seenBy == .crew ? "seen by your crew" : "seen by your crew and the harbour"
        switch phase {
        case .dark: return "Harbour. You're dark."
        case .underWay(let pub): return "Harbour. Bound for \(pub.name), \(by)."
        case .anchored(let pub): return "Harbour. At anchor at \(pub.name), \(by)."
        }
    }

    // MARK: The stand view

    public static let standLabel = "Riding light · at anchor"
    public static let roomAtOurTable = "Room at our table"
    /// "The Ship's Lantern · lowers itself at 23:11".
    public static func standFoot(pub: String, lowers time: String) -> String { "\(pub) · lowers itself at \(time)" }
    public static func standSeenBy(_ s: SeenBy) -> String { s == .crew ? "Seen by crew" : "Seen by crew and harbour" }

    public static func spokenStand(pub: String, lowers time: String, callsign: Callsign?) -> String {
        let head = callsign.map { "\($0.text). " } ?? ""
        return head + "Riding light up at \(pub). Room at our table. Lowers itself at \(time)."
    }

    // MARK: Joining

    public static let joinTitle = "The harbour"
    /// Strangers are never "who": crew see each other, everyone else a count.
    public static let joinLede = "See your crew under way and at anchor, and a rounded count at each pub."
    public static let joinFacts = [
        "Off until you choose, every night. You go dark at 06:00, and when you leave the pub.",
        "Your crew, friends you bring aboard by matching three words, see your pub.",
        "Everyone else sees only a rounded count, from three up, like \u{201C}a few at anchor\u{201D}. Never who.",
        "Binnacle never sends where you are, where you've been, or when you'll get there. Only the pub you choose.",
    ]
    public static let ageLine = "I'm 18 or over, and of legal drinking age where I live"
    public static let consentLine = "Joining accepts the Harbour terms. Leave at any time in Settings, and everything is deleted."
    public static let join = "Join the harbour"
    public static let notNow = "Not now"
    public static let joinFooter = "For going out with friends. Your crew see your pub; everyone else in the harbour sees only rounded counts."
    public static let under18 = "The harbour is for people 18 and over."
    public static let noAppAttest = "The harbour needs a feature this iPhone doesn't have."

    // MARK: Bringing aboard

    public static let showCode = "Show your code"
    public static let scanCode = "Scan a code"
    public static let sendLink = "Send a link"
    /// Under the code. `minutes` is 5 for a code.
    public static func goodFor(minutes: Int) -> String { "Good for \(minutes) minute\(minutes == 1 ? "" : "s")" }
    /// When B scans: "Rona is asking to come aboard."
    public static func asking(_ name: String) -> String { "\(name) is asking to come aboard." }
    public static let compareWords = "Check that both phones show the same three words."
    public static let compareWordsByLink = "Read the three words to each other on a call. Bring aboard only if they match."
    public static let notThem = "Not them"
    public static let theirName = "Their name"
    public static let yourName = "Your name for new crew"
    public static let yourNameFooter = "Your name is offered once, when you come aboard. Each friend can change it on their own phone."
    public static let nameRule = "1 to 20 letters. Spaces, hyphens and apostrophes are fine."
    /// Done: "Rona is aboard."
    public static func aboard(_ name: String) -> String { "\(name) is aboard." }
    public static let endedNotThem = "Not brought aboard. Nothing was shared."
    public static let codeRanOut = "This code has run out."
    public static let crewFull = "Your crew is full. Remove someone to bring aboard another."
    public static let linkInvitation = "Binnacle Compass · True bearing to the pub"

    // MARK: Settings → Harbour

    public static let howItWorks = "How the harbour works"
    public static let reportProblem = "Report a problem"
    public static let demoHarbour = "Demo harbour"
    public static let leave = "Leave the harbour"
    public static let goDarkFooter = "Hides you from your crew and the harbour at once. No one is told. You also go dark at 06:00, and when you leave a pub."
    public static let reportsFooter = "Reports reach a person at the published address. The demo shows an invented harbour, marked DEMO, and sends nothing."
    public static let leaveFooter = "Deletes everything sealed for your crew, forgets your crew, and withdraws your consent."
    public static let leaveConfirm = "Leave the harbour? Your crew and callsign are forgotten, and everything on the harbour's server is deleted."
    public static let leaveButton = "Leave"
    public static let stay = "Stay"
    public static func removeConfirm(_ name: String) -> String { "Remove \(name) from your crew? They aren't told." }
    public static let updateNeeded = "Update Binnacle to use the harbour."

    // MARK: Reports

    public static func reportCategory(_ c: HarbourAPI.ReportCategory) -> String {
        switch c {
        case .crew: return "Someone in my crew"
        case .under18: return "Someone I think is under 18"
        case .safety: return "A safety worry"
        case .other: return "Something else"
        }
    }

    public static let reportPrompt = "What happened? Optional."
    public static let replyAddress = "Reply address, optional"
    public static let reportSent = "Sent. A person reads every report."

    // MARK: How the harbour works

    public static let howParagraphs = [
        "The harbour is for going out with friends. Each night starts dark. You choose to show yourself under way to a pub, or at anchor at one, and you go dark at 06:00, when you leave, or when you say so.",
        "Your crew are friends you bring aboard by matching three words on both phones. They see your pub and can steer for it. Everyone else in the harbour sees only rounded counts at each pub, from three people up, a little late, and never who.",
        "Binnacle never sends where you are, how far off you are, or when you'll arrive. With Seen by on crew only, the harbour's server never learns your pub.",
        "A riding light is the lamp a ship shows at anchor. Here it says there's room at your table. It came from the signal book's flag K, \u{201C}I wish to communicate with you\u{201D}. Others see that a pub has one once three or more are at anchor there; they find the table by the phone lying face up with its lamp lit. It lowers itself after 3 hours.",
        "Moving on is flag P, the Blue Peter: the ship is about to sail. Only your crew see it.",
        "A callsign, if you turn one on, is two words from Binnacle's lists. Your crew see it beside your name; anyone in the room sees it on your stand view. It never goes through the server.",
    ]

    // MARK: Errors and limits

    /// When a write is held back by the hourly limit. `time` comes formatted.
    public static func held(until time: String) -> String { "Saved. The harbour takes it at \(time)." }
    public static let heldForTheNight = "The harbour has taken all the changes it can from this phone tonight."

    // MARK: Before the harbour opens, and waiting

    /// The sheet, bring aboard and Report while the app has no harbour to ask.
    public static let notOpenYet = notOpen + "."
    /// Under Join while the harbour isn't open: joining is consent on this
    /// phone only, so it can come first.
    public static let notOpenYetJoin = "You can join now. The harbour opens later."
    public static let cameraOff = "Binnacle needs the camera to scan a code. Turn it on in Settings."
    /// A's code is up and no one has scanned it.
    public static let waitingForScan = "Waiting for your friend to scan it."
    /// One side has answered and waits for the other phone.
    public static let waitingForReply = "Waiting for their phone."
    /// Left while offline: the phone forgot everything at once, and the
    /// server's copy goes when the leave reaches it.
    public static let leavePending = "You've left. The harbour's copy is deleted when this phone is next online."

    // MARK: The screens' own words (H3)

    /// Menu buttons, as the rest of the app words them.
    public static let done = "Done"
    public static let cancel = "Cancel"
    public static let save = "Save"
    public static let send = "Send"
    public static let openSettings = "Open Settings"
    /// A brass toggle's value for VoiceOver.
    public static let switchOn = "On"
    public static let switchOff = "Off"
    /// The hint on the board-style switches in the sheet.
    public static let switchHint = "Swipe up or down to throw it."
    /// The header lantern's VoiceOver hint.
    public static let lanternHint = "Opens the harbour."
    /// The demo's VoiceOver prefix, beside the engraved DEMO: "Demo. Harbour. You're dark."
    public static func spokenDemo(_ line: String) -> String { "Demo. " + line }
    /// A crew row whose pub is the plate's; the sheet sets it in capitals.
    public static let here = "Here"
    /// The sheet's counts while the first look is out, and a bring-aboard
    /// step on its way to the harbour.
    public static let askingTheHarbour = "Asking the harbour."
    /// The words in `consentLine` that open the terms (How the harbour works until the lawyer's terms exist).
    public static let harbourTerms = "Harbour terms"
    /// Under the code: "Islay · good for 5 minutes".
    public static func codeCaption(name: String, minutes: Int) -> String {
        "\(name) · good for \(minutes) minute\(minutes == 1 ? "" : "s")"
    }
    public static let scanHint = "Point the camera at your friend's code."
    /// Drop anchor's VoiceOver hint. `pub` is its name.
    public static func dropAnchorHint(_ pub: String) -> String { "Shows you at anchor at \(pub)." }
    public static let weighAnchorHint = "Goes dark at once."
    /// The report's category picker.
    public static let reportAbout = "About"
    /// Report and bring aboard in the demo, which sends nothing.
    public static let demoSendsNothing = "The demo harbour sends nothing."
    /// Settings' Demo harbour switch while you're showing: the demo would
    /// put invented state in front of yours while yours stays live (a default).
    public static let demoNeedsDark = "Go dark first. The demo can't stand in for you while you're showing."

    /// Every fixed line and a sample of each made one, for the tests that keep them clean.
    public static var all: [String] {
        let pub = "The Ship's Lantern"
        let hp = HarbourPub(place: "I63802885C8189B2B", name: pub, coordinate: Coordinate(latitude: 55.976, longitude: -3.17))
        let grey = Callsign(qualifier: 0, name: 0)
        var lines = [harbour, underWay, atAnchor, dark, crew, ridingLight, movingOn, dropAnchor, weighAnchor, steerFor,
                     stopSteering, bringAboard, bringAboardMore, goDarkNow, callsign, newCallsign,
                     crewAtAnchor, aRidingLight, nothingToReport, noWord, uncharted, demo,
                     sheetTitle, atPub(pub), ridingLightThere, countsFooter, yourCrew, crewFooter, noCrewYet,
                     removeFromCrew, report, aboardSince("10 Dec"), you, seenBy, crewOnly, crewAndHarbour,
                     anchorNeedsArrival("60 m"), underWayNeedsPub, ridingLightNote, ridingLightAtAnchorOnly,
                     ridingLightLowers("23:11"), ridingLightLowered, movingOnNote, youFooter, gettingHome,
                     callsignNote, callsignKeptNote, weighed(at: pub), lapsed,
                     standLabel, roomAtOurTable, standFoot(pub: pub, lowers: "23:11"),
                     spokenStand(pub: pub, lowers: "23:11", callsign: grey), spokenStand(pub: pub, lowers: "23:11", callsign: nil),
                     joinTitle, joinLede, ageLine, consentLine, join, notNow, joinFooter, under18, noAppAttest,
                     showCode, scanCode, sendLink, goodFor(minutes: 5), goodFor(minutes: 15), asking("Rona"), compareWords,
                     compareWordsByLink, notThem, theirName, yourName, yourNameFooter, nameRule, aboard("Rona"),
                     endedNotThem, codeRanOut, crewFull, linkInvitation,
                     howItWorks, reportProblem, demoHarbour, leave, goDarkFooter, reportsFooter, leaveFooter, leaveConfirm,
                     leaveButton, stay, removeConfirm("Rona"), updateNeeded, reportPrompt, replyAddress, reportSent,
                     held(until: "22:00"), heldForTheNight,
                     notOpen, notOpenYet, notOpenYetJoin, cameraOff, waitingForScan, waitingForReply, leavePending,
                     done, cancel, save, send, openSettings, switchOn, switchOff, switchHint, lanternHint,
                     spokenDemo(spokenLantern(.dark, seenBy: .crew)), here, askingTheHarbour, harbourTerms,
                     codeCaption(name: "Islay", minutes: 5), codeCaption(name: "Islay", minutes: 15), scanHint,
                     dropAnchorHint(pub), weighAnchorHint, reportAbout, demoSendsNothing, demoNeedsDark]
        lines += joinFacts + howParagraphs
        if let grey { lines.append(tonight(grey)) }
        lines += [nil, .underWay, .anchored].map(position)
        lines += AnchoredCount.allCases.compactMap(anchored) + AnchoredCount.allCases.compactMap(anchoredShort)
        lines += HeadingCount.allCases.compactMap(heading)
        lines += SeenBy.allCases.flatMap { [seenBy($0), standSeenBy($0)] }
        lines += CallsignSetting.allCases.map(callsignSetting)
        lines += HarbourAPI.ReportCategory.allCases.map(reportCategory)
        lines += plateLines
        let phases: [HarbourPhase] = [.dark, .underWay(hp), .anchored(hp)]
        for phase in phases {
            lines += [standing(phase, end: "23:11"), standing(phase, end: nil)]
            lines += SeenBy.allCases.map { spokenLantern(phase, seenBy: $0) }
        }
        for reading in crewReadings(hp) {
            lines += [crewLine(reading, here: true), crewLine(reading, here: false),
                      spokenCrew(label: "Ailsa", callsign: grey?.text, reading: reading),
                      spokenCrew(label: "Ailsa", callsign: nil, reading: reading)]
        }
        return lines
    }

    /// Every plate row the harbour can show, left, right and spoken.
    public static var plateLines: [String] {
        var lines: [String] = []
        for reading in plateReadings {
            for crew in [false, true] {
                let row = plateRow(reading, crewAtAnchor: crew)
                lines += [row.left, row.spoken] + [row.right].compactMap { $0 }
            }
        }
        return lines.filter { !$0.isEmpty }
    }

    /// Every reading the plate row can be asked for.
    public static var plateReadings: [TallyReading] {
        var readings: [TallyReading] = [.nothingToReport, .waiting, .noWord, .uncharted, .notOpen]
        for a in AnchoredCount.allCases {
            for h in HeadingCount.allCases {
                for r in [false, true] {
                    let t = PlaceTally(anchored: a, heading: h, riding: r)
                    if !t.isNothing { readings.append(.tally(t)) }
                }
            }
        }
        return readings
    }

    static func crewReadings(_ pub: HarbourPub) -> [CrewReading] {
        var out: [CrewReading] = [.dark, .noWord]
        for way in HarbourWay.allCases {
            for riding in [false, true] {
                for movingOn in [false, true] where !(riding && way == .underWay) {
                    out.append(.showing(way: way, pub: pub, riding: riding, movingOn: movingOn))
                }
            }
        }
        return out
    }
}
