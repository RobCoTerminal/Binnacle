import Foundation
import Observation
import UIKit
import MapKit
import CoreLocation
import BinnacleCore

/// The harbour on this phone (docs/social.md): your state, your crew, the
/// counts on the plate's pubs, and every exchange with the server, each
/// decided by the core (`HarbourSelf`, `HarbourSchedule`, `HarbourTallies`,
/// `WriteBudget`, `CrewNote`, `BringAboard`, `CallsignLog`, `HarbourText`).
///
/// Opt-in. Before anyone joins (and with the demo off) nothing here runs: no
/// network, no Keychain, no task, no timer, no hook on `AppModel`. Launch
/// reads two defaults (`HarbourVault.isJoined` and `joinedEarlier` share one,
/// and `leaveIsPending`). Once joined, the Keychain is read and written off
/// the main thread, in order (`HarbourVault`).
///
/// Observed values are assigned only when they change, and nothing in a view
/// compares times: the one deadline task wakes when something lapses. Network,
/// signing and sealing run off the main actor (`HarbourClient`,
/// `InstallKey`, `HarbourSeal`).
@MainActor
@Observable
final class HarbourModel {
    /// Whether the harbour can be reached.
    enum Openness: Hashable {
        /// `HarbourEndpoint` still has the placeholder address: nothing is sent.
        case notOpenYet
        case open
        /// The harbour said it's closed (503, or Cloudflare's daily limit).
        case closed(until: Date)
        /// 426: this build is too old (`HarbourText.updateNeeded`).
        case upgrade
    }

    /// A crew row, newest crew first.
    struct CrewRow: Identifiable, Hashable {
        let id: UUID
        var label: String
        /// From their note: theirs, never yours.
        var callsign: Callsign?
        var reading: CrewReading
        /// Their pub is the plate's pub ("HERE").
        var here: Bool
        var aboardSince: Date
        /// The needle is steered for their pub ("Back to the nearest").
        var steering: Bool

        var line: String { HarbourText.crewLine(reading, here: here) }
        var spoken: String { HarbourText.spokenCrew(label: label, callsign: callsign?.text, reading: reading) }
        /// Their pub, while they're showing.
        var pub: HarbourPub? {
            if case .showing(_, let pub, _, _) = reading { return pub }
            return nil
        }
    }

    // MARK: Observed

    /// Joined under the current terms.
    private(set) var isJoined: Bool
    /// Joined under older terms (`HarbourRules.consentVersion` has moved on):
    /// behind the join card again, and still able to leave.
    private(set) var joinedEarlier: Bool
    /// The demo harbour (`-harbour demo|riding`, or Settings' switch): invented
    /// data, marked DEMO, nothing sent or saved.
    private(set) var isDemo = false
    private(set) var openness: Openness
    private(set) var phase: HarbourPhase = .dark
    private(set) var seenBy: SeenBy = .crew
    /// When your state lapses, while you're showing.
    private(set) var stateUntil: Date?
    /// When the riding light lowers itself, while it's up.
    private(set) var ridingLightUntil: Date?
    /// When Moving on lowers itself, while it's set.
    private(set) var movingOnUntil: Date?
    /// Anyone can see you: the lantern is lit.
    private(set) var isShowing = false
    /// The plate's harbour rows, by Place ID (`plateRow(for:)`).
    private(set) var plateRows: [String: HarbourText.PlateRow] = [:]
    /// The counts behind them, by Place ID, for the sheet's first section
    /// (`tallyReading(for:)`). Assigned with `plateRows`, only when they change.
    private(set) var plateReadings: [String: TallyReading] = [:]
    private(set) var crewRows: [CrewRow] = []
    private(set) var callsignSetting: CallsignSetting = .off
    /// Tonight's callsign, once drawn.
    private(set) var callsign: Callsign?
    /// Your name for new crew, offered once at each bring-aboard.
    private(set) var offeredName: String?
    /// A line to show once: weighed anchor, lapsed, the riding light lowered.
    private(set) var notice: String?
    /// A write held by the server's limits (`HarbourText.held(until:)`, `heldForTheNight`).
    private(set) var heldLine: String?
    /// A leave that hasn't reached the server yet (`HarbourText.leavePending`).
    private(set) var leavePending: Bool
    /// The bring-aboard in progress, one at a time.
    private(set) var bringAboard: BringAboardSession?
    /// The stand view is showing (the screens step feeds it from the driver).
    private(set) var standShowing = false
    /// The join card over the compass.
    var joinCardUp = false
    /// The harbour sheet.
    var sheetUp = false

    /// Joined, or the demo: the lantern, the plate row and Drop anchor show.
    var isActive: Bool { isJoined || isDemo }
    /// Whether the harbour's parts work: the demo, or a harbour that's open
    /// (or closed for now, when changes wait for it).
    var isOpen: Bool { isDemo || (openness != .notOpenYet && openness != .upgrade) }
    /// Whether this phone talks to the server now.
    var canTalk: Bool { isJoined && !isDemo && HarbourEndpoint.isOpen && openness != .upgrade }
    /// Whether a go-dark can be sent: as `canTalk`, and even when the harbour
    /// wants a newer build (it takes `DELETE /v1/mooring` from any build).
    private var canSendDark: Bool { isJoined && !isDemo && HarbourEndpoint.isOpen }
    /// Whether the switches and Drop anchor work.
    var canChange: Bool { isActive && isOpen }
    /// Why they don't, if they don't.
    var refusal: String? {
        if canChange { return nil }
        return openness == .upgrade ? HarbourText.updateNeeded : HarbourText.notOpenYet
    }
    /// The standing line under the switch.
    var standingLine: String { HarbourText.standing(phase, end: stateUntil.map(timeText)) }
    var crewIsFull: Bool { !BringAboard.hasRoom(crew: crewRows.count) }

    /// Told when the stand detector should run: the riding light up, the
    /// compass on screen, the scene active (the screens step wires it to
    /// `InstrumentDriver`).
    @ObservationIgnored var onStandArmed: ((Bool) -> Void)?

    // MARK: Internals

    @ObservationIgnored private weak var app: AppModel?
    @ObservationIgnored private var me = HarbourSelf()
    @ObservationIgnored private var callsignLog = CallsignLog()
    @ObservationIgnored private var tallies = HarbourTallies()
    @ObservationIgnored private var budget = WriteBudget()
    @ObservationIgnored private var crew: [CrewMate] = []
    @ObservationIgnored private var demoCrew: [HarbourDemo.Mate] = []
    @ObservationIgnored private var tags: CrewTags?
    @ObservationIgnored private var heard: [UUID: HeardNote] = [:]
    /// When a look last brought the crew's notes.
    @ObservationIgnored private var crewHeardAt: Date?
    @ObservationIgnored private var darkLooks = 0
    @ObservationIgnored private var lastLook: Date?
    @ObservationIgnored private var lookFailures = 0
    @ObservationIgnored private var lookRetryAt: Date?
    @ObservationIgnored private var looking = false
    /// The last mooring the server took, and the expiry it answered.
    @ObservationIgnored private var lastSent: HarbourAPI.MooringRequest?
    @ObservationIgnored private var acknowledgedUntil: Date?
    /// The note the server holds for `notedMates`.
    @ObservationIgnored private var sentNote: CrewNote?
    @ObservationIgnored private var notedMates: Set<UUID> = []
    @ObservationIgnored private var dropTags: [String] = []
    @ObservationIgnored private var writePending = false
    @ObservationIgnored private var writeVersion = 0
    @ObservationIgnored private var writeFailures = 0
    @ObservationIgnored private var flushing = false
    @ObservationIgnored private var flushAgain = false
    /// Until when the server may hold a state of yours: a go-dark is owed until then.
    @ObservationIgnored private var serverHolds: Date?
    @ObservationIgnored private var closedUntil: Date?
    /// A write waits for this: a 429's Retry-After, or a closed harbour's
    /// reopening (a go-dark doesn't wait).
    @ObservationIgnored private var writeNotBefore: Date?
    @ObservationIgnored private var serverOffset = 0
    @ObservationIgnored private var installRecord: InstallRecord?
    @ObservationIgnored private var tokenRecord: TokenRecord?
    @ObservationIgnored private var tokenTask: Task<String?, Never>?
    /// Why the last token or install request failed.
    @ObservationIgnored private var lastFailure: HarbourReply = .noWord
    @ObservationIgnored private var linkHails: [LinkHail] = []
    /// Crew pubs' Place IDs looked up tonight (nil: looked up, not found).
    @ObservationIgnored private var lookups: [String: HarbourPub?] = [:]
    @ObservationIgnored private var lookupNight = ""
    @ObservationIgnored private var loaded = false
    /// The Keychain's part of the load (crew, token, install, open links),
    /// read off the main thread; looks, writes and tokens wait for it.
    @ObservationIgnored private var secretsTask: Task<Void, Never>?
    @ObservationIgnored private var secretsLoaded = false
    /// The location runs the stand view's profile (`AppModel.setStandProfile`).
    @ObservationIgnored private var standProfile = false
    /// Bumped on join, leave and the demo switch, so an answer for an earlier
    /// harbour is dropped.
    @ObservationIgnored private var epoch = 0
    @ObservationIgnored private var sceneActive = false
    @ObservationIgnored private var screen: HarbourSchedule.Screen = .compass
    @ObservationIgnored private var standArmed = false
    @ObservationIgnored private var idleTimerOff = false
    @ObservationIgnored private var lookTask: Task<Void, Never>?
    /// Which look loop is current, so a finished one clears `lookTask` and an old one doesn't.
    @ObservationIgnored private var lookGeneration = 0
    @ObservationIgnored private var deadlineTask: Task<Void, Never>?
    @ObservationIgnored private var writeTask: Task<Void, Never>?
    @ObservationIgnored private var leaveTask: Task<Void, Never>?
    @ObservationIgnored private var clientStore: HarbourClient?

