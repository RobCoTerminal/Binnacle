import SwiftUI
import CoreLocation
import BinnacleCore

struct AwardPresentation: Identifiable {
    let id = UUID()
    let badges: [EarnedBadge]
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

    /// Searches start close and widen only if nothing is open nearby.
    static let searchRadii: [Double] = [3_000, 12_000]

    // Where you are
    private(set) var coordinate: Coordinate?
    private(set) var accuracy: Double?
    private(set) var heading: Double?
    /// A heading has arrived at least once. Stored, so views that only need to
    /// know there's a compass aren't redrawn with every new heading.
    private(set) var hasCompass = false
    /// True north minus magnetic north here, degrees. The instrument adds it to
    /// Core Motion's heading when that's only magnetic.
    private(set) var declination: Double?
    private(set) var compassNeedsSwinging = false
    private(set) var access: LocationAccess = .undetermined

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

    @ObservationIgnored private var pubs: [Pub] = []
    @ObservationIgnored private var lastFetchPlace: Coordinate?
    @ObservationIgnored private var lastFetchDate: Date?
    @ObservationIgnored private var retryAfter: Date?
    @ObservationIgnored private var fetchTask: Task<Void, Never>?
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
    /// The demo's passenger order, accepted for this run only. Nothing is stored.
    @ObservationIgnored private var demoOrderAccepted: Bool
    /// `PubSource.usesGoogle`, read at launch and at each refetch (Settings
    /// refetches when the source or the key changes), so a rerank never reads
    /// the Keychain.
    @ObservationIgnored private var searchUsesGoogle = false
    /// Until then, VoiceOver's notes are held back and queued. Set when the
    /// passenger order card closes: focus moves back to the passage switch,
    /// so what the ship picked is said after the switch has been read, not
    /// under it. It runs past the pick's wait for routes, since on a phone
    /// the first throw of the ship has none to hand.
    @ObservationIgnored private var queueNotesUntil = Date.distantPast

