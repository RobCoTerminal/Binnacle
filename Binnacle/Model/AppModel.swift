import SwiftUI
import CoreLocation
import OSLog
import BinnacleCore

/// Something kept and shown: a pin, a promotion's paper, or (for sharing
/// only) the service record.
enum Keepsake: Hashable, Identifiable {
    case pin(EarnedBadge)
    case promotion(Promotion)
    case serviceRecord

    var id: String {
        switch self {
        case .pin(let badge): "pin-\(badge.id.rawValue)"
        case .promotion(let promotion): "promotion-\(promotion.rank.tier)"
        case .serviceRecord: "service-record"
        }
    }

    /// What the shared file is called: "Binnacle Scapa Flow.png".
    var title: String {
        switch self {
        case .pin(let badge): BadgeCatalog.definition(badge.id).title
        case .promotion(let promotion): promotion.rank.title
        case .serviceRecord: KeepsakeCopy.serviceRecord
        }
    }
}

/// The award sheet's pages: the new pins in catalogue order, then the
/// promotion, if the log crossed a threshold.
struct AwardPresentation: Identifiable {
    let id = UUID()
    let keepsakes: [Keepsake]
}

/// The opening of a survey, counted on the plate and the status line:
/// soundings started, of those known to be needed now (underfoot, and the
/// firm disc while a pick waits). The total grows when a square comes back
/// full and is split.
struct SurveyProgress: Equatable {
    var started: Int
    var of: Int
}

/// What Settings reads out about the chart in use.
struct SurveyReadout: Equatable {
    /// When the chart in use was surveyed; nil until it has a sounding.
    var surveyedAt: Date?
    /// How far round you every pub is charted, metres, to 10 m.
    var soundRadius: Double = 0
    /// Pubs charted within that.
    var pubs = 0
    /// Requests the chart has made, for Google Places only.
    var googleRequests: Int?
    /// A survey that was due couldn't be made: the time of the one still in use.
    var outOfReachSince: Date?
    /// Google's allowance for the night is spent: Survey again can sound nothing before 06:00.
    var nightSpent = false
}

/// Everything the screens read: where you are, which way you face, which pub
/// the needle is set to, how the board's switches are set, and the log.
@MainActor
@Observable
final class AppModel {
    enum LocationAccess { case undetermined, denied, granted }

    enum SearchState: Equatable {
        case waiting
        case searching
        case ready
        case empty
        case failed(String)
    }

    // Where you are
    private(set) var coordinate: Coordinate?
    private(set) var accuracy: Double?
    /// A fix taken as where you are (`ServiceRules.acceptsFix`: a fresh one,
    /// or with Precise Location off any) has come since the screen was last
    /// brought back (`start()`): the coordinate is where you are, not where
    /// the app was last used. Nothing is surveyed or picked from a coordinate
    /// that isn't.
    private(set) var hasFix = false
    /// That fix was fresh when it came (`ServiceRules.isFresh`), as logging an
    /// arrival needs. With Precise Location off it may not have been.
    private(set) var fixIsFresh = false
    private(set) var heading: Double?
    /// A heading has arrived at least once. Stored, so views that only need to
    /// know there's a compass aren't redrawn with every new heading.
    private(set) var hasCompass = false
    /// True north minus magnetic north here, degrees. The instrument adds it to
    /// Core Motion's heading when that's only magnetic.
    private(set) var declination: Double?
    private(set) var compassNeedsSwinging = false
    private(set) var access: LocationAccess = .undetermined
    /// Location is on with Precise Location off: fixes a kilometre or more
    /// out, too rough to point at the right pub or to log an arrival. The
    /// status line offers to turn it on. The demo's `-accuracy reduced` shows it.
    private(set) var approximate = false
    /// Precise Location was asked for this launch, unprompted: once only
    /// (`askForPreciseOnce`).
    @ObservationIgnored private var askedForPrecise = false

    // What the needle points at
    private(set) var search: SearchState = .waiting
    private(set) var bearings: [Bearing] = []
    private(set) var targetID: String?

    // The course. The card and pointer themselves move in InstrumentDriver.
    private(set) var isOnCourse = false

    // The board's switches
    /// The pint (the chosen pub) or north, like any compass. Kept as it was left.
    private(set) var needle: NeedleMode
    /// On foot, or by road as a passenger. The ship reads as on foot again
    /// from the next night (`PassagePolicy`).
    private(set) var passage: PassageMode
    /// The ship was thrown for the first time: the passenger order is up, and
    /// on foot stays in force until it's answered.
    private(set) var passengerOrderPending = false
    /// A fresh pick (a first bearing, a passage thrown, a bearing retaken) is
    /// waiting for routes, for at most `RoutePlanner.pickWait`. The needle
    /// stays where it is until it resolves.
    private(set) var pickPending = false
    /// When the passenger order was accepted under the current terms. Nil in the demo.
    private(set) var passengerOrderAcceptedAt: Date?
    /// The tour asks the board to open (true) or shut; CompassScreen does it and clears this.
    var boardRequest: Bool?

    // The harbour
    /// A crew member's pub the needle is steered for (the harbour sheet's
    /// Steer for), until "Back to the nearest", a retaken bearing, a choice
    /// by hand on the plate, or 06:00. It's pinned among the bearings, the
    /// charted pub with the same Place ID if there is one, and the needle stays on it.
    private(set) var steering: HarbourPub?
    @ObservationIgnored private var steeringUntil: Date?
    /// Set by `HarbourModel` once someone has joined (or the demo harbour is
    /// on), nil otherwise, so none of this costs anything before then.
    /// Called when the plate's pubs or the needle's pub may have changed.
    @ObservationIgnored var onPlateChanged: (() -> Void)?
    /// Called with each fix taken while the screen's in use. Set only while
    /// you're at anchor, so the harbour can renew or weigh it.
    @ObservationIgnored var onFix: ((HarbourFix) -> Void)?
    /// The pubs and the needle's pub as the harbour last heard of them.
    @ObservationIgnored private var plateSignature: Int?

    // The log
    private(set) var logbook: Logbook
    private(set) var earned: [BadgeID: EarnedBadge]
    private(set) var isLogging = false
    private(set) var notice: String?
    var award: AwardPresentation?

    let isDemo: Bool
    private let location: LocationService
    private let store: LogbookStore?
    /// Set when the last write failed; the next stop() writes again.
    private var logIsUnsaved = false
    let haptics: Haptics

    // The survey: the pubs charted round where it started, in memory only.
    /// The opening of a survey, while it's counted (`opening`).
    private(set) var surveyProgress: SurveyProgress?
    /// Settings' footer; assigned only when it changes.
    private(set) var surveyReadout = SurveyReadout()
    /// When Survey again works again: `Survey.byHandGap` after any survey
    /// starts, or later while the charts hold the survey back. Never set in the demo.
    private(set) var surveyAgainAt: Date?
    /// Why it waits: the charts hold the survey back (true), or one just started.
    private(set) var surveyAgainHeld = false
    @ObservationIgnored private var chart: Chart?
    /// Answers for an older chart are dropped.
    @ObservationIgnored private var chartGeneration = 0
    @ObservationIgnored private var provider: any PubProvider
    @ObservationIgnored private var inFlight: Set<TileKey> = []
    @ObservationIgnored private var soundingTasks: [TileKey: Task<Void, Never>] = [:]
    @ObservationIgnored private var surveyBudget: SurveyBudget
    /// `ServiceRules.nightKey` of the night the budget is counting.
    @ObservationIgnored private var budgetNight: String?
    /// The other sources' budgets, kept for the life of the process, so
    /// switching the source in Settings and back doesn't start Google's
    /// night again; only a relaunch does.
    @ObservationIgnored private var parkedBudgets: [SourceTraits: (budget: SurveyBudget, night: String?)] = [:]
    /// Google turned the "pub" type away and "bar" answered: from then on,
    /// for the life of the process, it's asked for bars from the start.
    @ObservationIgnored private var googleBarsOnly = false
    /// Apple Maps only, for the life of the process: a remembered cap would
    /// go wrong if Apple ever lowered it.
    @ObservationIgnored private var observedCap = ObservedCap()
    /// A sounding failed: nothing is asked again before this.
    @ObservationIgnored private var retryAfter: Date?
    /// No sounding can go now: a retry is pending, or the budget refused one
    /// with nothing in flight. A pick waiting for the chart stops waiting.
    @ObservationIgnored private var surveyHeld = false
    /// The one wake-up that calls `surveyIfNeeded()` again (a retry, a
    /// throttle, the minute's allowance), and when it's set for.
    @ObservationIgnored private var wakeTask: Task<Void, Never>?
    @ObservationIgnored private var wakeAt: Date?
    /// A pick was taken before the chart stood firm round you (its deadline
    /// ran out, or the budget held the survey): the pubs it chose from. The
    /// firm disc is sounded on, and once it stands, if it turned up a better
    /// pub than any of these, the needle moves to it, once.
    @ObservationIgnored private var pickCutShort: Set<String>?
    /// A by-hand survey's pick resolved before any sounding came back: its
    /// line is said when the first one for that chart does.
    @ObservationIgnored private var surveyLineOwed: Int?
    /// The chart's opening is being counted on the plate.
    @ObservationIgnored private var opening = false
    @ObservationIgnored private var openingStarted = 0
    /// The last survey that was sounded, while a chart that replaced it (and
    /// carries its pubs) has no sounding of its own yet.
    @ObservationIgnored private var replacedSurveyAt: Date?
    @ObservationIgnored private var outOfReachSince: Date?
    /// `-survey sounding|again`: the demo's survey held at 3 of 7 for CI.
    @ObservationIgnored private let surveyHold: String?
    @ObservationIgnored private var demoTask: Task<Void, Never>?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    @ObservationIgnored private var setOff: [String: Double] = [:]
    @ObservationIgnored private var quadrant: Int?

