import SwiftUI
import CoreLocation
import BinnacleCore

struct AwardPresentation: Identifiable {
    let id = UUID()
    let badges: [EarnedBadge]
}

/// Everything the screens read: where you are, which way you face, which pub
/// the needle is set to, and the log.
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
    private let haptics: Haptics

    @ObservationIgnored private var pubs: [Pub] = []
    @ObservationIgnored private var lastFetchPlace: Coordinate?
    @ObservationIgnored private var lastFetchDate: Date?
    @ObservationIgnored private var retryAfter: Date?
    @ObservationIgnored private var fetchTask: Task<Void, Never>?
    @ObservationIgnored private var demoTask: Task<Void, Never>?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    @ObservationIgnored private var setOff: [String: Double] = [:]
    @ObservationIgnored private var quadrant: Int?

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

        location.onLocation = { [weak self] in self?.locationDidChange() }
        location.onHeading = { [weak self] in self?.headingDidChange() }
        location.onAuthorization = { [weak self] in self?.authorizationDidChange() }
        authorizationDidChange()
    }

    // MARK: Lifecycle

    func start() {
        if isDemo {
            startDemo()
        } else {
            location.start()
        }
    }

    func stop() {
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

    /// A pub you're standing at, if the fix is good enough to say so.
    var arrival: Bearing? {
        guard let accuracy, accuracy >= 0, accuracy <= 65 else { return nil }
        return bearings
            .filter { $0.distance <= ServiceRules.arrivalRadius }
            .min { $0.distance < $1.distance }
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
        guard bearings.count > 1 else { return }
        let n = bearings.count
        let index = targetIndex ?? 0
        targetID = bearings[((index + step) % n + n) % n].pub.id
        noteSetOff()
        haptics.selection()
        updateCourse()
    }

    /// Point at whatever is best from here, now.
    func retakeBearing() {
        guard let first = bearings.first else { return }
        targetID = first.pub.id
        noteSetOff()
        haptics.selection()
        updateCourse()
    }

    func refetch() {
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

    private func rerank() {
        guard let here = coordinate else { return }
        bearings = PubSelector.rank(pubs, from: here, now: Date(), maxDistance: AppModel.searchRadii.last ?? 12_000)

        if bearings.isEmpty {
            targetID = nil
            if fetchTask != nil || lastFetchDate == nil {
                if case .failed = search {} else { search = .searching }
            } else {
                search = .empty
            }
        } else {
            search = .ready
            // Keep the needle on its pub while you walk; only pick anew if it drops out.
            if target == nil { targetID = bearings[0].pub.id }
            noteSetOff()
        }
        updateCourse()
    }

    private func noteSetOff() {
        if let target, setOff[target.pub.id] == nil { setOff[target.pub.id] = target.distance }
    }

    private func updateCourse() {
        guard let target, let heading else {
            if isOnCourse { isOnCourse = false }
            return
        }
        let off = abs(Geo.signedDelta(from: heading, to: target.bearing))
        let wasOnCourse = isOnCourse
        let onCourse = wasOnCourse ? off < 11 : off < 7
        if onCourse != wasOnCourse { isOnCourse = onCourse }
        if onCourse, !wasOnCourse { haptics.onCourse() }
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