    /// Made on the first request after joining, never before.
    private var client: HarbourClient {
        if let clientStore { return clientStore }
        let made = HarbourClient()
        clientStore = made
        return made
    }

    private static let unchartedRow = HarbourText.plateRow(.uncharted, crewAtAnchor: false)
    private static let notOpenRow = HarbourText.plateRow(.notOpen, crewAtAnchor: false)
    private static let waitingRow = HarbourText.plateRow(.waiting, crewAtAnchor: false)

    init() {
        isJoined = HarbourVault.isJoined
        joinedEarlier = HarbourVault.joinedEarlier
        leavePending = HarbourVault.leaveIsPending
        openness = HarbourEndpoint.isOpen ? .open : .notOpenYet
        if let launch = LaunchOptions.harbour {
            isDemo = true
            loadDemo(riding: launch == .riding)
        }
    }

    // MARK: Time

    /// Every time the harbour reads: the phone's clock, or the demo's.
    func now() -> Date { isDemo ? HarbourDemo.now() : Date() }

    /// The zone your nights turn in; the demo's is London.
    var zone: TimeZone { isDemo ? HarbourDemo.zone : .current }

    /// "23:11", in the harbour's zone.
    func timeText(_ date: Date) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = zone
        return date.formatted(style)
    }

    // MARK: Wiring

    /// Called once by the app. Hooks go on `AppModel` only while the harbour is active.
    func attach(app: AppModel) {
        self.app = app
        updateHooks()
        if isActive { refresh(announce: false) }
    }

    /// The scene is active and the compass is up.
    func start() {
        sceneActive = true
        if leavePending { sendPendingLeave() }
        guard isActive else { return }
        loadIfNeeded()
        refresh(announce: true)
        if canTalk && writePending || canSendDark && owesDark(at: Date()) {
            writePending = true
            scheduleFlush(after: 0)
        }
        updateLooking(opening: true)
        bringAboard?.resume()
    }

    /// The scene went to the background: every task stops; a write already
    /// due is tried once, and kept for the next activation.
    func stop() {
        sceneActive = false
        lookTask?.cancel()
        lookTask = nil
        deadlineTask?.cancel()
        deadlineTask = nil
        if writeTask != nil {
            writeTask?.cancel()
            writeTask = nil
            // Not one the harbour asked to wait (a 429, or closed): that waits for the next activation.
            if writePending, writeWaitsUntil(Date()) == nil { Task { await self.flush() } }
        }
        // A code shown in person stops polling; it picks up again on return.
        bringAboard?.pause()
        if standShowing { standViewChanged(false) }
        updateStand()
    }

    /// Where the app is, as far as looking goes. Opening the compass or the
    /// sheet looks when `HarbourSchedule.looksOnOpening` says so, and opening
    /// the sheet draws tonight's callsign if one is on.
    func setScreen(_ new: HarbourSchedule.Screen) {
        guard new != screen else { return }
        screen = new
        guard isActive else { return }
        if new == .sheet, isShowing || callsignSetting != .off {
            drawCallsign(at: now())
            refresh(announce: false)
        }
        if new != .stand, standShowing { standViewChanged(false) }
        updateStand()
        updateLooking(opening: new == .compass || new == .sheet)
    }

    /// The stand detector's verdict (the screens step calls this from the
    /// driver). Keeps the screen awake only while it shows and the light is up.
    func standViewChanged(_ showing: Bool) {
        if standShowing != showing { standShowing = showing }
        let awake = HarbourStand.keepsScreenAwake(inStandView: showing, now: now(), ridingLightLowers: ridingLightUntil)
        setIdleTimer(off: awake)
        // The phone lies still on the table: the location asks for less while it does.
        if standProfile != showing {
            standProfile = showing
            app?.setStandProfile(showing)
            scheduleDeadline(at: now())
        }
        if showing {
            setScreen(.stand)
            if let pub = phase.pub, let lowers = ridingLightUntil {
                Announcer.say(HarbourText.spokenStand(pub: pub.name, lowers: timeText(lowers), callsign: callsign))
            }
        } else if screen == .stand {
            setScreen(.compass)
        }
    }

    func clearNotice() {
        if notice != nil { notice = nil }
    }

    /// Shows a line once and says it: a refusal from Drop anchor or a switch.
    func tell(_ line: String) { say(line) }

    // MARK: Joining, leaving, the demo

    /// Join: local consent, with the age confirmation the card asked for.
    /// Nothing is made or sent yet. Returns false without the confirmation.
    @discardableResult
    func join(ageConfirmed: Bool) -> Bool {
        guard ageConfirmed, !isJoined else { return false }
        epoch += 1
        // Leftovers go first; an earlier install the server may hold is left properly.
        HarbourVault.join(at: Date()) { [weak self] pending in
            Task { @MainActor in self?.leaveRecorded(pending) }
        }
        resetMemory()
        loaded = true
        secretsLoaded = true
        isJoined = true
        if joinedEarlier { joinedEarlier = false }
        joinCardUp = false
        // The demo from Settings gives way to your own harbour; a launch's stays.
        if isDemo, LaunchOptions.harbour == nil { setDemo(false) }
        // The sheet opens once after joining (a default).
        sheetUp = true
        updateHooks()
        refresh(announce: false)
        updateLooking(opening: true)
        return true
    }

    /// Leave: everything on this phone is wiped at once, and the server is
    /// asked to delete its copy; offline, that one request waits for a later
    /// activation (`HarbourText.leavePending`). It works whatever the app
    /// shows (the Settings demo included) and from a phone that joined under
    /// older terms: the install and token are read from where they're saved.
    func leave() {
        guard isJoined || joinedEarlier else { return }
        epoch += 1
        bringAboard?.putAway()
        bringAboard = nil
        setIdleTimer(off: false)
        // Steering for a crew member's pub ends with the crew.
        app?.stopSteering()
        HarbourVault.leave { [weak self] pending in
            Task { @MainActor in self?.leaveRecorded(pending) }
        }
        resetMemory()
        isJoined = false
        if joinedEarlier { joinedEarlier = false }
        sheetUp = false
        // A demo from the launch arguments carries on, as it was.
        if isDemo { loadDemo(riding: LaunchOptions.harbour == .riding) }
        if isActive { refresh(announce: false) } else { clearPublished() }
        updateHooks()
    }

    /// The Keychain's part of a join or a leave is done: a leave to send, if
    /// an install was left behind.
    private func leaveRecorded(_ pending: Bool) {
        guard pending else { return }
        if !leavePending { leavePending = true }
        sendPendingLeave()
    }

    /// Settings' Demo harbour switch: for this run only, never saved. While
    /// you're really showing it stays off and says why (`demoNeedsDark`): the
    /// demo would stand in front of a state that's still live (a default).
    @discardableResult
    func setDemo(_ on: Bool) -> String? {
        guard on != isDemo else { return nil }
        if on, saves, me.isShowing(at: Date()) { return HarbourText.demoNeedsDark }
        epoch += 1
        lookTask?.cancel()
        lookTask = nil
        bringAboard?.putAway()
        bringAboard = nil
        setIdleTimer(off: false)
        // The needle may be on a demo pub (or a real crew member's): back to the nearest.
        app?.stopSteering()
        isDemo = on
        resetMemory()
        if on {
            loadDemo(riding: false)
        } else if isJoined {
            loadIfNeeded()
        }
        updateHooks()
        if isActive {
            refresh(announce: false)
            if sceneActive { updateLooking(opening: true) }
        } else {
            clearPublished()
        }
        return nil
    }

    // MARK: You

    /// The three-way switch: nil is Dark. Returns the line to show when the
    /// position is refused (the shoe springs back), nil when it took.
    /// Going dark always takes, whatever the harbour says: the phone hides
    /// you at once, and the go-dark goes even to a harbour that wants a newer build.
    @discardableResult
    func throwSwitch(to way: HarbourWay?) -> String? {
        let now = now()
        if way == nil {
            guard isActive, me.isShowing(at: now) else { return nil }
            me.goDark()
            wentDark()
            return nil
        }
        guard canChange else { return refusal }
        switch way {
        case nil:
            return nil
        case .underWay?:
            guard let pub = app?.target?.pub, let bound = HarbourPub(pub) else { return HarbourText.underWayNeedsPub }
            if case .underWay(let p) = me.phase(at: now), p.place == bound.place { return nil }
            me.setUnderWay(to: bound, now: now, in: zone)
            drawCallsign(at: now)
            stateChanged()
        case .anchored?:
            let refused = HarbourText.anchorNeedsArrival(AppModel.distanceText(ServiceRules.arrivalRadius))
            guard let app, let arrival = app.arrival, let pub = HarbourPub(arrival.pub), let here = app.coordinate else { return refused }
            let fix = HarbourFix(coordinate: here, accuracy: app.accuracy, fresh: app.hasFix && app.fixIsFresh)
            guard me.dropAnchor(at: pub, fix: fix, now: now, in: zone) else { return refused }
            drawCallsign(at: now)
            stateChanged()
        }
        return nil
    }

    /// Drop anchor beside Log arrival.
    @discardableResult
    func dropAnchor() -> String? { throwSwitch(to: .anchored) }

    /// Weigh anchor, or Go dark now: dark at once, sent at once.
    func goDark() { throwSwitch(to: nil) }

    func setSeenBy(_ s: SeenBy) {
        guard s != me.seenBy, isActive else { return }
        me.seenBy = s
        if me.isShowing(at: now()) {
            stateChanged()
        } else {
            persistSelf()
            refresh(announce: false)
        }
    }

    /// Raise or lower the riding light. Returns the refusal line, if any.
    /// Lowering it always takes. When the harbour wants a newer build, which
    /// takes no new state from this one, lowering it goes dark: the one change
    /// the harbour still takes, so the light doesn't stay up there (a default).
    @discardableResult
    func setRidingLight(_ on: Bool) -> String? {
        let now = now()
        if !on {
            guard isActive, me.ridingLight(at: now) != nil else { return nil }
            if canChange {
                me.lowerRidingLight()
                stateChanged()
            } else {
                me.goDark()
                wentDark()
            }
            return nil
        }
        guard canChange else { return refusal }
        guard me.raiseRidingLight(now: now, in: zone) else { return HarbourText.ridingLightAtAnchorOnly }
        stateChanged()
        return nil
    }

    /// Set or clear Moving on. Returns the refusal line, if any.
    @discardableResult
    func setMovingOn(_ on: Bool) -> String? {
        guard canChange else { return refusal }
        let now = now()
        guard (me.movingOn(at: now) != nil) != on else { return nil }
        guard me.setMovingOn(on, now: now, in: zone) else { return HarbourText.standing(.dark, end: nil) }
        stateChanged()
        return nil
    }

    func setCallsignSetting(_ s: CallsignSetting) {
        guard isActive, s != callsignLog.setting else { return }
        let now = now()
        callsignLog.set(s, now: now, in: zone)
        if s != .off, me.isShowing(at: now) { drawCallsign(at: now) }
        persistCallsign()
        callsignChanged()
    }

    /// "New callsign".
    func newCallsign() {
        guard isActive, callsignLog.setting != .off else { return }
        let now = now()
        if isDemo {
            var rng = HarbourDemo.random()
            callsignLog.redraw(now: now, in: zone, using: &rng)
        } else {
            var rng = SystemRandomNumberGenerator()
            callsignLog.redraw(now: now, in: zone, using: &rng)
        }
        persistCallsign()
        callsignChanged()
    }

    /// Your name for new crew. False, changing nothing, unless it's a name (`HarbourText.nameRule`).
    @discardableResult
    func setOfferedName(_ raw: String) -> Bool {
        guard let name = HarbourName.clean(raw) else { return false }
        if offeredName != name { offeredName = name }
        if saves { HarbourVault.offeredName = name }
        return true
    }

    // MARK: Crew

    /// Your label for a friend. False, changing nothing, unless it's a name.
    @discardableResult
    func relabel(_ id: UUID, to raw: String) -> Bool {
        guard let label = HarbourName.clean(raw) else { return false }
        if isDemo {
            guard let i = demoCrew.firstIndex(where: { $0.id == id }) else { return false }
            demoCrew[i].label = label
        } else {
            guard let i = crew.firstIndex(where: { $0.id == id }) else { return false }
            crew[i].label = label
            saveCrew()
        }
        rebuildCrewRows(at: now())
        return true
    }

    /// Remove from crew, the block: their keys and label go, their tag is
    /// dropped on the server at once if you're showing, and they aren't told.
    func remove(_ id: UUID) {
        // Steering for their pub ends with them.
        if crewRows.first(where: { $0.id == id })?.steering == true { app?.stopSteering() }
        if isDemo {
            demoCrew.removeAll { $0.id == id }
            rebuildCrewRows(at: now())
            return
        }
        guard crew.contains(where: { $0.id == id }) else { return }
        let now = Date()
        if lastSent != nil, let tag = crewTags(at: now).mine[id] { dropTags.append(tag) }
        crew.removeAll { $0.id == id }
        heard[id] = nil
        notedMates.remove(id)
        tags = tags.map { CrewTags(crew: crew, night: $0.night) }
        saveCrew()
        refresh(announce: false)
        if me.isShowing(at: now), !dropTags.isEmpty {
            writePending = true
            writeVersion += 1
            scheduleFlush(after: 0)
        }
    }

    /// Steer for a crew row's pub, or, if steering for it already, back to
    /// the nearest. The Place ID is looked up once a night with MapKit, so the
    /// needle goes only where the ID says (`CrewNote.pub(lookedUp:)`).
    func steer(for row: CrewRow) {
        guard let app else { return }
        if row.steering {
            app.stopSteering()
            rebuildCrewRows(at: now())
            return
        }
        let note = isDemo ? demoCrew.first { $0.id == row.id }?.note : heard[row.id]?.note
        guard let note else { return }
        // Steering ends at 06:00 by the phone's own clock, which AppModel reads.
        let until = HarbourClock.nightEnd(after: Date(), in: .current)
        if isDemo {
            app.steer(for: note.pub, until: until)
            rebuildCrewRows(at: now())
            return
        }
        let night = HarbourClock.night(of: Date(), in: .current)
        if night != lookupNight {
            lookups.removeAll()
            lookupNight = night
        }
        let place = note.place
        if let found = lookups[place] {
            app.steer(for: note.pub(lookedUp: found), until: until)
            rebuildCrewRows(at: now())
            return
        }
        let started = epoch
        let mate = row.id
        Task {
            let found = await PlaceLookup.harbourPub(place)
            // Left, the demo switched, or removed from crew meanwhile: nothing to steer for.
            guard self.epoch == started, self.crew.contains(where: { $0.id == mate }) else { return }
            self.lookups[place] = .some(found)
            app.steer(for: note.pub(lookedUp: found), until: until)
            self.rebuildCrewRows(at: self.now())
        }
    }

    func stopSteering() {
        app?.stopSteering()
        rebuildCrewRows(at: now())
    }

    // MARK: Bringing aboard

    /// Starts one: A's code (or a link), or in the demo its fixed exchange.
    /// Nil while the harbour can't be reached, without a name for new crew,
    /// with a full crew, or with two links already open.
    func startBringAboard(link: Bool) -> BringAboardSession? {
        if isDemo {
            endBringAboard()
            let session = BringAboardSession(demoIn: self)
            bringAboard = session
            return session
        }
        guard canTalk, offeredName != nil, BringAboard.hasRoom(crew: crew.count) else { return nil }
        if link {
            linkHails.removeAll { $0.expiresAt <= Date() }
            guard linkHails.count < HarbourRules.maxSlotsPerLook else { return nil }
        }
        endBringAboard()
        let session = BringAboardSession(opener: self, link: link)
        bringAboard = session
        Task { await session.start() }
        return session
    }

    /// B's side, from what the scanner read: a code or an `/aboard` link.
    /// Nil if it isn't one, or as for `startBringAboard`.
    func scan(_ text: String) -> BringAboardSession? {
        guard !isDemo, canTalk, offeredName != nil, BringAboard.hasRoom(crew: crew.count),
              let invite = HarbourEndpoint.invite(scanned: text) else { return nil }
        endBringAboard()
        let session = BringAboardSession(asker: self, invite: invite)
        bringAboard = session
        Task { await session.start() }
        return session
    }

    /// The bring-aboard sheet went away: a code's slot closes; a link's rides on looks.
    func endBringAboard() {
        bringAboard?.putAway()
        if bringAboard != nil { bringAboard = nil }
    }

    // MARK: For BringAboardSession

    /// Makes someone crew. False when the crew is full.
    func addMate(label: String, pairKey: Data, myKey: [UInt8], theirKey: [UInt8]) -> Bool {
        guard !isDemo, isJoined, secretsLoaded, BringAboard.hasRoom(crew: crew.count) else { return false }
        crew.insert(CrewMate(id: UUID(), label: label, aboardSince: Date(), pairKey: pairKey, myKey: myKey, theirKey: theirKey), at: 0)
        tags = tags.map { CrewTags(crew: crew, night: $0.night) }
        saveCrew()
        refresh(announce: false)
        if me.isShowing(at: Date()) {
            // Their note, on its own if it's a renewal.
            writePending = true
            writeVersion += 1
            scheduleFlush(after: HarbourSchedule.writeCoalesce)
        }
        wakeLook(now: true)
        return true
    }

    func rememberLinkHail(_ hail: LinkHail) {
        linkHails.removeAll { $0.expiresAt <= Date() || $0.slotID == hail.slotID }
        linkHails.append(hail)
        if linkHails.count > HarbourRules.maxSlotsPerLook { linkHails.removeFirst(linkHails.count - HarbourRules.maxSlotsPerLook) }
        saveHails()
    }

    func forgetLinkHail(_ slotID: String) {
        guard linkHails.contains(where: { $0.slotID == slotID }) else { return }
        linkHails.removeAll { $0.slotID == slotID }
        saveHails()
    }

    func aboardHaptic() { app?.haptics.success() }

    /// The words for a reply that didn't go through.
    func line(for reply: HarbourReply) -> String {
        if !HarbourEndpoint.isOpen { return HarbourText.notOpenYet }
        switch reply {
        case .upgrade: return HarbourText.updateNeeded
        case .lapsed: return HarbourText.codeRanOut
        default: return HarbourText.noWord
        }
    }

    /// A request with tonight's token: one new token on a 401, then one retry.
    /// `goingDark` lets the go-dark through to a harbour that wants a newer build.
    func call(goingDark: Bool = false, _ body: (HarbourClient, String) async -> HarbourReply) async -> HarbourReply {
        let answer: HarbourClient.Answer<Bool> = await fetch(goingDark: goingDark) { client, token in
            HarbourClient.Answer(reply: await body(client, token), value: nil)
        }
        return answer.reply
    }

    /// As `call`, for a request with an answer to read.
    func fetch<T: Sendable>(goingDark: Bool = false,
                            _ body: (HarbourClient, String) async -> HarbourClient.Answer<T>) async -> HarbourClient.Answer<T> {
        guard canTalk || goingDark && canSendDark else { return HarbourClient.Answer(reply: .noWord, value: nil) }
        let started = epoch
        guard let token = await ensureToken() else { return HarbourClient.Answer(reply: lastFailure, value: nil) }
        var answer = await body(client, token)
        if answer.reply == .renewToken, epoch == started {
            dropToken(token)
            guard let fresh = await ensureToken() else { return HarbourClient.Answer(reply: lastFailure, value: nil) }
            answer = await body(client, fresh)
            if answer.reply == .renewToken {
                dropToken(fresh)
                answer.reply = .noWord
            }
        }
        guard epoch == started else { return HarbourClient.Answer(reply: .noWord, value: nil) }
        noteReply(answer.reply)
        return answer
    }

    // MARK: Report

    /// `POST /v1/report`. True once it's received (`HarbourText.reportSent`).
    func sendReport(category: HarbourAPI.ReportCategory, text: String, replyTo: String?) async -> Bool {
        guard canTalk else { return false }
        let body = HarbourAPI.ReportRequest(category: category, text: text, replyTo: replyTo)
        return await call { client, token in await client.report(body, token: token) } == .ok
    }

    // MARK: The plate

    /// The plate's harbour row for a pub, or nil when the harbour isn't
    /// active (the plate is as it always was).
    func plateRow(for pub: Pub) -> HarbourText.PlateRow? {
        guard isActive else { return nil }
        if !isDemo, !HarbourEndpoint.isOpen { return Self.notOpenRow }
        // A crew member's pub pinned past the survey: never asked about, so an empty row.
        if AppModel.isFromCrewNote(pub) { return Self.waitingRow }
        guard let place = pub.placeID, HarbourAPI.isPlaceID(place) else { return Self.unchartedRow }
        return plateRows[place] ?? Self.waitingRow
    }

    /// The counts at a pub, for the sheet, or nil when the harbour isn't
    /// active (or for a crew member's pub pinned past the survey, which is
    /// never asked about). Read as `plateRow(for:)` reads them.
    func tallyReading(for pub: Pub) -> TallyReading? {
        guard isActive, !AppModel.isFromCrewNote(pub) else { return nil }
        if !isDemo, !HarbourEndpoint.isOpen { return .notOpen }
        guard let place = pub.placeID, HarbourAPI.isPlaceID(place) else { return .uncharted }
        return plateReadings[place] ?? .waiting
    }

    // MARK: - State

    private var saves: Bool { isJoined && !isDemo }

    /// Your state from the defaults, at once; the Keychain's part (crew,
    /// token, install, open links) off the main thread, which looks, writes
    /// and tokens wait for (`secretsReady`).
    private func loadIfNeeded() {
        guard isJoined, !isDemo, !loaded else { return }
        loaded = true
        let now = Date()
        me = HarbourVault.value(HarbourSelf.self, forKey: DefaultsKey.harbourSelf)?.settled(at: now) ?? HarbourSelf()
        callsignLog = HarbourVault.value(CallsignLog.self, forKey: DefaultsKey.harbourCallsign) ?? CallsignLog()
        budget = HarbourVault.value(WriteBudget.self, forKey: DefaultsKey.harbourBudget) ?? WriteBudget()
        offeredName = HarbourVault.offeredName
        serverHolds = HarbourVault.date(forKey: DefaultsKey.harbourServerHolds)
        closedUntil = HarbourVault.date(forKey: DefaultsKey.harbourClosedUntil)
        serverOffset = HarbourVault.serverOffset
        if let closedUntil, closedUntil > now, HarbourEndpoint.isOpen { openness = .closed(until: closedUntil) }
        // A state saved but perhaps never sent (the app was closed within the
        // coalescing time) is sent once on launch: a renewal if it had gone.
        if me.isShowing(at: now) { writePending = true }
        let started = epoch
        secretsTask = Task { [weak self] in
            let secrets = await HarbourVault.loadSecrets()
            guard let self, self.epoch == started, !self.secretsLoaded else { return }
            self.takeSecrets(secrets)
        }
    }

    /// The Keychain's part of the load has come.
    private func takeSecrets(_ secrets: HarbourVault.Secrets) {
        crew = secrets.crew
        tokenRecord = secrets.token
        installRecord = secrets.install
        linkHails = secrets.hails.filter { $0.expiresAt > Date() }
        secretsLoaded = true
        secretsTask = nil
        refresh(announce: false)
        guard sceneActive else { return }
        if canTalk && writePending || canSendDark && owesDark(at: Date()) {
            writePending = true
            scheduleFlush(after: 0)
        }
        updateLooking(opening: true)
    }

    /// Whether the Keychain's part is in, waiting for it if it's on its way.
    private func secretsReady() async -> Bool {
        if secretsLoaded { return true }
        if let secretsTask { await secretsTask.value }
        return secretsLoaded
    }

    private func loadDemo(riding: Bool) {
        let now = HarbourDemo.now()
        me = HarbourDemo.me(riding: riding, now: now)
        callsignLog = HarbourDemo.callsignLog(riding: riding, now: now)
        tallies = HarbourDemo.tallies(now: now)
        demoCrew = HarbourDemo.crew(now: now)
        // In memory only, never saved.
        offeredName = HarbourDemo.offeredName
        loaded = true
    }

    /// Forgets everything in memory (the saved copies are the vault's business).
    private func resetMemory() {
        lookTask?.cancel()
        lookTask = nil
        deadlineTask?.cancel()
        deadlineTask = nil
        writeTask?.cancel()
        writeTask = nil
        secretsTask?.cancel()
        secretsTask = nil
        secretsLoaded = false
        writeNotBefore = nil
        me = HarbourSelf()
        callsignLog = CallsignLog()
        tallies.clear()
        budget = WriteBudget()
        crew = []
        demoCrew = []
        tags = nil
        heard = [:]
        crewHeardAt = nil
        darkLooks = 0
        lastLook = nil
        lookFailures = 0
        lookRetryAt = nil
        lastSent = nil
        acknowledgedUntil = nil
        sentNote = nil
        notedMates = []
        dropTags = []
        writePending = false
        writeFailures = 0
        serverHolds = nil
        closedUntil = nil
        installRecord = nil
        tokenRecord = nil
        linkHails = []
        lookups = [:]
        offeredName = nil
        loaded = false
        if heldLine != nil { heldLine = nil }
        if notice != nil { notice = nil }
        if HarbourEndpoint.isOpen, openness != .open { openness = .open }
    }

    /// Back to how the app is before anyone joins.
    private func clearPublished() {
        if phase != .dark { phase = .dark }
        if stateUntil != nil { stateUntil = nil }
        if ridingLightUntil != nil { ridingLightUntil = nil }
        if movingOnUntil != nil { movingOnUntil = nil }
        if isShowing { isShowing = false }
        if !plateRows.isEmpty { plateRows = [:] }
        if !plateReadings.isEmpty { plateReadings = [:] }
        if !crewRows.isEmpty { crewRows = [] }
        if callsign != nil { callsign = nil }
        if callsignSetting != .off { callsignSetting = .off }
        // The idle timer and the location's stand profile go back with it.
        if standShowing || standProfile { standViewChanged(false) }
        updateStand()
    }

    /// Settles your state at the harbour's time and publishes what changed:
    /// the lantern, the standing line, the plate's rows, the crew's rows.
    /// Announces a state or riding light that lowered itself.
    private func refresh(announce: Bool) {
        let now = now()
        let before = me
        me = me.settled(at: now)
        if me != before {
            if announce, let was = before.mooring {
                if me.mooring == nil {
                    say(HarbourText.lapsed)
                } else if was.ridingUntil != nil, me.mooring?.ridingUntil == nil {
                    say(HarbourText.ridingLightLowered)
                }
            }
            persistSelf()
        }
        let p = me.phase(at: now)
        if phase != p { phase = p }
        if seenBy != me.seenBy { seenBy = me.seenBy }
        let until = me.isShowing(at: now) ? me.mooring?.expiresAt : nil
        if stateUntil != until { stateUntil = until }
        let riding = me.ridingLight(at: now)
        if ridingLightUntil != riding { ridingLightUntil = riding }
        let moving = me.movingOn(at: now)
        if movingOnUntil != moving { movingOnUntil = moving }
        let showing = me.isShowing(at: now)
        if isShowing != showing { isShowing = showing }
        if callsignSetting != callsignLog.setting { callsignSetting = callsignLog.setting }
        let c = callsignLog.current(at: now)
        if callsign != c { callsign = c }
        rebuildCrewRows(at: now)
        rebuildPlateRows(at: now)
        updateHooks()
        updateStand()
        if standShowing, ridingLightUntil == nil { standViewChanged(false) }
        scheduleDeadline(at: now)
    }

    /// A change to your state: saved, published, and written after
    /// `HarbourSchedule.writeCoalesce` (a default), so a switch thrown back and
    /// forth costs one write.
    private func stateChanged() {
        persistSelf()
        refresh(announce: false)
        guard saves else { return }
        writePending = true
        writeVersion += 1
        scheduleFlush(after: HarbourSchedule.writeCoalesce)
    }

    /// Dark: saved, published, and sent at once (`DELETE`, never held).
    private func wentDark() {
        persistSelf()
        refresh(announce: false)
        setIdleTimer(off: false)
        guard saves else { return }
        writePending = true
        writeVersion += 1
        scheduleFlush(after: 0)
    }

    private func callsignChanged() {
        refresh(announce: false)
        guard saves, me.isShowing(at: Date()) else { return }
        writePending = true
        writeVersion += 1
        scheduleFlush(after: HarbourSchedule.writeCoalesce)
    }

    private func drawCallsign(at now: Date) {
        guard callsignLog.setting != .off else { return }
        let before = callsignLog
        if isDemo {
            var rng = HarbourDemo.random()
            _ = callsignLog.tonight(now: now, in: zone, using: &rng)
        } else {
            var rng = SystemRandomNumberGenerator()
            _ = callsignLog.tonight(now: now, in: zone, using: &rng)
        }
        if callsignLog != before { persistCallsign() }
    }

    private func say(_ line: String) {
        notice = line
        Announcer.say(line)
    }

    /// The fix hook, set only while you're at anchor (and joined, not the
    /// demo): renews near the pub, weighs anchor past 150 m plus the fix's accuracy.
    private func fixArrived(_ fix: HarbourFix) {
        let now = now()
        let pub = me.phase(at: now).pub
        switch me.check(fix, now: now, in: zone) {
        case .kept:
            return
        case .renewed:
            stateChanged()
        case .weighed:
            if let pub { say(HarbourText.weighed(at: pub.name)) }
            wentDark()
        }
    }

    private func updateHooks() {
        guard let app else { return }
        if isActive {
            if app.onPlateChanged == nil { app.onPlateChanged = { [weak self] in self?.plateChanged() } }
        } else if app.onPlateChanged != nil {
            app.onPlateChanged = nil
        }
        if saves, phase.way == .anchored {
            if app.onFix == nil { app.onFix = { [weak self] fix in self?.fixArrived(fix) } }
        } else if app.onFix != nil {
            app.onFix = nil
        }
    }

    /// The plate's pubs or the needle's pub changed: new rows, and a look if
    /// a square came on the plate with no answer from this step.
    private func plateChanged() {
        let now = now()
        rebuildPlateRows(at: now)
        rebuildCrewRows(at: now)
        guard !isDemo, mayLook(at: Date()) else { return }
        if !tallies.squaresToAsk(plateSquares(), now: Date()).isEmpty { wakeLook(now: true) }
    }

    private func rebuildPlateRows(at now: Date) {
        guard isActive, let app else {
            if !plateRows.isEmpty { plateRows = [:] }
            if !plateReadings.isEmpty { plateReadings = [:] }
            return
        }
        var anchoredCrew: Set<String> = []
        for row in crewRows {
            if case .showing(.anchored, let pub, _, _) = row.reading { anchoredCrew.insert(pub.place) }
        }
        let notOpen = !isDemo && !HarbourEndpoint.isOpen
        var rows: [String: HarbourText.PlateRow] = [:]
        var readings: [String: TallyReading] = [:]
        for bearing in app.bearings where !AppModel.isFromCrewNote(bearing.pub) {
            guard let place = bearing.pub.placeID, HarbourAPI.isPlaceID(place), rows[place] == nil else { continue }
            let reading: TallyReading = notOpen ? .notOpen : tallies.reading(place: place, in: HarbourSquare(pub: bearing.pub), now: now)
            rows[place] = HarbourText.plateRow(reading, crewAtAnchor: anchoredCrew.contains(place))
            readings[place] = reading
        }
        if rows != plateRows { plateRows = rows }
        if readings != plateReadings { plateReadings = readings }
    }

    private func rebuildCrewRows(at now: Date) {
        let target = app?.target?.pub.placeID
        let steering = app?.steering?.place
        var rows: [CrewRow] = []
        if isDemo {
            for mate in demoCrew {
                let reading = mate.note?.reading(at: now, heardAt: now) ?? .dark
                rows.append(row(mate.id, mate.label, mate.note?.callsign, reading, mate.aboardSince, target, steering))
            }
        } else if isJoined {
            for mate in crew {
                let reading: CrewReading
                if let h = heard[mate.id], let at = crewHeardAt {
                    reading = h.note?.reading(at: now, heardAt: at) ?? (now.timeIntervalSince(at) <= CrewNote.heardFor ? .dark : .noWord)
                } else {
                    reading = .noWord
                }
                rows.append(row(mate.id, mate.label, heard[mate.id]?.note?.callsign, reading, mate.aboardSince, target, steering))
            }
        }
        if rows != crewRows { crewRows = rows }
    }

    private func row(_ id: UUID, _ label: String, _ callsign: Callsign?, _ reading: CrewReading, _ since: Date,
                     _ target: String?, _ steering: String?) -> CrewRow {
        var place: String?
        if case .showing(_, let pub, _, _) = reading { place = pub.place }
        return CrewRow(id: id, label: label, callsign: callsign, reading: reading,
                       here: place != nil && place == target, aboardSince: since,
                       steering: place != nil && place == steering)
    }

    /// The squares a look asks about: the plate's pubs with a Place ID, the
    /// needle's first, at most four. A crew member's pub pinned past the
    /// survey (from their sealed note) is never among them: the look carries
    /// the crew's tags, and Seen by crew only keeps their pub from the server.
    /// Nor does a pub steered for go first: it's asked about only as one of the plate's.
    private func plateSquares() -> [HarbourSquare] {
        guard let app else { return [] }
        var pubs = app.bearings.map(\.pub).filter { !AppModel.isFromCrewNote($0) && ($0.placeID.map(HarbourAPI.isPlaceID) ?? false) }
        if app.steering == nil, let id = app.targetID, let i = pubs.firstIndex(where: { $0.id == id }), i > 0 {
            pubs.insert(pubs.remove(at: i), at: 0)
        }
        return HarbourSquare.squares(for: pubs)
    }

    /// Tonight's tags. When the night turns (noon) while the server holds
    /// notes under last night's, those are dropped on the next write.
    private func crewTags(at now: Date) -> CrewTags {
        let night = HarbourClock.tagNight(of: now, in: .current)
        if let tags, tags.night == night { return tags }
        if let old = tags, lastSent != nil {
            dropTags.append(contentsOf: crew.compactMap { old.mine[$0.id] })
        }
        let made = CrewTags(crew: crew, night: night)
        tags = made
        return made
    }

    // MARK: The stand and the idle timer

    private func updateStand() {
        let armed = isActive && sceneActive && ridingLightUntil != nil && (screen == .compass || screen == .stand)
        guard armed != standArmed else { return }
        standArmed = armed
        onStandArmed?(armed)
    }

    /// The idle timer is touched only by the stand view, and put back on
    /// whenever it ends, the light lowers, the app leaves the compass, or you go dark.
    private func setIdleTimer(off: Bool) {
        guard off != idleTimerOff else { return }
        idleTimerOff = off
        UIApplication.shared.isIdleTimerDisabled = off
    }

    // MARK: The deadline

    /// One task sleeps until the next thing lapses: your state, the riding
    /// light, Moving on, a crew note or its word, a tally's grace, the
    /// callsign's night, a closed harbour reopening, a held write.
    private func scheduleDeadline(at now: Date) {
        deadlineTask?.cancel()
        deadlineTask = nil
        guard isActive, sceneActive, let next = nextDeadline(after: now) else { return }
        let wait = next.timeIntervalSince(now) + 0.05
        deadlineTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            self.deadlineTask = nil
            self.deadlinePassed()
        }
    }

    private func nextDeadline(after now: Date) -> Date? {
        var soonest: Date?
        func consider(_ d: Date?) {
            guard let d, d > now else { return }
            if soonest.map({ d < $0 }) ?? true { soonest = d }
        }
        if let m = me.mooring {
            consider(m.expiresAt)
            consider(m.ridingUntil)
            consider(m.movingOnUntil)
        }
        if callsignLog.setting == .newEachNight { consider(callsignLog.until) }
        consider(closedUntil)
        let notes = isDemo ? demoCrew.compactMap(\.note) : heard.values.compactMap(\.note)
        for note in notes {
            consider(HarbourClock.date(note.expiresAt))
            consider(note.ridingUntil.map(HarbourClock.date))
            consider(note.movingOnUntil.map(HarbourClock.date))
        }
        if !isDemo, let at = crewHeardAt { consider(at.addingTimeInterval(CrewNote.heardFor)) }
        for answer in tallies.answers.values { consider(HarbourClock.date(answer.nextStep + HarbourTallies.grace)) }
        if let renew = standRenewal(at: now) { consider(max(renew, now.addingTimeInterval(1))) }
        return soonest
    }

    /// While the stand view shows at anchor, the location takes few fixes
    /// (`AppModel.setStandProfile`), so the anchor's renewal asks for one: when
    /// its window opens (`HarbourRules.renewWithin`), then every 5 minutes
    /// until it's renewed (a default).
    private func standRenewal(at now: Date) -> Date? {
        guard standShowing, saves, case .anchored = me.phase(at: now), let m = me.mooring else { return nil }
        let opens = m.expiresAt.addingTimeInterval(-HarbourRules.renewWithin)
        return opens > now ? opens : now.addingTimeInterval(Self.standFixEvery)
    }

    private static let standFixEvery: TimeInterval = 5 * 60

    private func deadlinePassed() {
        if let until = closedUntil, Date() >= until {
            closedUntil = nil
            if saves { HarbourVault.setDate(nil, forKey: DefaultsKey.harbourClosedUntil) }
            if case .closed = openness { openness = .open }
            updateLooking(opening: true)
            // The write held for the reopening goes, at its own spread time.
            if canTalk, writePending { scheduleFlush(after: 0) }
        }
        if standShowing, saves, case .anchored = me.phase(at: now()), let m = me.mooring,
           m.expiresAt.timeIntervalSince(now()) < HarbourRules.renewWithin {
            app?.askForFreshFix()
        }
        refresh(announce: true)
    }

    // MARK: - Looking

    private func mayLook(at now: Date) -> Bool {
        HarbourSchedule.mayLook(consented: canTalk, sceneActive: sceneActive, screen: screen, closedUntil: closedUntil, now: now)
    }

    private func updateLooking(opening: Bool) {
        guard mayLook(at: Date()) else {
            lookTask?.cancel()
            lookTask = nil
            return
        }
        if opening {
            let now = Date()
            let want = HarbourSchedule.looksOnOpening(tallies: tallies, squares: plateSquares(), withCrew: !crew.isEmpty,
                                                      lastLook: lastLook, now: now)
            wakeLook(now: want)
        } else if lookTask == nil {
            wakeLook(now: false)
        }
    }

    /// (Re)starts the look loop, looking at once if `now`. A look already in
    /// flight is left to finish: it covers what was asked.
    private func wakeLook(now: Bool) {
        guard !looking, mayLook(at: Date()) else { return }
        lookTask?.cancel()
        lookGeneration += 1
        let generation = lookGeneration
        lookTask = Task { [weak self] in
            await self?.lookLoop(lookFirst: now)
            if let self, self.lookGeneration == generation { self.lookTask = nil }
        }
    }

    private func lookLoop(lookFirst: Bool) async {
        var first = lookFirst
        while !Task.isCancelled, mayLook(at: Date()) {
            let due = first ? max(Date(), lookRetryAt ?? .distantPast) : nextLookDue()
            first = false
            let wait = due.timeIntervalSinceNow
            if wait > 0 {
                try? await Task.sleep(for: .seconds(wait))
                if Task.isCancelled { return }
            }
            guard mayLook(at: Date()) else { return }
            await lookOnce()
        }
    }

    /// When the next look is due: a retry's time while it's ahead, or the
    /// core's pace, never without a wait (`HarbourSchedule.nextLookDue`). An
    /// open link counts as crew for the pace, so its friend's ask isn't left
    /// for a whole step (a default).
    private func nextLookDue() -> Date {
        HarbourSchedule.nextLookDue(retryAt: lookRetryAt, lastLook: lastLook, withCrew: !crew.isEmpty || !linkHails.isEmpty,
                                    darkLooks: darkLooks, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                    unit: Double.random(in: 0..<1), now: Date())
    }

    /// One look: the plate's squares with no answer from this step, tonight's
    /// crew tags and open link slots, in one request, or nothing when there's
    /// nothing to ask.
    private func lookOnce() async {
        guard !looking else { return }
        looking = true
        defer { looking = false }
        let started = epoch
        // The crew's tags and open links are in the Keychain's part.
        guard await secretsReady(), epoch == started, !Task.isCancelled else { return }
        let now = Date()
        linkHails.removeAll { $0.expiresAt <= now }
        let tags = crewTags(at: now)
        let tagList = tags.lookTags(for: crew)
        let slots = Array(linkHails.map(\.slotID).prefix(HarbourRules.maxSlotsPerLook))
        guard let request = HarbourSchedule.look(squares: plateSquares(), tallies: tallies, tags: tagList, slots: slots, now: now) else {
            // Nothing to ask: a retry waited for is spent, and the pace runs from here.
            lastLook = now
            lookRetryAt = nil
            return
        }
        let answer = await fetch { client, token in await client.look(request, token: token) }
        // Cancelled on the way (the app left the compass): not a failure.
        guard !Task.isCancelled, epoch == started else { return }
        let at = Date()
        lastLook = at
        if answer.reply == .ok, let response = answer.value {
            lookFailures = 0
            lookRetryAt = nil
            await take(response, asked: request, tags: tags, at: at)
            guard epoch == started else { return }
        } else {
            lookFailures += 1
            tallies.recordFailure(at: at)
            lookRetryAt = HarbourSchedule.retry(after: answer.reply, failures: lookFailures, now: at, unit: Double.random(in: 0..<1))
        }
        refresh(announce: true)
    }

    /// Takes a look's answer: counts, the crew's notes (a box the same as
    /// last time isn't opened again) and link slots.
    private func take(_ response: HarbourAPI.LookResponse, asked: HarbourAPI.LookRequest, tags: CrewTags, at now: Date) async {
        tallies.record(response)
        tallies.prune(keeping: plateSquares(), now: now)
        if !asked.tags.isEmpty {
            var next: [UUID: HeardNote] = [:]
            var toOpen: [HarbourSeal.NoteBoxToOpen] = []
            for tag in asked.tags {
                guard let id = tags.byTheirTag[tag], let mate = crew.first(where: { $0.id == id }) else { continue }
                if let box = response.notes[tag] {
                    if let old = heard[id], old.box == box {
                        next[id] = old
                    } else {
                        next[id] = HeardNote(box: box, note: nil)
                        toOpen.append(HarbourSeal.NoteBoxToOpen(id: id, tag: tag, box: box, pairKey: mate.pairKey))
                    }
                } else {
                    next[id] = HeardNote(box: nil, note: nil)
                }
            }
            if !toOpen.isEmpty {
                let opened = await HarbourSeal.openNotes(toOpen)
                for (id, note) in opened { next[id]?.note = note }
            }
            // Crew removed meanwhile stay removed.
            let ids = Set(crew.map(\.id))
            heard = next.filter { ids.contains($0.key) }
            crewHeardAt = now
            darkLooks = heard.values.allSatisfy({ $0.note == nil }) ? darkLooks + 1 : 0
        }
        for slotID in asked.slots {
            if let state = response.slots[slotID] {
                takeSlot(slotID, state)
            } else {
                if let session = bringAboard, session.slotID == slotID { session.lapsed() }
                forgetLinkHail(slotID)
            }
        }
    }

    /// A link slot's state from a look: to the session showing it, or, with
    /// an ask and no session, a session picked up again to compare the words.
    private func takeSlot(_ slotID: String, _ state: HarbourAPI.HailState) {
        if let session = bringAboard, session.slotID == slotID {
            session.absorb(state)
            return
        }
        guard state.ask != nil, let hail = linkHails.first(where: { $0.slotID == slotID }),
              bringAboard?.stage.isOver ?? true else { return }
        let session = BringAboardSession(restoring: hail, harbour: self)
        bringAboard = session
        session.absorb(state)
    }

    // MARK: - Writing

    /// Until when a go-dark is owed: the server may still hold a state.
    private func owesDark(at now: Date) -> Bool {
        me.settled(at: now).mooring == nil && (serverHolds.map { now < $0 } ?? false)
    }

    /// Flushes after `delay`, in a task of its own so a later timer can't
    /// cancel a write in flight. A write waits for a 429's Retry-After and for
    /// a closed harbour to reopen, keeping only the latest state; a go-dark
    /// never waits.
    private func scheduleFlush(after delay: TimeInterval) {
        var delay = delay
        let now = Date()
        if let notBefore = writeWaitsUntil(now) { delay = max(delay, notBefore.timeIntervalSince(now)) }
        writeTask?.cancel()
        writeTask = Task { [weak self] in
            if delay > 0 {
                try? await Task.sleep(for: .seconds(delay))
                if Task.isCancelled { return }
            }
            guard let self else { return }
            self.writeTask = nil
            Task { await self.flush() }
        }
    }

    /// Until when the next write must wait for the harbour: a 429's
    /// Retry-After or a closed harbour's reopening. Nil for a go-dark, which never waits.
    private func writeWaitsUntil(_ now: Date) -> Date? {
        guard me.settled(at: now).mooring != nil,
              let notBefore = [writeNotBefore, closedUntil].compactMap({ $0 }).max(), notBefore > now else { return nil }
        return notBefore
    }

    private func flush() async {
        guard !flushing else {
            flushAgain = true
            return
        }
        flushing = true
        defer { flushing = false }
        repeat {
            flushAgain = false
            await writeOnce()
        } while flushAgain
    }

    /// Sends your state as it is now: `DELETE` while dark (only if the server
    /// may hold one), otherwise a mooring with crew notes sealed only where
    /// needed, held when `WriteBudget` says so.
    private func writeOnce() async {
        let started = epoch
        // The crew and the token are in the Keychain's part.
        guard canTalk || canSendDark, await secretsReady(), epoch == started else { return }
        let now = Date()
        let settled = me.settled(at: now)
        guard settled.mooring != nil else {
            await sendDark(at: now)
            return
        }
        guard canTalk, writePending else { return }
        guard budget.allows(at: now) else {
            hold(at: now)
            return
        }
        // The token first: a new one ends the old handle, so what to send depends on it.
        guard let token = await ensureToken(), epoch == started else {
            retryWrite(after: lastFailure)
            return
        }
        let tags = crewTags(at: now)
        let note = CrewNote(settled, callsign: callsignLog.current(at: now), now: now, in: zone)
        guard case .put(let bare) = settled.write(now: now, notes: [], dropTags: dropTags) else { return }
        let renewal = lastSent.map { bare.renews($0, acknowledgedUntil: acknowledgedUntil ?? .distantPast, now: now) } ?? false
        let everyone = !renewal || note != sentNote
        let mates = crew.filter { everyone || !notedMates.contains($0.id) }
        var boxes: [HarbourAPI.NoteBox] = []
        if let plain = note?.plaintext(), !mates.isEmpty {
            let targets = mates.compactMap { mate in tags.mine[mate.id].map { HarbourSeal.NoteTarget(tag: $0, pairKey: mate.pairKey) } }
            boxes = await HarbourSeal.sealNotes(plain, for: targets)
        }
        guard epoch == started, case .put(let request) = settled.write(now: now, notes: boxes, dropTags: dropTags) else { return }
        let version = writeVersion
        // Assume the worst: a write whose answer is lost may still have
        // landed, so from now until its expiry a go-dark is owed.
        holdUntil(HarbourClock.date(request.expiresAt))
        let answer = await fetch { client, token in await client.moor(request, token: token) }
        guard epoch == started else { return }
        // Again: a new token on the way (a new handle) cleared it, and the
        // write may have gone with that token.
        holdUntil(HarbourClock.date(request.expiresAt))
        let at = Date()
        guard answer.reply == .ok else {
            retryWrite(after: answer.reply)
            return
        }
        budget.record(at: at)
        writeFailures = 0
        writeNotBefore = nil
        if heldLine != nil { heldLine = nil }
        if tokenRecord?.token != token {
            // A new token came on the way: a new handle, which holds none of
            // the notes a renewal left out. Send everything again.
            persistBudget()
            flushAgain = true
            return
        }
        if let reply = answer.value {
            acknowledgedUntil = HarbourClock.date(reply.expiresAt)
            if me.apply(reply, to: request, now: at) {
                persistSelf()
                refresh(announce: false)
            }
        }
        lastSent = request
        sentNote = note
        if everyone { notedMates = Set(mates.map(\.id)) } else { notedMates.formUnion(mates.map(\.id)) }
        dropTags.removeFirst(min(dropTags.count, request.dropTags.count))
        persistBudget()
        if !dropTags.isEmpty {
            flushAgain = true
        } else if writeVersion == version {
            writePending = false
        }
        // A change made meanwhile keeps `writePending`; its own coalesced flush sends it.
    }

    private func sendDark(at now: Date) async {
        guard owesDark(at: now) else {
            writePending = false
            dropTags = []
            lastSent = nil
            acknowledgedUntil = nil
            sentNote = nil
            notedMates = []
            return
        }
        let started = epoch
        let reply = await call(goingDark: true) { client, token in await client.dark(token: token) }
        guard epoch == started else { return }
        guard reply == .ok else {
            retryWrite(after: reply)
            return
        }
        writeFailures = 0
        writeNotBefore = nil
        serverHolds = nil
        HarbourVault.setDate(nil, forKey: DefaultsKey.harbourServerHolds)
        // The server deletes every note this handle wrote.
        dropTags = []
        lastSent = nil
        acknowledgedUntil = nil
        sentNote = nil
        notedMates = []
        if me.settled(at: Date()).mooring == nil { writePending = false } else { flushAgain = true }
    }

    /// Until when the server may hold a state of yours, saved so a go-dark
    /// owed survives a relaunch. Only ever pushed later here; cleared by a
    /// go-dark that went, or a new handle.
    private func holdUntil(_ expiry: Date) {
        guard serverHolds.map({ expiry > $0 }) ?? true else { return }
        serverHolds = expiry
        HarbourVault.setDate(expiry, forKey: DefaultsKey.harbourServerHolds)
    }

    /// A write that didn't go: retried on the core's schedule, or dropped if
    /// refused (your state stays on this phone, as it is). After a 429 or a
    /// closed harbour, later changes wait for the same time (`writeNotBefore`).
    private func retryWrite(after reply: HarbourReply) {
        let now = Date()
        writeFailures += 1
        if let at = HarbourSchedule.retry(after: reply, failures: writeFailures, now: now, unit: Double.random(in: 0..<1)) {
            switch reply {
            case .wait, .closed: writeNotBefore = at
            default: break
            }
            scheduleFlush(after: at.timeIntervalSince(now))
        } else if case .upgrade = reply {
            writePending = false
        } else if case .refused = reply {
            writePending = false
        }
    }

    /// The server's limits: the write waits, keeping only the latest state.
    private func hold(at now: Date) {
        let until = budget.nextAllowed(at: now)
        let line = until.map { HarbourText.held(until: timeText($0)) } ?? HarbourText.heldForTheNight
        if heldLine != line {
            heldLine = line
            Announcer.say(line)
        }
        if let until { scheduleFlush(after: until.timeIntervalSince(now) + 1) }
    }

    // MARK: - Tokens and the install key

    /// Tonight's token, asked for on first need, the first request of a
    /// night (noon local) and with under an hour left. One request at a time.
    private func ensureToken() async -> String? {
        // The saved token and install come with the Keychain's part: a new one
        // asked for before then would end the handle in use.
        guard await secretsReady() else {
            lastFailure = .noWord
            return nil
        }
        if let t = tokenRecord,
           !HarbourSchedule.needsToken(expiresAt: t.expiresAt, issuedNight: t.night, now: Date(), in: .current) {
            return t.token
        }
        if let pending = tokenTask { return await pending.value }
        let task = Task { await self.newToken() }
        tokenTask = task
        let token = await task.value
        tokenTask = nil
        return token
    }

    private func dropToken(_ token: String) {
        guard tokenRecord?.token == token else { return }
        tokenRecord = nil
        HarbourVault.setSecret(Optional<TokenRecord>.none, HarbourVault.Item.token)
    }

    /// `POST /v1/token`, signed by the install key: registering again once on
    /// `install_unknown`, signing again once on `proof_invalid`.
    private func newToken() async -> String? {
        let started = epoch
        var registered = false
        var resigned = false
        while epoch == started {
            guard let install = await ensureInstall(), let id = install.installId, epoch == started else { return nil }
            let time = HarbourAPI.signedTime(now: Date(), serverOffset: serverOffset)
            guard let proof = try? await install.key.proof(for: HarbourAPI.tokenMessage(installId: id, time: time)) else {
                lastFailure = .noWord
                return nil
            }
            let answer = await client.token(HarbourAPI.TokenRequest(installId: id, time: time, proof: proof))
            guard epoch == started else { return nil }
            noteReply(answer.reply)
            switch answer.reply {
            case .ok:
                guard let value = answer.value else {
                    lastFailure = .noWord
                    return nil
                }
                let record = TokenRecord(token: value.token, expiresAt: HarbourClock.date(value.expiresAt),
                                         night: HarbourClock.tagNight(of: Date(), in: .current))
                tokenRecord = record
                HarbourVault.setSecret(record, HarbourVault.Item.token)
                newHandle()
                return value.token
            case .register where !registered:
                registered = true
                installRecord?.installId = nil
                HarbourVault.setSecret(installRecord, HarbourVault.Item.install)
            case .resign(let offset) where !resigned:
                resigned = true
                if let offset {
                    serverOffset = offset
                    HarbourVault.serverOffset = offset
                }
            default:
                lastFailure = answer.reply
                return nil
            }
        }
        return nil
    }

    /// A new token is a new handle: the server ended the old one's state and
    /// notes, the write budget starts again, and a state you're showing is sent again.
    private func newHandle() {
        budget.newHandle()
        persistBudget()
        lastSent = nil
        acknowledgedUntil = nil
        sentNote = nil
        notedMates = []
        dropTags = []
        serverHolds = nil
        HarbourVault.setDate(nil, forKey: DefaultsKey.harbourServerHolds)
        if heldLine != nil { heldLine = nil }
        if me.isShowing(at: Date()) {
            writePending = true
            writeVersion += 1
            scheduleFlush(after: 0)
        }
    }

    /// The install key and its ID, made and registered on first need.
    private func ensureInstall() async -> InstallRecord? {
        let started = epoch
        if installRecord == nil {
            guard let key = try? await InstallKey.makeOffMain(), epoch == started else {
                lastFailure = .noWord
                return nil
            }
            installRecord = InstallRecord(key: key, installId: nil)
            HarbourVault.setSecret(installRecord, HarbourVault.Item.install)
        }
        guard var record = installRecord else { return nil }
        if record.installId != nil { return record }
        guard let publicKey = try? await record.key.publicKeyOffMain() else {
            lastFailure = .noWord
            return nil
        }
        let answer = await client.install(HarbourAPI.InstallRequest(publicKey: publicKey))
        guard epoch == started else { return nil }
        noteReply(answer.reply)
        guard answer.reply == .ok, let id = answer.value?.installId else {
            lastFailure = answer.reply
            return nil
        }
        record.installId = id
        installRecord = record
        HarbourVault.setSecret(record, HarbourVault.Item.install)
        return record
    }

    /// What a reply says about the harbour itself: closed, or this build too old.
    private func noteReply(_ reply: HarbourReply) {
        switch reply {
        case .closed(let until):
            closedUntil = until
            if saves { HarbourVault.setDate(until, forKey: DefaultsKey.harbourClosedUntil) }
            if openness != .closed(until: until) { openness = .closed(until: until) }
            updateLooking(opening: false)
            scheduleDeadline(at: now())
        case .upgrade:
            if openness != .upgrade { openness = .upgrade }
        case .ok:
            if case .closed = openness {
                openness = .open
                closedUntil = nil
                if saves { HarbourVault.setDate(nil, forKey: DefaultsKey.harbourClosedUntil) }
            }
        default:
            break
        }
    }

    // MARK: - Leaving

    private func sendPendingLeave() {
        guard leaveTask == nil else { return }
        leaveTask = Task {
            await self.leaveOnce()
            self.leaveTask = nil
        }
    }

    /// `POST /v1/leave`, signed over `leaveMessage`, with the token if there
    /// was one: the only request sent without consent. Kept for a later
    /// activation while there's no word; dropped once done, or on a final refusal.
    private func leaveOnce() async {
        guard let pending = await HarbourVault.pendingLeave() else {
            HarbourVault.clearPendingLeave()
            if leavePending { leavePending = false }
            return
        }
        guard HarbourEndpoint.isOpen else { return }
        var token = pending.token
        var offset = serverOffset
        var resigned = false
        for _ in 0..<3 {
            let time = HarbourAPI.signedTime(now: Date(), serverOffset: offset)
            guard let proof = try? await pending.key.proof(for: HarbourAPI.leaveMessage(installId: pending.installId, time: time)) else { return }
            let reply = await client.leave(HarbourAPI.LeaveRequest(installId: pending.installId, time: time, proof: proof), token: token)
            switch reply {
            case .renewToken where token != nil:
                // An old token: the proof alone finds the handle.
                token = nil
            case .resign(let serverOffset) where !resigned:
                resigned = true
                offset = serverOffset ?? offset
            case .noWord, .wait, .closed:
                return
            default:
                // Done (204), unknown to the server, or finally refused.
                HarbourVault.clearPendingLeave()
                leavePending = false
                return
            }
        }
    }

    // MARK: - Saving

    private func persistSelf() {
        guard saves else { return }
        HarbourVault.set(me.settled(at: Date()), forKey: DefaultsKey.harbourSelf)
    }

    private func persistCallsign() {
        guard saves else { return }
        HarbourVault.set(callsignLog, forKey: DefaultsKey.harbourCallsign)
    }

    private func persistBudget() {
        guard saves else { return }
        HarbourVault.set(budget, forKey: DefaultsKey.harbourBudget)
    }

    /// Only once the saved crew is in: never over it with an empty list.
    private func saveCrew() {
        guard saves, secretsLoaded else { return }
        HarbourVault.setSecret(crew, HarbourVault.Item.crew)
    }

    private func saveHails() {
        guard saves, secretsLoaded else { return }
        HarbourVault.setSecret(linkHails, HarbourVault.Item.hails)
    }
}

extension PlaceLookup {
    /// A crew note's pub, by its Place ID, looked up with MapKit (iOS 18) off
    /// the main actor. Nil if MapKit doesn't know the place.
    @concurrent
    static func harbourPub(_ place: String) async -> HarbourPub? {
        guard HarbourAPI.isPlaceID(place), let id = MKMapItem.Identifier(rawValue: place),
              let item = try? await MKMapItemRequest(mapItemIdentifier: id).mapItem else { return nil }
        let c = item.placemark.coordinate
        let name = HarbourPubName.clean(item.name ?? "")
        guard CLLocationCoordinate2DIsValid(c), !name.isEmpty else { return nil }
        return HarbourPub(place: place, name: name, coordinate: Coordinate(latitude: c.latitude, longitude: c.longitude))
    }
}