    // Routes. Asked for only on the screen, with the needle on the pub, and
    // only of Apple Maps for pubs Apple Maps found.
    @ObservationIgnored private var routes = RouteBook()
    @ObservationIgnored private var routeBudget = RouteBudget()
    @ObservationIgnored private var routeTask: Task<Void, Never>?
    /// Counts route batches, so a batch that was cancelled or replaced can't end the current one.
    @ObservationIgnored private var routeBatch = 0
    private let routeProvider = AppleRouteProvider()
    @ObservationIgnored private var pickDeadlineTask: Task<Void, Never>?
    @ObservationIgnored private var pickReason: PickReason?
    /// Between start() and stop(): the screen is in use.
    @ObservationIgnored private var isActive = false
    /// When the screen was last sent away with a fix (`hasFix`) to its name
    /// (`Reopening.awaySince`).
    @ObservationIgnored private var stoppedAt: Date?
    /// How long it was away, from start() until the first fix judges
    /// whether to take a fresh pick (`Reopening`).
    @ObservationIgnored private var awayFor: TimeInterval?
    /// The demo's passenger order, accepted for this run only. Nothing is stored.
    @ObservationIgnored private var demoOrderAccepted: Bool
    /// `PubSource.usesGoogle`, read at launch and whenever the source is taken
    /// up again (Settings changed the source or the key, or Survey again was
    /// pressed), so a rerank never reads the Keychain.
    @ObservationIgnored private var searchUsesGoogle = false
    /// Until then, VoiceOver's notes are held back and queued. Set when the
    /// passenger order card closes: focus moves back to the passage switch,
    /// so what the ship picked is said after the switch has been read, not
    /// under it. It runs past the pick's wait for routes, since on a phone
    /// the first throw of the ship has none to hand.
    @ObservationIgnored private var queueNotesUntil = Date.distantPast

    private enum PickReason { case first, passage, retake, survey }

    private static let surveyLog = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Binnacle", category: "survey")

    init(demo: Bool = LaunchOptions.isDemo) {
        isDemo = demo
        location = LocationService()
        haptics = Haptics()
        let initial: Logbook
        if demo {
            store = nil
            initial = Demo.logbook(now: Date())
        } else {
            let standard = LogbookStore.standard
            store = standard
            initial = standard.load()
        }
        logbook = initial
        earned = BadgeEvaluator.evaluate(initial)
        provider = PubSource.provider(demo: demo)
        surveyBudget = Self.budget(for: provider.traits)
        surveyHold = demo ? LaunchOptions.survey : nil

        if demo {
            // -needle and -passage set the switches for this launch only; -passage road counts as accepted.
            needle = LaunchOptions.needle ?? .pub
            passage = LaunchOptions.passage ?? .foot
            demoOrderAccepted = LaunchOptions.passage == .road
        } else {
            needle = Preferences.needle
            passage = PassagePolicy.passage(stored: Preferences.storedPassage, chosenAt: Preferences.passageChosenAt, now: Date(), in: .current)
            demoOrderAccepted = false
            searchUsesGoogle = PubSource.usesGoogle
            if !PassagePolicy.needsConfirmation(acceptedVersion: Preferences.passengerTermsVersion) {
                passengerOrderAcceptedAt = Preferences.passengerTermsAcceptedAt
            }
        }

        location.onLocation = { [weak self] in self?.locationDidChange() }
        location.onHeading = { [weak self] in self?.headingDidChange() }
        location.onAuthorization = { [weak self] in self?.authorizationDidChange() }
        authorizationDidChange()
    }

    // MARK: Lifecycle

    func start() {
        if !isActive { awayFor = stoppedAt.map { Date().timeIntervalSince($0) } }
        isActive = true
        checkNight()
        checkSteering()
        if isDemo {
            startDemo()
        } else {
            location.start()
            askForPreciseOnce()
        }
        // Looks only with a fix taken since: where the screen was last left
        // isn't where it's opened now, and a chart begun there would spend
        // Google requests on the wrong place. The first fix looks.
        surveyIfNeeded()
    }

    func stop() {
        isActive = false
        // A visit that ended before a fix came doesn't start the time
        // away again: it runs on from the last visit that had one.
        stoppedAt = Reopening.awaySince(stoppedAt, puttingAwayAt: Date(), hadFreshFix: hasFix)
        if hasFix { hasFix = false }
        if fixIsFresh { fixIsFresh = false }
        cancelRoutes()
        demoTask?.cancel()
        demoTask = nil
        // Nothing wakes the survey while the screen's away; start() looks again.
        wakeTask?.cancel()
        wakeTask = nil
        wakeAt = nil
        // A pick still waiting stays pending, with no deadline: the first
        // fix when the screen is back sets one again (`reopened`), so
        // nothing is picked, felt or said from here meanwhile.
        pickDeadlineTask?.cancel()
        pickDeadlineTask = nil
        surveyLineOwed = nil
        location.stop()
        if logIsUnsaved {
            logIsUnsaved = !(store?.save(logbook) ?? true)
        }
    }

    func requestLocation() {
        location.requestAuthorization()
    }

    /// With Precise Location off, asks for it while the app is in use, once a
    /// launch and only when the screen is up: taking a bearing is what needs
    /// it, and that starts as the app opens. A launch that was refused isn't
    /// asked again; the status line's Turn on Precise Location asks then.
    private func askForPreciseOnce() {
        guard !isDemo, isActive, !askedForPrecise, access == .granted, location.reducedAccuracy else { return }
        askedForPrecise = true
        location.requestPrecise { _ in }
    }

    /// The status line's Turn on Precise Location: asks for it while the app
    /// is in use, or where iOS won't ask, opens Binnacle's page in Settings,
    /// which has the switch. Nothing in the demo.
    func turnOnPrecise(openSettings: @escaping @MainActor @Sendable () -> Void) {
        guard !isDemo else { return }
        location.requestPrecise { shown in
            if !shown { openSettings() }
        }
    }

    // MARK: Derived

    var target: Bearing? { bearings.first { $0.pub.id == targetID } }
    var targetIndex: Int? { bearings.firstIndex { $0.pub.id == targetID } }

    /// Where the pointer is aimed: the chosen pub's true bearing, or north.
    var pointerBearing: Double? { needle == .north ? 0 : target?.bearing }

    /// A pub you're standing at, if the fix is good enough to say so: a fresh
    /// one, taken since the screen came back, never where it was last left.
    /// The straight line, whatever the needle points at and whatever the passage.
    var arrival: Bearing? {
        ServiceRules.arrival(in: bearings, accuracy: accuracy, fresh: hasFix && fixIsFresh)
    }

    /// The pub you last arrived at, until `ServiceRules.keepsArrivalRoom` lets
    /// it go: a fresh fix that puts you clear of 120 m from it (the whole of
    /// its circle, if it's less certain than 65 m), or the pub gone from the
    /// bearings. The compass screen keeps the arrival room open for it, so a
    /// fix that wanders at the door, or a stale one indoors, doesn't open and
    /// shut the room under the plate. Set whenever `arrival` appears
    /// (`rerank`), let go by a fix (`apply`), or at once when location is
    /// off or only approximate, where no fix could say you're at the door.
    /// Kept while the screen's away (`stop()` keeps the bearings too), so
    /// reopening the app at the pub doesn't move the dial (a default).
    private(set) var arrivalHeld: Pub?