    private enum PickReason { case first, passage, retake }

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
        isActive = true
        checkNight()
        if isDemo {
            startDemo()
        } else {
            location.start()
        }
    }

    func stop() {
        isActive = false
        cancelRoutes()
        demoTask?.cancel()
        demoTask = nil
        location.stop()
        if logIsUnsaved {
            logIsUnsaved = !(store?.save(logbook) ?? true)
        }
    }

    func requestLocation() {
        location.requestAuthorization()
    }

    // MARK: Derived

    var target: Bearing? { bearings.first { $0.pub.id == targetID } }
    var targetIndex: Int? { bearings.firstIndex { $0.pub.id == targetID } }

    /// Where the pointer is aimed: the chosen pub's true bearing, or north.
    var pointerBearing: Double? { needle == .north ? 0 : target?.bearing }

    /// A pub you're standing at, if the fix is good enough to say so. The
    /// straight line, whatever the needle points at and whatever the passage.
    var arrival: Bearing? {
        ServiceRules.arrival(in: bearings, accuracy: accuracy)
    }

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

    // MARK: Choosing a pub

    func cycleTarget(_ step: Int) {
        guard needle == .pub, bearings.count > 1 else { return }
        // A choice by hand wins over a pick still waiting for routes.
        if pickPending { cancelPick() }
        let n = bearings.count
        let index = targetIndex ?? 0
        targetID = bearings[((index + step) % n + n) % n].pub.id
        noteSetOff()
        haptics.selection()
        updateCourse()
    }

    /// Point at whatever is best from here, now: a fresh pick, which may wait
    /// a moment for routes. Nothing to retake in north mode.
    func retakeBearing() {
        guard needle == .pub, !bearings.isEmpty else { return }
        startPick(.retake, waivingGap: true)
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
            // needle went when it resolves.
            if pickPending {
                startPick(.passage, waivingGap: true)
            } else {
                refreshRoutesIfNeeded()
            }
        } else {
            // A walk in north mode doesn't follow the needle, so it doesn't
            // count for Long Haul. Back on the pub, what's left is noted afresh.
            setOff.removeAll()
            // No routes while the needle is on north: a pick waits for the
            // pint, unless it's the first bearing, which is taken at once.
            pickDeadlineTask?.cancel()
            pickDeadlineTask = nil
            if pickPending, targetID == nil { resolvePick() }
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
        // A ride doesn't count for Long Haul. Back on foot, what's left is noted afresh.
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

    func refetch() {
        if !isDemo { searchUsesGoogle = PubSource.usesGoogle }
        // The search now goes to Google Places: a round of Apple routes under way stops now.
        if !figureSource.asksForRoutes, routeTask != nil { cancelRoutes() }
        fetchTask?.cancel()
        fetchTask = nil
        lastFetchPlace = nil
        lastFetchDate = nil
        retryAfter = nil
        if let here = coordinate { fetch(around: here) }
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
        if !sample.isEmpty { award = AwardPresentation(badges: Array(sample)) }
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

        let fresh = BadgeEvaluator.newlyEarned(before: before, after: logbook)
        if !fresh.isEmpty { award = AwardPresentation(badges: fresh) }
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
            access = .granted
            return
        }
        switch location.authorization {
        case .authorizedAlways, .authorizedWhenInUse: access = .granted
        case .denied, .restricted: access = .denied
        default: access = .undetermined
        }
    }

    private func locationDidChange() {
        guard let fix = location.location, fix.horizontalAccuracy >= 0 else { return }
        apply(Coordinate(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude), accuracy: fix.horizontalAccuracy)
    }

    private func headingDidChange() {
        let needsSwinging = (location.headingAccuracy ?? 0) > 30
        if needsSwinging != compassNeedsSwinging { compassNeedsSwinging = needsSwinging }
        if location.declination != declination { declination = location.declination }
        if let value = location.heading { apply(heading: value) }
    }

    private func apply(_ here: Coordinate, accuracy: Double) {
        checkNight()
        coordinate = here
        self.accuracy = accuracy
        if search == .waiting { search = .searching }
        rerank()
        if shouldFetch(at: here) { fetch(around: here) }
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

    // MARK: Pubs

    private func shouldFetch(at here: Coordinate) -> Bool {
        if fetchTask != nil { return false }
        if let retryAfter, Date() < retryAfter { return false }
        guard let place = lastFetchPlace, let when = lastFetchDate else { return true }
        return Geo.distance(from: place, to: here) > 250 || Date().timeIntervalSince(when) > 240
    }

    private func fetch(around here: Coordinate) {
        let provider = PubSource.provider(demo: isDemo)
        fetchTask = Task { [weak self] in
            do {
                var found: [Pub] = []
                for radius in AppModel.searchRadii {
                    found = try await provider.pubs(near: here, radius: radius)
                    if !PubSelector.rank(found, from: here, now: Date(), maxDistance: radius).isEmpty { break }
                }
                guard let self, !Task.isCancelled else { return }
                self.pubs = found
                self.lastFetchPlace = here
                self.lastFetchDate = Date()
                self.retryAfter = nil
                self.fetchTask = nil
                self.rerank()
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.fetchTask = nil
                self.retryAfter = Date().addingTimeInterval(30)
                if self.pubs.isEmpty { self.search = .failed(PubSource.describe(error)) }
            }
        }
    }

    /// Ranks the pubs by time for the passage. The needle keeps its pub while
    /// you walk and as routes come in: it moves at a fresh pick, or when its
    /// pub drops out.
    private func rerank() {
        guard let here = coordinate else { return }
        let now = Date()
        let source = figureSource
        let mode = passage
        let book = routes
        bearings = PubSelector.rank(pubs, from: here, now: now, maxDistance: AppModel.searchRadii.last ?? 12_000, passage: mode) { pub, straight in
            source.figures(for: pub, mode: mode, from: here, straightLine: straight, now: now, book: book, demoDetours: Demo.roadDetour)
        }

        if bearings.isEmpty {
            targetID = nil
            if fetchTask != nil || lastFetchDate == nil {
                if case .failed = search {} else { search = .searching }
            } else {
                search = .empty
            }
        } else {
            search = .ready
            if targetID == nil {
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
    }

    /// Long Haul honours a walk that followed the needle: a set-off distance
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
        if onCourse, !wasOnCourse { haptics.onCourse() }
    }

    // MARK: Picks and routes

    private var figureSource: FigureSource {
        // Where the search goes now as well as where the pubs came from: after
        // a switch to Google Places, the Apple pubs still held aren't routed
        // by Apple while the new search runs, or if it fails (a rejected key
        // too). Google Places chosen with no key stored searches Apple Maps,
        // so those pubs are routed as ever.
        let chosen: Pub.Source = searchUsesGoogle ? .googlePlaces : .appleMaps
        return FigureSource.choose(isDemo: isDemo, routesOff: LaunchOptions.routesOff, pubSource: pubs.first?.source, chosen: chosen)
    }

    /// The needle may move to another pub now. It waits for the round of
    /// route requests this starts, or `RoutePlanner.pickWait`, whichever is
    /// first, then takes the best. With nothing to wait for (the demo,
    /// estimates, routes all to hand) it takes it at once.
    private func startPick(_ reason: PickReason, waivingGap: Bool) {
        pickDeadlineTask?.cancel()
        pickDeadlineTask = nil
        pickReason = reason
        pickPending = true
        guard needle == .pub else {
            // No routes while the needle is on north. A first bearing is taken
            // at once, from the figures to hand, so the plate can say where the
            // pub bears; anything else waits until the needle is back on the
            // pub. (setPassage says what a passage thrown here is now.)
            if targetID == nil { resolvePick() }
            return
        }
        // A round already under way (just started by a rerank) keeps its gap:
        // waiving it now would let the next round follow straight after.
        if waivingGap, routeTask == nil { routeBudget.waiveGap() }
        refreshRoutesIfNeeded()
        guard routeTask != nil else {
            resolvePick()
            return
        }
        pickDeadlineTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(RoutePlanner.pickWait))
            guard let self, !Task.isCancelled else { return }
            // Rank again first, with the routes that came back while it waited;
            // the rest of the round carries on. A pick is pending, so the
            // rerank starts no new one, and the round still running means it
            // asks for no more routes.
            self.rerank()
            self.resolvePick()
        }
    }

    private func resolvePick() {
        pickDeadlineTask?.cancel()
        pickDeadlineTask = nil
        guard pickPending else { return }
        pickPending = false
        let reason = pickReason
        pickReason = nil
        guard let best = bearings.first else {
            if reason == .passage { say(PassageText.announcePassage(passage)) }
            return
        }
        let previous = targetID
        targetID = best.pub.id
        if let previous, previous != best.pub.id { haptics.selection() }
        noteSetOff()
        updateCourse()
        if reason == .passage { announcePassage() }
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
        let now = Date()
        let mode = passage
        let nearest = PubSelector.rank(pubs, from: here, now: now, maxDistance: AppModel.searchRadii.last ?? 12_000)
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
        if pickPending, needle == .pub { resolvePick() }
    }

    private func cancelRoutes() {
        routeTask?.cancel()
        routeTask = nil
        routeBatch += 1
    }

    // MARK: Demo

    private func startDemo() {
        guard demoTask == nil else { return }
        apply(Demo.start, accuracy: 8)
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