    /// The passage's times are straight-line estimates (offline, throttled,
    /// Google Places, `-routes off`), not routes.
    var timesAreEstimates: Bool {
        if let figures = target?.passage { return figures.isEstimate }
        return figureSource == .estimates
    }

    /// Whether throwing the ship needs the passenger order first.
    var needsPassengerOrder: Bool {
        isDemo ? !demoOrderAccepted : PassagePolicy.needsConfirmation(acceptedVersion: Preferences.passengerTermsVersion)
    }

    var arrivalAlreadyLogged: Bool {
        guard let arrival else { return false }
        return logbook.hasLogged(pubID: arrival.pub.id, onNightOf: Date(), in: .current)
    }

    var rankProgress: (current: Rank, next: Rank?, fraction: Double) {
        RankLadder.progress(forDistinctPubs: logbook.distinctPubCount)
    }

    /// In steps of 0.005, too small to see, so the verdigris isn't redrawn
    /// every time it's read just because the compass is a moment older.
    var patina: Double {
        let level = Patina.level(distinctPubs: logbook.distinctPubCount, commissionedOn: logbook.commissionedOn, now: Date())
        return (level * 200).rounded() / 200
    }

    var countriesVisited: Int {
        Set(logbook.countedEntries.compactMap { $0.countryCode?.uppercased() }).count
    }

    var earnedInOrder: [EarnedBadge] {
        BadgeCatalog.all.compactMap { earned[$0.id] }
    }

    /// The current rank's promotion, for its paper in the logbook. Nil for Landsman.
    var currentPromotion: Promotion? {
        RankLadder.currentPromotion(in: logbook)
    }

    // MARK: Choosing a pub

    func cycleTarget(_ step: Int) {
        guard needle == .pub, bearings.count > 1 else { return }
        // A choice by hand wins over a pick still waiting for routes, and over
        // one still to be looked at again once the chart stands.
        if pickPending { cancelPick() }
        pickCutShort = nil
        // A choice by hand ends steering for a crew member's pub.
        endSteering()
        let n = bearings.count
        let index = targetIndex ?? 0
        targetID = bearings[((index + step) % n + n) % n].pub.id
        noteSetOff()
        haptics.selection()
        updateCourse()
        // A carried pub kept only because the needle was on it goes now.
        settleChart()
        notePlate()
    }

    /// Counts calls back to the compass from outside the app (the Take a
    /// Bearing control, a widget's link); the compass screen closes whatever
    /// sheet is up when it changes.
    private(set) var compassCalls = 0

    /// The Take a Bearing control, run in the app: back to the compass, and a
    /// fresh bearing.
    func takeBearingFromControl() {
        compassCalls += 1
        retakeBearing()
    }

    /// A widget's link (`binnacle://compass`): back to the compass, as it is.
    func openCompassFromLink() {
        compassCalls += 1
    }

    /// Point at whatever is best from here, now: a fresh pick, which may wait
    /// a moment for routes. Nothing to retake in north mode.
    func retakeBearing() {
        guard needle == .pub, !bearings.isEmpty else { return }
        endSteering()
        startPick(.retake, waivingGap: true)
    }

    // MARK: Steering for crew

    /// Steer for a crew member's pub (the harbour's Steer for): the needle
    /// goes to it at once and stays there, whatever's nearer, until "Back to
    /// the nearest", a retaken bearing, a choice by hand, or `until` (06:00).
    /// The pub is the one its Place ID names (`CrewNote.pub(lookedUp:)`), and
    /// the charted pub with that ID stands for it, so the log counts it once.
    func steer(for pub: HarbourPub, until end: Date) {
        guard HarbourAPI.isPlaceID(pub.place) else { return }
        if pickPending { cancelPick() }
        pickCutShort = nil
        steering = pub
        steeringUntil = end
        let before = targetID
        rerank()
        if targetID != before { haptics.selection() }
    }

    /// "Back to the nearest": the needle takes a fresh pick, as a retaken bearing does.
    func stopSteering() {
        guard steering != nil else { return }
        endSteering()
        rerank()
        if needle == .pub, !bearings.isEmpty {
            startPick(.retake, waivingGap: true)
        } else if let first = bearings.first, first.pub.id != targetID {
            targetID = first.pub.id
            updateCourse()
            notePlate()
        }
    }

    private func endSteering() {
        guard steering != nil else { return }
        steering = nil
        steeringUntil = nil
    }

    /// The pub made from a crew member's note when their pub is past the
    /// survey's reach: pinned among the bearings, never asked about.
    static func isFromCrewNote(_ pub: Pub) -> Bool { pub.id.hasPrefix(crewNotePrefix) }
    private static let crewNotePrefix = "harbour:"

    /// The riding light's stand view: the phone lies still on the table, so
    /// the location takes fewer fixes, and the compass's heading comes from
    /// Core Motion alone where it knows true north (`LocationService.setStand`).
    func setStandProfile(_ on: Bool) {
        location.setStand(on, keepHeading: !MotionSensor.shared.knowsTrueNorth)
    }

    /// One fresh fix, for the harbour's renewal while the stand view shows.
    func askForFreshFix() {
        location.askForFreshFix()
    }

    /// Steering ends at 06:00. Checked at each start and each fix.
    private func checkSteering() {
        guard let until = steeringUntil, Date() >= until else { return }
        endSteering()
        rerank()
    }

    /// The bearing to the pub being steered for, if it's among the bearings.
    private var steeredBearing: Bearing? {
        guard let steering else { return nil }
        return bearings.first { $0.pub.placeID == steering.place }
    }

    /// Tells the harbour when the plate's pubs or the needle's pub changed,
    /// once per change. Nothing to do, and nothing worked out, before anyone joins.
    private func notePlate() {
        guard let onPlateChanged else { return }
        var hasher = Hasher()
        hasher.combine(targetID)
        for b in bearings { hasher.combine(b.pub.id) }
        let signature = hasher.finalize()
        guard signature != plateSignature else { return }
        plateSignature = signature
        onPlateChanged()
    }

    // MARK: The switches

    /// Throws the needle. North is a plain compass: only the needle changes;
    /// where you are, the search and the log carry on as before.
    func setNeedle(_ mode: NeedleMode) {
        guard mode != needle else { return }
        needle = mode
        if !isDemo { Preferences.needle = mode }
        if mode == .pub {
            // A pick that waited for the pint runs now, and says where the
            // needle went when it resolves (the switch leaves that to it). A
            // first bearing still waiting for the chart does the same; a
            // by-hand survey's keeps its reason and says the chart instead.
            if pickPending {
                startPick(pickReason == .survey ? .survey : .passage, waivingGap: true)
            } else {
                refreshRoutesIfNeeded()
            }
        } else {
            // A walk in north mode doesn't follow the needle, so it doesn't
            // count for Overland. Back on the pub, what's left is noted afresh.
            setOff.removeAll()
            // No routes while the needle is on north: a pick waits for the
            // pint, unless it's the first bearing or a by-hand survey's, which
            // wait only for the chart and are taken at once if it stands.
            if pickPending, pickRunsNow {
                advancePick()
            } else {
                pickDeadlineTask?.cancel()
                pickDeadlineTask = nil
            }
        }
        noteSetOff()
        updateCourse()
    }

    /// Throws the passage. On foot takes effect at once. The first time the
    /// ship is thrown under these terms, the passenger order goes up instead
    /// and this returns false: the switch is held, and on foot stays in force
    /// until the order is answered.
    @discardableResult
    func requestPassage(_ wanted: PassageMode) -> Bool {
        if wanted == .road, wanted != passage, needsPassengerOrder {
            passengerOrderPending = true
            return false
        }
        setPassage(wanted, bySwitch: true)
        return true
    }

    /// "I'm the passenger" or "Stay on foot". Nothing is asked about who
    /// drives or what anyone drank: the order is an affirmation, not a form.
    func answerPassengerOrder(accepted: Bool) {
        guard passengerOrderPending else { return }
        passengerOrderPending = false
        guard accepted else { return }
        if isDemo {
            demoOrderAccepted = true
        } else {
            let now = Date()
            Preferences.acceptPassengerTerms(at: now)
            passengerOrderAcceptedAt = now
        }
        // The card closing hands VoiceOver back to the passage switch, which
        // reads its new value; a pick that resolves now is said after that.
        queueNotesUntil = Date().addingTimeInterval(RoutePlanner.pickWait + 1)
        setPassage(.road, bySwitch: true)
    }

    /// `-screen passenger`: the order up, as on a first throw of the ship.
    func raisePassengerOrderForDemo() {
        guard isDemo, passage == .foot else { return }
        passengerOrderPending = true
    }

    /// `bySwitch`: the passage switch was thrown, or its order card answered.
    /// VoiceOver reads the switch's new value itself then, so in north mode,
    /// where the pick waits for the pint and nothing else is said, nothing is
    /// added. The nightly reset moves it with no switch in hand, and says so.
    private func setPassage(_ wanted: PassageMode, bySwitch: Bool = false) {
        guard wanted != passage else { return }
        passage = wanted
        if !isDemo { Preferences.setPassage(wanted, at: Date()) }
        // A ride doesn't count for Overland. Back on foot, what's left is noted afresh.
        if wanted == .road { setOff.removeAll() }
        // A batch for the other passage is no use now.
        cancelRoutes()
        rerank()
        startPick(.passage, waivingGap: true)
        // In north mode the pick waits for the pint (unless it's the first
        // bearing, which resolves at once and says where the pub is).
        if needle == .north, pickPending, !bySwitch {
            say(PassageText.announcePassage(passage))
        }
    }

    /// From the next night the ship reads as on foot again. Checked at each
    /// start and each fix.
    private func checkNight() {
        guard !isDemo, passage == .road else { return }
        let now = Date()
        let read = PassagePolicy.passage(stored: Preferences.storedPassage, chosenAt: Preferences.passageChosenAt, now: now, in: .current)
        guard read != passage else { return }
        setPassage(read)
        show(PassageText.newNight)
    }

    /// Settings closed with a different source or key. A new source gets a
    /// new chart, carrying nothing (the old pubs' ids can't be matched). A
    /// new key for the same source keeps the chart and its pubs (Google's
    /// place ids don't depend on the key), and its budget: the next sounding
    /// goes as soon as it's due, without a failure's wait. Soundings still
    /// out were asked with the old key, so they're let go: a refusal of the
    /// old key can't be taken for the new one's.
    func sourceChanged() {
        let before = provider.traits
        takeUpSource()
        clearRetry()
        if provider.traits == before {
            letSoundingsOutGo()
            surveyIfNeeded()
            return
        }
        // With no position since the screen came back, the chart in hand (the
        // old source's) is set aside, and the first fix surveys from the new one.
        guard hasFix, let here = coordinate else {
            setChartAside()
            return
        }
        beginChart(.newSource, from: here, at: Date())
        soundNext()
        updateReadout()
    }

    /// Whether Survey again may be pressed: once a minute at most, measured
    /// from the start of any survey, so taps can't spend Google requests, and
    /// not while the charts hold the survey back.
    var canSurveyAgain: Bool { surveyAgainAt.map { Date() >= $0 } ?? true }

    /// Settings → Charts → Survey again: a new chart from where you are, with
    /// the old one's pubs carried until it stands firm, and a fresh pick at
    /// the end of it, said once. The source is read afresh, so a source
    /// changed in the same visit to Settings is the one surveyed. Returns
    /// whether it surveyed: not before a fix, nor with Google's allowance for
    /// the night spent (Settings' row says which).
    @discardableResult
    func surveyAgain() -> Bool {
        guard canSurveyAgain, hasFix, let here = coordinate else { return false }
        let now = Date()
        let before = provider.traits
        takeUpSource()
        // The same source with its night spent: a new chart could sound
        // nothing, so the one in use stays. (A new source always gets its
        // chart: the old one's pubs can't be matched to it.)
        if provider.traits == before, surveyBudget.nightSpent, budgetNight == ServiceRules.nightKey(now, in: .current) {
            updateReadout()
            return false
        }
        // Asked for by hand: a failure's wait doesn't hold it back.
        clearRetry()
        beginChart(provider.traits == before ? .byHand : .newSource, from: here, at: now)
        startPick(.survey, waivingGap: true)
        updateReadout()
        return true
    }

    // MARK: The log

    func logArrival() {
        guard let arrival, !arrivalAlreadyLogged, !isLogging else { return }
        isLogging = true
        let pub = arrival.pub
        let date = Date()
        let zone = TimeZone.current
        let setOffDistance = setOff[pub.id]
        let demo = isDemo
        Task { [weak self] in
            let place = await PlaceLookup.details(for: pub.coordinate, demo: demo)
            guard let self else { return }
            self.record(LogEntry(
                pubID: pub.id,
                pubName: pub.name,
                coordinate: pub.coordinate,
                date: date,
                timeZoneIdentifier: zone.identifier,
                countryCode: place.countryCode,
                region: place.region,
                locality: place.locality,
                setOffDistance: setOffDistance
            ))
            self.isLogging = false
        }
    }

    func strikeLog() {
        logbook = Logbook(entries: [], commissionedOn: logbook.commissionedOn, serialNumber: logbook.serialNumber)
        store?.save(logbook)
        earned = [:]
    }

    func presentSampleAward() {
        let sample = earnedInOrder.suffix(2)
        if !sample.isEmpty { award = AwardPresentation(keepsakes: sample.map(Keepsake.pin)) }
    }

    /// The award sheet with the current rank's promotion (`-screen promotion`).
    func presentSamplePromotion() {
        if let currentPromotion { award = AwardPresentation(keepsakes: [.promotion(currentPromotion)]) }
    }

    private func record(_ entry: LogEntry) {
        let before = logbook
        logbook.append(entry)
        logIsUnsaved = !(store?.save(logbook) ?? true)
        earned = BadgeEvaluator.evaluate(logbook)
        haptics.success()

        if logIsUnsaved {
            show("Couldn't save the logbook. The entry is kept and will be saved again.")
        } else if logbook.counts(entry) {
            show("Entered in the log.")
        } else if !ServiceRules.isEvening(entry.date, in: entry.timeZone) {
            show("Entered in the log. Daytime visits are kept, but don't count.")
        } else {
            show("Entered in the log. Only two pubs a night count.")
        }

        // New pins in catalogue order, then the promotion: at the log that
        // crosses a threshold, and only then.
        var keepsakes = BadgeEvaluator.newlyEarned(before: before, after: logbook).map(Keepsake.pin)
        if let promotion = RankLadder.newPromotion(before: before, after: logbook) { keepsakes.append(.promotion(promotion)) }
        if !keepsakes.isEmpty { award = AwardPresentation(keepsakes: keepsakes) }
    }

    private func show(_ text: String) {
        notice = text
        noticeTask?.cancel()
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard let self, !Task.isCancelled else { return }
            self.notice = nil
        }
    }

    // MARK: Location

    private func authorizationDidChange() {
        if isDemo {
            approximate = LaunchOptions.reducedAccuracy
            access = .granted
            return
        }
        switch location.authorization {
        case .authorizedAlways, .authorizedWhenInUse: access = .granted
        case .denied, .restricted: access = .denied
        default: access = .undetermined
        }
        let rough = access == .granted && location.reducedAccuracy
        if rough != approximate { approximate = rough }
        // Location off, or Precise Location off: no fix will come that could
        // let go of the arrival room, or log there.
        if arrivalHeld != nil, access != .granted || location.reducedAccuracy { arrivalHeld = nil }
        // Location just allowed with Precise Location off, or turned off since.
        askForPreciseOnce()
    }

    /// Nothing is taken while the screen's away. With Precise Location on,
    /// nor is a fix more than a few seconds old when it arrives: Core
    /// Location often hands over a cached one first, from where the phone
    /// last was. With it off, fixes come only now and then, so any is taken
    /// (`ServiceRules.acceptsFix`), but only a fresh one can log an arrival.
    private func locationDidChange() {
        guard isActive, let fix = location.location, fix.horizontalAccuracy >= 0 else { return }
        let now = Date()
        guard ServiceRules.acceptsFix(age: now.timeIntervalSince(fix.timestamp), reducedAccuracy: location.reducedAccuracy) else { return }
        apply(Coordinate(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude), accuracy: fix.horizontalAccuracy,
              fresh: ServiceRules.isFresh(fixTakenAt: fix.timestamp, now: now))
    }

    private func headingDidChange() {
        let needsSwinging = (location.headingAccuracy ?? 0) > 30
        if needsSwinging != compassNeedsSwinging { compassNeedsSwinging = needsSwinging }
        if location.declination != declination { declination = location.declination }
        if let value = location.heading { apply(heading: value) }
    }

    private func apply(_ here: Coordinate, accuracy: Double, fresh: Bool) {
        checkNight()
        checkSteering()
        let lastFix = coordinate
        let firstSinceStart = !hasFix
        let leftPending = pickPending
        coordinate = here
        self.accuracy = accuracy
        if fixIsFresh != fresh { fixIsFresh = fresh }
        if !hasFix { hasFix = true }
        if search == .waiting { search = .searching }
        rerank()
        // The arrival room (held in `rerank`) is let go only once a fix good
        // enough to say so puts you clear of its pub. Written only when it
        // changes, so walking doesn't redraw the screen for it.
        if arrival == nil, let held = arrivalHeld,
           !ServiceRules.keepsArrivalRoom(for: held.id, in: bearings, accuracy: accuracy, fresh: fresh) {
            arrivalHeld = nil
        }
        surveyIfNeeded()
        if firstSinceStart { reopened(from: lastFix, to: here, leftPending: leftPending) }
        // At anchor, the harbour renews or weighs it from this fix.
        onFix?(HarbourFix(coordinate: here, accuracy: accuracy, fresh: fresh))
    }

    /// The first fix taken since the screen came back. A pick left waiting
    /// when it went away waits again from here, its deadline set afresh.
    /// Otherwise, opened somewhere else or after a long while (`Reopening`),
    /// the needle takes a fresh pick, as a retake does; near where it was
    /// left, and soon, it keeps its pub.
    private func reopened(from lastFix: Coordinate?, to here: Coordinate, leftPending: Bool) {
        let away = awayFor
        awayFor = nil
        if leftPending, pickPending {
            startPick(pickReason ?? .retake, waivingGap: true)
        } else if !pickPending, targetID != nil, Reopening.retakes(lastFix: lastFix, firstFix: here, awayFor: away) {
            startPick(.retake, waivingGap: true)
        }
    }

    private func apply(heading value: Double) {
        let h = Geo.normalize(value)
        heading = h
        if !hasCompass { hasCompass = true }

        // A detent each time a cardinal point passes the lubber line,
        // with a few degrees of hysteresis so a wobble doesn't buzz.
        let q = Int(h / 90)
        let into = h - Double(q) * 90
        if q != quadrant, into > 4, into < 86 {
            if quadrant != nil { haptics.detentTick() }
            quadrant = q
        }
        updateCourse()
    }

    // MARK: The survey

    private static func budget(for traits: SourceTraits) -> SurveyBudget {
        traits == .googlePlaces ? .googlePlaces : .appleMaps
    }

    /// Reads the chosen source afresh: Settings changed it, or Survey again
    /// was pressed there. Each source has a budget of its own, kept for the
    /// life of the process (a relaunch starts them again).
    private func takeUpSource() {
        if !isDemo { searchUsesGoogle = PubSource.usesGoogle }
        // The search now goes to Google Places: a round of Apple routes under way stops now.
        if !figureSource.asksForRoutes, routeTask != nil { cancelRoutes() }
        var next = PubSource.provider(demo: isDemo)
        if googleBarsOnly, var google = next as? GooglePlacesProvider {
            google.barsOnly = true
            next = google
        }
        if next.traits != provider.traits {
            parkedBudgets[provider.traits] = (surveyBudget, budgetNight)
            let parked = parkedBudgets.removeValue(forKey: next.traits)
            surveyBudget = parked?.budget ?? Self.budget(for: next.traits)
            budgetNight = parked?.night
        }
        provider = next
    }

    /// No chart: the source changed before there was a fix to survey
    /// it from. The first fix begins one (`ChartPolicy`'s `.first`).
    private func setChartAside() {
        for task in soundingTasks.values { task.cancel() }
        soundingTasks = [:]
        inFlight = []
        chart = nil
        chartGeneration += 1
        surveyHeld = false
        opening = false
        pickCutShort = nil
        replacedSurveyAt = nil
        outOfReachSince = nil
        if surveyProgress != nil { surveyProgress = nil }
        rerank()
        updateReadout()
    }

    /// At each fix, at start, and when a wake-up falls due: a new chart if
    /// one is due (`ChartPolicy`), then whatever the needle needs sounded.
    private func surveyIfNeeded() {
        guard isActive, hasFix, let here = coordinate else { return }
        if surveyHold == "sounding" {
            holdDemoSounding()
            return
        }
        let now = Date()
        if let retryAfter, now < retryAfter {
            wake(at: retryAfter)
            return
        }
        // A spent survey waits for its soundings out (`ChartPolicy`): the
        // last may chart the ground underfoot, and soundNext begins the new
        // chart once they're in if it didn't.
        if let reason = ChartPolicy.resurvey(chart, from: here, now: now, in: .current, budget: surveyBudget, soundingsOut: inFlight.count) {
            beginChart(reason, from: here, at: now)
        }
        soundNext()
        // Walking, or the hours turning, can make the chart stand firm with
        // no sounding to say so: the old chart's pubs go then too.
        letGoOfCarried()
        updateReadout()
    }

    /// Sets the chart in use aside and starts another from `here`. Leaving
    /// it, its age, its allowance spent with the ground underfoot uncharted
    /// and a survey by hand carry its pubs, unconfirmed, until their ground
    /// is charted again or the new chart stands firm round you
    /// (`letGoOfCarried`), so the plate never goes blank; at 06:00 the hours
    /// belong to another night, and after a change of source the old pubs'
    /// ids can't be matched, so nothing is carried then.
    private func beginChart(_ reason: ChartPolicy.Reason, from here: Coordinate, at now: Date) {
        let carries = reason == .leftChart || reason == .aged || reason == .byHand || reason == .spent
        let carried = carries ? (chart?.candidates(from: here, now: now) ?? []) : []
        if carries, let old = chart {
            // A chart that never got a sounding passes on the survey it carried.
            if old.soundings > 0 { replacedSurveyAt = old.surveyedAt }
        } else {
            replacedSurveyAt = nil
            outOfReachSince = nil
        }
        for task in soundingTasks.values { task.cancel() }
        soundingTasks = [:]
        inFlight = []
        chart = Chart(origin: here, surveyedAt: now, traits: provider.traits, carrying: carried)
        chartGeneration += 1
        surveyHeld = false
        // The next pick decides on the new chart.
        pickCutShort = nil
        let night = ServiceRules.nightKey(now, in: .current)
        if night != budgetNight {
            surveyBudget.startNight()
            budgetNight = night
        } else {
            surveyBudget.startSurvey()
        }
        opening = true
        openingStarted = 0
        if !isDemo {
            surveyAgainAt = now.addingTimeInterval(Survey.byHandGap)
            if surveyAgainHeld { surveyAgainHeld = false }
        }
        #if DEBUG
        Self.surveyLog.debug("survey \(reason.rawValue, privacy: .public): carrying \(carried.count)")
        #endif
        rerank()
    }

    /// The firm disc is wanted while a pick waits on the chart, while
    /// there's no pub on the plate, and after a pick taken before the chart
    /// stood (`pickCutShort`), until it stands.
    private var wantsFirm: Bool { (pickPending && pickRunsNow) || targetID == nil || pickCutShort != nil }

    /// Starts the soundings the needle needs, nearest first: underfoot, then
    /// the firm disc while it's wanted, then the ring ahead (Apple Maps only,
    /// and never into the survey's last `Survey.ringReserve` requests), as
    /// many at once as the source takes and the budget allows. Standing
    /// still with all that charted, it asks for nothing.
    private func soundNext() {
        guard isActive, hasFix, surveyHold != "sounding", let chart, let here = coordinate else { return }
        let now = Date()
        if let retryAfter, now < retryAfter {
            updateProgress()
            return
        }
        let firm = wantsFirm
        let need = chart.need(from: here, now: now)
        let perSounding = chart.traits.requestsPerSounding
        var refused = false
        for tile in need.queue(pickPending: firm) where !inFlight.contains(tile) {
            guard inFlight.count < chart.traits.inFlight else { break }
            // The ring comes last, and stops where, with every sounding out
            // asking all it may, it would reach into the survey's reserve.
            if need.ahead.contains(tile), !surveyBudget.mayRingSound(soundingsOut: inFlight.count, requestsPerSounding: perSounding) { break }
            // Room is kept in the minute for what each sounding out, and
            // this one, may still ask (Apple's "bar").
            guard surveyBudget.take(1, at: now, soundingsOut: inFlight.count, requestsPerSounding: perSounding) else {
                refused = true
                break
            }
            inFlight.insert(tile)
            if opening, need.underfoot.contains(tile) || (firm && need.firm.contains(tile)) { openingStarted += 1 }
            sound(tile, area: chart.area(for: tile))
        }
        surveyHeld = refused && inFlight.isEmpty
        if surveyHeld {
            if let at = surveyBudget.nextChance(after: now, requestsPerSounding: perSounding) {
                // Held by the minute's allowance or a throttle: one check when
                // it lifts, since standing still brings no fix to look again.
                // Survey again waits for it too: pressed now, it could sound nothing.
                wake(at: at.addingTimeInterval(0.5))
                if !isDemo, (surveyAgainAt ?? .distantPast) < at {
                    surveyAgainAt = at
                    if !surveyAgainHeld { surveyAgainHeld = true }
                }
            } else if chart.soundings == 0 {
                // The allowance is spent (the survey's, or Google's night's) and
                // nothing will wake the survey until a new chart is begun. With
                // nothing to offer, the plate says so without promising a retry;
                // with the last survey's pubs carried, they stay in use, said once.
                if bearings.isEmpty {
                    search = .failed(SurveyText.allowanceSpent)
                } else if let since = replacedSurveyAt, outOfReachSince == nil {
                    outOfReachSince = since
                    show(SurveyText.outOfReach(since: clockText(since)))
                }
            } else if ChartPolicy.resurvey(chart, from: here, now: now, in: .current, budget: surveyBudget, soundingsOut: inFlight.count) != nil {
                // The survey's allowance is spent with the ground underfoot
                // uncharted (`ChartPolicy`'s `.spent`): a new chart, carrying
                // this one's pubs, begun by the next look, which standing
                // still wouldn't bring.
                wake(at: now)
            }
        }
        updateProgress()
    }

    private func sound(_ tile: TileKey, area: SoundingArea) {
        let provider = provider
        let source = provider.traits
        let generation = chartGeneration
        soundingTasks[tile] = Task { [weak self] in
            do {
                let answer = try await provider.sound(area)
                self?.soundingReturned(tile, answer, generation: generation, from: source)
            } catch {
                self?.soundingFailed(tile, error, generation: generation)
            }
        }
    }

    private func soundingReturned(_ tile: TileKey, _ answer: Sounding, generation: Int, from source: SourceTraits) {
        guard generation == chartGeneration, let traits = chart?.traits else {
            // An answer for a chart set aside is dropped, but what it cost
            // beyond the request taken for it (Apple's "bar") still counts,
            // against its own source's budget.
            if source == provider.traits {
                surveyBudget.spend(answer.requests - 1, at: Date())
            } else {
                parkedBudgets[source]?.budget.spend(answer.requests - 1, at: Date())
            }
            return
        }
        inFlight.remove(tile)
        soundingTasks[tile] = nil
        let now = Date()
        // Apple says nothing of its cap: full is judged from the longest answer seen.
        let full = traits == .appleMaps
            ? observedCap.isFull(answer.counts)
            : answer.counts.contains { $0 >= traits.cap }
        chart?.record(tile, found: answer.pubs, full: full, requests: answer.requests, askedEverything: answer.askedEverything)
        // One request was taken before it went; Apple's "bar" (or Google's
        // one fallback to bars) is counted now.
        surveyBudget.spend(answer.requests - 1, at: now)
        surveyBudget.succeeded()
        if answer.typesRejected, var google = provider as? GooglePlacesProvider {
            // Google doesn't know "pub" here: bars from the start, one request a sounding.
            googleBarsOnly = true
            google.barsOnly = true
            provider = google
        }
        #if DEBUG
        Self.surveyLog.debug("sounding \(tile.description, privacy: .public) level \(tile.level) counts \(answer.counts.description, privacy: .public) full \(full) requests \(answer.requests)")
        #endif
        retryAfter = nil
        surveyHeld = false
        outOfReachSince = nil
        replacedSurveyAt = nil
        if case .failed = search { search = .searching }
        // Back after the screen went away: charted, but nothing more is
        // sounded, picked, said or felt until the screen is back.
        guard isActive else { return }
        // First, so an opening that's over lets the empty state read.
        updateProgress()
        rerank()
        // Before the pick looks again, so a survey the budget now holds back
        // (Google's ten a minute) lets the pick go ahead on what's charted
        // rather than wait out its deadline.
        soundNext()
        advancePick()
        settleChart()
        if surveyLineOwed == generation {
            surveyLineOwed = nil
            announceSurvey()
        }
        updateReadout()
    }

    /// After each sounding and each pick, once the chart stands firm round
    /// you: the pubs carried from the chart before are let go, all but the
    /// needle's own; and a pick taken before it stood is looked at again, the
    /// needle moving once if the firm disc turned up a better pub than any it
    /// chose from (a tick, like any change of pub, and the plate says it).
    private func settleChart() {
        guard let here = coordinate, let chart, chart.soundings > 0 else { return }
        guard chart.need(from: here, now: Date()).standsFirm else { return }
        letGoOfCarried()
        guard !pickPending, steering == nil, let chosenFrom = pickCutShort else { return }
        pickCutShort = nil
        if let best = bearings.first, best.pub.id != targetID, !chosenFrom.contains(best.pub.id) {
            targetID = best.pub.id
            haptics.selection()
            noteSetOff()
            updateCourse()
            refreshRoutesIfNeeded()
            notePlate()
        }
        updateProgress()
    }

    /// Once the chart stands firm round you, the pubs carried from the chart
    /// before are let go, all but the needle's own, so this never moves the
    /// needle. After a sounding or a pick (`settleChart`), and at each look
    /// (`surveyIfNeeded`), since walking can make the chart stand with no
    /// sounding at all (Google sounds no ring).
    private func letGoOfCarried() {
        guard let here = coordinate, chart?.carried.isEmpty == false else { return }
        if chart?.letGoOfCarried(from: here, now: Date(), keeping: targetID) == true {
            rerank()
        }
    }

    private func soundingFailed(_ tile: TileKey, _ error: Error, generation: Int) {
        guard generation == chartGeneration, let chart else { return }
        inFlight.remove(tile)
        soundingTasks[tile] = nil
        let now = Date()
        #if DEBUG
        Self.surveyLog.debug("sounding \(tile.description, privacy: .public) failed: \(String(describing: error), privacy: .public)")
        #endif
        // A request that cost nothing is given back, so a spell without
        // signal can't spend the survey's allowance (or Google's night's)
        // and leave nothing to wake it: Apple's never cost anything, a
        // throttled one included; Google's only when it never reached
        // Google. Others count.
        if chart.traits != .googlePlaces || PubSource.neverReached(error) {
            surveyBudget.refund(1)
        }
        if case PubSourceError.throttled = error {
            // The budget holds back until the throttle lifts; soundNext sets
            // the one wake-up. Soundings throttled together are one throttle.
            surveyBudget.throttled(at: now)
            guard isActive else { return }
            soundNext()
        } else {
            // Failed after the screen went away: no wait is set, and the
            // survey looks afresh when the screen is back.
            guard isActive else { return }
            // One wait for each attempt, however many soundings were out
            // (30 s, doubling to five minutes).
            let retry = surveyBudget.failed(at: now)
            retryAfter = retry
            surveyHeld = true
            wake(at: retry)
        }
        // A by-hand survey that couldn't sound says so by its notice below, not "Chart surveyed".
        if surveyLineOwed == generation { surveyLineOwed = nil }
        let keyRefused = if case PubSourceError.keyRejected = error { true } else { false }
        if chart.soundings == 0 {
            if bearings.isEmpty { search = .failed(PubSource.describe(error)) }
            // A due survey couldn't be made: the old one's pubs are still in
            // use. Said once, unless it's the key, which is said below.
            if let since = replacedSurveyAt, outOfReachSince == nil {
                outOfReachSince = since
                if !keyRefused { show(SurveyText.outOfReach(since: clockText(since))) }
            }
        }
        // A refused key says so at each attempt, whatever the chart holds:
        // with pubs on the plate (a new key keeps the chart), nothing else
        // would. Not when the plate already says it.
        if keyRefused, search != .failed(PubSource.describe(error)) {
            show(PubSource.describe(error))
        }
        updateProgress()
        advancePick()
        updateReadout()
    }

    /// A new key: the chart stays, but the soundings out are cancelled and
    /// their answers dropped when they come (`chartGeneration`). What they
    /// took stays counted, since they may have reached the source. The
    /// opening's count takes them off again, as they'll be sounded afresh.
    private func letSoundingsOutGo() {
        guard !inFlight.isEmpty else { return }
        if opening, let chart, let here = coordinate {
            let need = chart.need(from: here, now: Date())
            let counted = Set(need.underfoot + (wantsFirm ? need.firm : []))
            openingStarted = max(0, openingStarted - inFlight.filter(counted.contains).count)
        }
        for task in soundingTasks.values { task.cancel() }
        soundingTasks = [:]
        inFlight = []
        // A by-hand survey's line, owed when its first sounding comes, is
        // still owed for the same chart.
        let owed = surveyLineOwed == chartGeneration
        chartGeneration += 1
        if owed { surveyLineOwed = chartGeneration }
        surveyHeld = false
    }

    /// A survey by hand or a new source or key: a failure's wait doesn't
    /// hold it back, and the next failure waits 30 s again.
    private func clearRetry() {
        retryAfter = nil
        surveyBudget.waiveRetry()
    }

    /// One wake-up, replacing any other: a retry, a throttle lifting or the
    /// minute's allowance coming round. Not a loop: it looks once, and sets
    /// another only if there's still something to wait for.
    private func wake(at date: Date) {
        // Nothing wakes the survey while the screen's away; start() looks again.
        guard isActive else { return }
        if wakeAt == date, wakeTask != nil { return }
        wakeTask?.cancel()
        wakeAt = date
        wakeTask = Task { [weak self] in
            let wait = date.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard let self, !Task.isCancelled, self.isActive else { return }
            self.wakeTask = nil
            self.wakeAt = nil
            if let retry = self.retryAfter, retry <= date { self.retryAfter = nil }
            self.surveyIfNeeded()
        }
    }

    /// The plate's count, while the chart's opening is counted. It ends when
    /// nothing counted is left to sound or in flight, or when the survey is
    /// held; soundings after that (walking, the ring) go without a word.
    private func updateProgress() {
        guard surveyHold == nil else { return }
        var progress: SurveyProgress?
        if opening, !surveyHeld, let chart, let here = coordinate {
            let need = chart.need(from: here, now: Date())
            let counted = need.underfoot + (wantsFirm ? need.firm : [])
            if !counted.isEmpty {
                // No more than this survey's budget can still sound: in a dense
                // centre with everything shut, the 2 km disc is far more squares
                // than a survey may ask for.
                let left = surveyBudget.requestsLeft
                let waiting = min(left, counted.filter { !inFlight.contains($0) }.count)
                progress = SurveyProgress(started: openingStarted, of: openingStarted + waiting)
            }
        }
        if progress == nil, opening {
            opening = false
            if bearings.isEmpty { updateSearchState() }
        }
        if progress != surveyProgress { surveyProgress = progress }
    }

    /// Settings' readout, from the chart and where you are now. While a new
    /// chart that carries the last one's pubs has no sounding of its own,
    /// the last survey is still the one in use, and its readout stands.
    private func updateReadout() {
        var readout = SurveyReadout()
        if let chart, chart.soundings == 0, replacedSurveyAt != nil {
            readout = surveyReadout
        } else if let chart, chart.soundings > 0, let here = coordinate {
            readout.surveyedAt = isDemo ? Demo.surveyLabel(sky: LaunchOptions.sky) : chart.surveyedAt
            readout.soundRadius = (chart.soundRadius(from: here) / 10).rounded() * 10
            readout.pubs = chart.count(within: readout.soundRadius, of: here)
            if chart.traits == .googlePlaces { readout.googleRequests = chart.requests }
        }
        readout.outOfReachSince = outOfReachSince
        readout.nightSpent = surveyBudget.nightSpent && budgetNight == ServiceRules.nightKey(Date(), in: .current)
        if readout != surveyReadout { surveyReadout = readout }
    }

    /// A survey's time as the phone's clock shows it; the demo's in London, where it's set.
    func clockText(_ date: Date) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        if isDemo, let london = TimeZone(identifier: "Europe/London") { style.timeZone = london }
        return date.formatted(style)
    }

    /// "5.4 sea miles", in the units chosen in Settings.
    static func distanceText(_ metres: Double, style: DistanceStyle = Preferences.distanceStyle) -> String {
        let reading = DistanceText.reading(metres, style: style)
        return reading.value + " " + reading.unit
    }

    /// `-survey sounding`: the first survey held at 3 of 7, before any bearing.
    private func holdDemoSounding() {
        if search != .searching { search = .searching }
        let held = SurveyProgress(started: 3, of: 7)
        if surveyProgress != held { surveyProgress = held }
    }

    /// Ranks the charted pubs by time for the passage, out to `Survey.reach`.
    /// The needle keeps its pub while you walk and as routes come in: it
    /// moves at a fresh pick, or when its pub drops out.
    private func rerank() {
        guard let here = coordinate else { return }
        let now = Date()
        let source = figureSource
        let mode = passage
        let book = routes
        var charted = chart?.candidates(from: here, now: now) ?? []
        // Steering for a crew member's pub: the charted pub with its Place ID,
        // or one made from the harbour's, pinned even past the survey's reach.
        var steered: Pub?
        if let steering {
            if let match = charted.first(where: { $0.placeID == steering.place }) {
                steered = match
            } else {
                let pub = Pub(id: Self.crewNotePrefix + steering.place, name: steering.name, coordinate: steering.coordinate,
                              source: .appleMaps, placeID: steering.place)
                charted.append(pub)
                steered = pub
            }
        }
        var ranked = PubSelector.rank(charted, from: here, now: now, maxDistance: Survey.reach, passage: mode) { pub, straight in
            source.figures(for: pub, mode: mode, from: here, straightLine: straight, now: now, book: book, demoDetours: Demo.roadDetour)
        }
        if let steered, !ranked.contains(where: { $0.pub.id == steered.id }) {
            let straight = Geo.distance(from: here, to: steered.coordinate)
            ranked.append(Bearing(pub: steered, distance: straight, bearing: Geo.bearing(from: here, to: steered.coordinate),
                                  passage: mode.estimate(straightLine: straight)))
        }
        bearings = ranked

        if bearings.isEmpty {
            targetID = nil
            updateSearchState()
        } else {
            search = .ready
            if let steered {
                if targetID != steered.id { targetID = steered.id }
            } else if targetID == nil {
                // A first bearing: a fresh pick, which may wait a moment for routes.
                if !pickPending { startPick(.first, waivingGap: false) }
            } else if target == nil {
                // The needle's pub dropped out: the best from here, at once.
                targetID = bearings[0].pub.id
            }
            noteSetOff()
        }
        updateCourse()
        refreshRoutesIfNeeded()
        notePlate()
        // The pub you're at holds the arrival room, however `arrival` came
        // (a fix, a survey, routes, steering); only a fix lets it go (`apply`).
        if let pub = arrival?.pub, arrivalHeld?.id != pub.id { arrivalHeld = pub }
    }

    /// With no bearings: still searching while there's no chart, no sounding
    /// yet or the survey's opening is counted (a failure stands meanwhile);
    /// otherwise nothing's open in what's charted.
    private func updateSearchState() {
        guard bearings.isEmpty else { return }
        if chart == nil || chart?.soundings == 0 || opening {
            if case .failed = search {} else if search != .searching { search = .searching }
        } else if search != .empty {
            search = .empty
        }
    }

    /// Overland honours a walk that followed the needle: a set-off distance
    /// is noted only with the needle on the pub and the passage on foot, and
    /// the notes are dropped when the needle goes to north or the ship is thrown.
    private func noteSetOff() {
        guard PassagePolicy.notesSetOff(needle: needle, passage: passage) else { return }
        if let target, setOff[target.pub.id] == nil { setOff[target.pub.id] = target.distance }
    }

    /// No course to be on in north mode, so no "On course", glow or haptic.
    private func updateCourse() {
        guard needle == .pub, let target, let heading else {
            if isOnCourse { isOnCourse = false }
            return
        }
        let off = abs(Geo.signedDelta(from: heading, to: target.bearing))
        let wasOnCourse = isOnCourse
        let onCourse = wasOnCourse ? off < 11 : off < 7
        if onCourse != wasOnCourse { isOnCourse = onCourse }
        if onCourse, !wasOnCourse, isActive { haptics.onCourse() }
    }

    // MARK: Picks and routes

    private var figureSource: FigureSource {
        // Where the search goes now as well as where the pubs came from: after
        // a switch to Google Places, the Apple pubs still held aren't routed
        // by Apple while the new search runs, or if it fails (a rejected key
        // too). Google Places chosen with no key stored searches Apple Maps,
        // so those pubs are routed as ever.
        let chosen: Pub.Source = searchUsesGoogle ? .googlePlaces : .appleMaps
        return FigureSource.choose(isDemo: isDemo, routesOff: LaunchOptions.routesOff, pubSource: chart?.pubs.first?.value.source, chosen: chosen)
    }

    /// The needle may move to another pub now. It waits for the chart to
    /// stand firm round you, then for the round of route requests that
    /// starts, or for its deadline, whichever is first, then takes the best:
    /// `Survey.firstPickWait` for a first bearing and a by-hand survey,
    /// `RoutePlanner.pickWait` otherwise. With nothing to wait for (the demo,
    /// estimates, routes all to hand, the chart firm) it takes it at once.
    private func startPick(_ reason: PickReason, waivingGap: Bool) {
        pickDeadlineTask?.cancel()
        pickDeadlineTask = nil
        pickReason = reason
        pickPending = true
        // This pick waits for the chart itself; an earlier one cut short is moot.
        pickCutShort = nil
        // No routes while the needle is on north. A first bearing or a
        // by-hand survey's pick waits only for the chart, so the plate can say
        // where the pub bears; anything else waits until the needle is back
        // on the pub. (setPassage says what a passage thrown here is now.)
        // Nor without a fix taken since the screen came back, or with it away: the
        // first fix sets the pick going (`reopened`).
        guard pickRunsNow, isActive, hasFix else { return }
        // A round already under way (just started by a rerank) keeps its gap:
        // waiving it now would let the next round follow straight after.
        if needle == .pub, waivingGap, routeTask == nil { routeBudget.waiveGap() }
        // A pick waiting asks for the firm disc round you.
        soundNext()
        advancePick()
        guard pickPending else { return }
        let wait = reason == .first || reason == .survey ? Survey.firstPickWait : RoutePlanner.pickWait
        pickDeadlineTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard let self, !Task.isCancelled, self.isActive else { return }
            // Rank again first, with the routes that came back while it waited;
            // the rest of the round carries on. A pick is pending, so the
            // rerank starts no new one, and the round still running means it
            // asks for no more routes.
            self.rerank()
            self.resolvePick()
        }
    }

    /// Whether a pending pick runs now: with the needle on the pub, or, in
    /// north mode, a first bearing or a by-hand survey's.
    private var pickRunsNow: Bool { needle == .pub || targetID == nil || pickReason == .survey }

    /// The chart stands firm round you for a pick, or no sounding can go
    /// now (the budget's spent, a retry or a throttle is pending), so there's
    /// no use waiting on it.
    private var chartStands: Bool {
        guard let chart, let here = coordinate, !surveyHeld else { return true }
        return chart.need(from: here, now: Date()).standsFirm
    }

    /// After each sounding and wherever a pick may now go ahead: once the
    /// chart stands, the pick waits only for its round of routes, as before.
    private func advancePick() {
        guard pickPending, pickRunsNow, isActive, hasFix, chartStands else { return }
        if needle == .pub {
            refreshRoutesIfNeeded()
            // The round's end resolves it (routeBatchEnded), or the deadline.
            if routeTask != nil { return }
        }
        resolvePick()
    }

    private func resolvePick() {
        pickDeadlineTask?.cancel()
        pickDeadlineTask = nil
        // With the screen away, or no fix since it came back, the pick
        // stays pending for the first fix to set going again.
        guard pickPending, isActive, hasFix else { return }
        pickPending = false
        let reason = pickReason
        pickReason = nil
        if let best = steeredBearing ?? bearings.first {
            let previous = targetID
            targetID = best.pub.id
            if let previous, previous != best.pub.id { haptics.selection() }
            noteSetOff()
            updateCourse()
            notePlate()
        }
        // Taken before the chart stood firm (the deadline, or the budget held
        // the survey): the firm disc is sounded on, and the pick looked at
        // again once it stands (`settleChart`).
        if targetID != nil, let chart, let here = coordinate, !chart.need(from: here, now: Date()).standsFirm {
            pickCutShort = Set(bearings.map(\.pub.id))
        } else {
            pickCutShort = nil
            settleChart()
        }
        switch reason {
        case .passage?: announcePassage()
        case .survey?:
            // Nothing back yet (a slow connection): said when the first sounding is.
            if let chart, chart.soundings == 0, !inFlight.isEmpty {
                surveyLineOwed = chartGeneration
            } else {
                announceSurvey()
            }
        default: break
        }
        // The firm disc is no longer counted unless there's still no pub.
        updateProgress()
        if surveyHold == "again", target != nil {
            // -survey again: a survey under way with a pub on the plate, for CI.
            let held = SurveyProgress(started: 3, of: 7)
            if surveyProgress != held { surveyProgress = held }
        }
    }

    /// The end of a survey asked for by hand, said once: "Chart surveyed: 38
    /// pubs within 6.5 cables." If nothing had come back by its pick's
    /// deadline, it's said when the first sounding does (`surveyLineOwed`).
    /// Not if it couldn't sound at all: offline, the notice "Charts out of
    /// reach. Using the 21:12 survey." says the last survey is still in use;
    /// with Google's allowance for the night spent, Survey again isn't offered
    /// (Settings' row says why).
    private func announceSurvey() {
        guard let chart, chart.soundings > 0 else { return }
        updateReadout()
        let line = SurveyText.surveyed(pubs: surveyReadout.pubs, radius: Self.distanceText(surveyReadout.soundRadius))
        show(line)
        say(line)
    }

    private func cancelPick() {
        pickDeadlineTask?.cancel()
        pickDeadlineTask = nil
        pickPending = false
        pickReason = nil
    }

    private func announcePassage() {
        guard let target, let figures = target.passage else {
            say(PassageText.announcePassage(passage))
            return
        }
        switch passage {
        case .foot: say(PassageText.announcePub(target.pub.name, figures: figures, passage: .foot))
        case .road: say(PassageText.announceRoad(target.pub.name, figures: figures))
        }
    }

    /// VoiceOver's note, held back and queued while its focus is moving.
    private func say(_ text: String) {
        if Date() < queueNotesUntil {
            Announcer.sayAfterFocusMoves(text)
        } else {
            Announcer.say(text)
        }
    }

    /// Asks Apple Maps for the routes that are missing or stale, for a
    /// handful of the nearest pubs, within the budget. One at a time; when the
    /// round ends the pubs are ranked again. Does nothing unless the needle is
    /// on the pub, the screen is in use, the pubs came from Apple Maps (never
    /// in the demo or with Google Places) and no round is running.
    private func refreshRoutesIfNeeded() {
        guard needle == .pub, isActive, routeTask == nil, figureSource.asksForRoutes, let here = coordinate else { return }
        // Routes asked for before the chart stands would be for the wrong pubs.
        if pickPending, !chartStands { return }
        let now = Date()
        let mode = passage
        let nearest = PubSelector.rank(chart?.candidates(from: here, now: now) ?? [], from: here, now: now, maxDistance: Survey.reach)
        let stale = routes.stale(RoutePlanner.candidates(from: nearest, keeping: targetID), mode: mode, from: here, now: now)
        guard !stale.isEmpty else { return }
        let allowed = routeBudget.take(stale.count, at: now)
        guard allowed > 0 else { return }
        let batch = Array(stale.prefix(allowed))
        let provider = routeProvider
        routeBatch += 1
        let id = routeBatch
        routeTask = Task { [weak self] in
            requests: for pub in batch {
                if Task.isCancelled { break }
                let straightLine = Geo.distance(from: here, to: pub.coordinate)
                do {
                    let result = try await provider.eta(from: here, to: pub.coordinate, mode: mode)
                    guard let model = self else { return }
                    model.routes.record(RouteSample(
                        pubID: pub.id, mode: mode, origin: here, straightLine: straightLine,
                        metres: result.metres, seconds: result.seconds, takenAt: Date()
                    ))
                    model.routeBudget.succeeded()
                } catch RouteError.notFound {
                    self?.routes.markUnroutable(pubID: pub.id, mode: mode, at: Date())
                } catch RouteError.throttled {
                    self?.routeBudget.throttled(at: Date())
                    break requests
                } catch {
                    // Offline, or Apple Maps unavailable: estimates until the next round.
                    break requests
                }
            }
            self?.routeBatchEnded(id)
        }
    }

    private func routeBatchEnded(_ id: Int) {
        guard id == routeBatch else { return }
        routeTask = nil
        rerank()
        if pickPending, needle == .pub, chartStands { resolvePick() }
    }

    private func cancelRoutes() {
        routeTask?.cancel()
        routeTask = nil
        routeBatch += 1
    }

    // MARK: Demo

    private func startDemo() {
        guard demoTask == nil else { return }
        apply(Demo.start, accuracy: 8, fresh: true)
        // The same clock the instrument reads each frame, so the on-course
        // mark and the detents agree with the card.
        demoTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.apply(heading: Demo.heading(at: Demo.clock))
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }
}
