import Foundation
import Observation
import BinnacleCore

/// One bring-aboard, on one phone, while its sheet is up (or, for a link,
/// while its slot lives): the exchange in docs/harbour-api.md, "Bringing
/// aboard", with the rule `BringAboard.outcome`.
///
/// A shows a code (or sends a link) carrying a fresh X25519 key and a slot;
/// B scans it and asks, sealing the name B offers; both phones show the same
/// three words if, and only if, they hold the same pair key. A taps Bring
/// aboard (its reply seals A's name and answer), B taps Bring aboard (its
/// confirm seals B's answer), and each phone makes the other crew once it has
/// seen the other's answer. "Not them" on either side ends it on both. The
/// server sees only the slot, B's public key and sealed boxes.
///
/// In person, each phone polls on `HarbourSchedule.hailPoll` (at most 44
/// polls in 5 minutes); a link's slot rides on the opener's looks.
@MainActor
@Observable
final class BringAboardSession: Identifiable {
    enum Role: Equatable {
        /// A: shows the code or sends the link.
        case opener
        /// B: scanned it.
        case asker
    }

    enum Stage: Equatable {
        /// Opening the slot (A) or sending the ask (B).
        case starting
        /// A: the code is up, and no one has scanned it (`HarbourText.waitingForScan`).
        case showing
        /// The three words are up to compare. A knows who's asking; B learns
        /// A's offered name with A's answer.
        case comparing
        /// This phone has said Bring aboard and waits for the other (`waitingForReply`).
        case waiting
        /// Crew now, under this label (`HarbourText.aboard`).
        case aboard(String)
        /// Over, with the line to show: Not them, the code ran out, no word,
        /// not open yet.
        case ended(String)

        var isOver: Bool {
            switch self {
            case .aboard, .ended: return true
            default: return false
            }
        }
    }

    let id = UUID()
    let role: Role
    /// A link (15 minutes, words read on a call) rather than a code shown in person.
    let link: Bool
    let isDemo: Bool

    private(set) var stage: Stage = .starting
    /// A: the code's content, the `/aboard` link with the invite after `#`,
    /// for the QR code and the share sheet. Nil until the slot is open.
    private(set) var code: String?
    /// The three words, once both keys are known (`PairingWords.line`, `.spoken`).
    private(set) var words: [String]?
    /// The name the other phone offered: B's in A's ask, A's in B's reply.
    private(set) var offeredByThem: String?
    /// The label you'll keep for them, prefilled with the name they offered
    /// and yours to change (`HarbourText.theirName`).
    var theirName = ""
    /// When the slot lapses.
    private(set) var expiresAt: Date?
    /// A step that didn't reach the harbour, to say under the buttons; the
    /// exchange stays where it was so it can be tried again.
    private(set) var problem: String?

    @ObservationIgnored private weak var harbour: HarbourModel?
    @ObservationIgnored private let keys: HarbourSeal.KeyPair
    @ObservationIgnored private var slot: [UInt8]
    /// A's public key: this phone's when opening, the code's when asking.
    @ObservationIgnored private var openerKey: [UInt8]
    /// B's public key: this phone's when asking, the ask's when opening.
    @ObservationIgnored private var askerKey: [UInt8]?
    @ObservationIgnored private var pairKey: Data?
    @ObservationIgnored private var mine: AboardAnswer?
    @ObservationIgnored private var theirs: AboardAnswer?
    /// A: the reply went. B: A's reply has come.
    @ObservationIgnored private var replied = false
    @ObservationIgnored private var confirmSent = false
    @ObservationIgnored private var startedAt = Date()
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    /// The next poll to send (`HarbourSchedule.hailPoll`), kept across a pause.
    @ObservationIgnored private var nextPoll = 1
    /// This code is polled (shown in person, under way); a pause stops the task, not this.
    @ObservationIgnored private var polling = false
    @ObservationIgnored private var sending = false

    var slotID: String { Base64URL.encode(slot) }

    // MARK: Making one

    /// A: a new key and slot, for a code or a link.
    init(opener harbour: HarbourModel, link: Bool) {
        self.harbour = harbour
        role = .opener
        self.link = link
        isDemo = false
        keys = HarbourSeal.newKeyPair()
        slot = HarbourSeal.randomBytes(HarbourCrypto.slotLength)
        openerKey = keys.publicKey
    }

    /// A, picked up again from a link slot whose ask a look brought.
    init(restoring hail: LinkHail, harbour: HarbourModel) {
        self.harbour = harbour
        role = .opener
        link = true
        isDemo = false
        keys = hail.keys.pair
        slot = hail.slot
        openerKey = keys.publicKey
        expiresAt = hail.expiresAt
        code = HarbourInvite(publicKey: keys.publicKey, slot: hail.slot).map { HarbourEndpoint.aboardLink($0).absoluteString }
        stage = .showing
    }

    /// B, from a scanned code.
    init(asker harbour: HarbourModel, invite: HarbourInvite) {
        self.harbour = harbour
        role = .asker
        link = false
        isDemo = false
        keys = HarbourSeal.newKeyPair()
        slot = invite.slot
        openerKey = invite.publicKey
        askerKey = keys.publicKey
    }

    /// The demo: A's side with Rona asking and GALE · OAR · TIDE up. Nothing is sent.
    init(demoIn harbour: HarbourModel) {
        self.harbour = harbour
        role = .opener
        link = false
        isDemo = true
        keys = HarbourSeal.KeyPair(privateKey: Data(), publicKey: HarbourDemo.invite?.publicKey ?? [])
        slot = HarbourDemo.invite?.slot ?? []
        openerKey = keys.publicKey
        code = HarbourDemo.invite.map { HarbourEndpoint.aboardLink($0).absoluteString }
        words = HarbourDemo.words
        offeredByThem = HarbourDemo.asker
        theirName = HarbourDemo.asker
        expiresAt = Date().addingTimeInterval(TimeInterval(BringAboard.ttl(link: false)))
        stage = .comparing
    }

    // MARK: The exchange

    /// Opens the slot (A) or sends the ask (B).
    func start() async {
        guard !isDemo, stage == .starting, let harbour else { return }
        guard harbour.canTalk else { return finish(.ended(harbour.line(for: .noWord))) }
        // `HarbourModel` starts one only once you've a name for new crew.
        guard let name = harbour.offeredName else { return finish(.ended(HarbourText.endedNotThem)) }
        switch role {
        case .opener: await open(harbour)
        case .asker: await ask(harbour, name: name)
        }
    }

    private func open(_ harbour: HarbourModel) async {
        for attempt in 0..<2 {
            let slotID = slotID, link = link
            let reply = await harbour.call { client, token in await client.openHail(slotID, link: link, token: token) }
            switch reply {
            case .ok:
                startedAt = Date()
                expiresAt = startedAt.addingTimeInterval(TimeInterval(BringAboard.ttl(link: link)))
                code = HarbourInvite(publicKey: keys.publicKey, slot: slot).map { HarbourEndpoint.aboardLink($0).absoluteString }
                stage = .showing
                if link, let expiresAt {
                    // A link's slot rides on looks, never polled.
                    harbour.rememberLinkHail(LinkHail(slot: slot, keys: SavedKeyPair(keys), expiresAt: expiresAt))
                } else {
                    startPolling()
                }
                return
            case .used where attempt == 0:
                // Someone's slot already: another, once.
                slot = HarbourSeal.randomBytes(HarbourCrypto.slotLength)
            default:
                return finish(.ended(harbour.line(for: reply)))
            }
        }
    }

    private func ask(_ harbour: HarbourModel, name: String) async {
        guard let pairKey = HarbourSeal.pairKey(privateKey: keys.privateKey, theirs: openerKey, slot: slot,
                                                opener: openerKey, asker: keys.publicKey),
              let plain = AboardNote(name: name).plaintext(),
              let box = HarbourSeal.seal(plain, pairKey: pairKey, context: HarbourCrypto.aboardContext(slot: slot, part: .ask)) else {
            return finish(.ended(HarbourText.codeRanOut))
        }
        self.pairKey = pairKey
        let body = HarbourAPI.HailAsk(pub: Base64URL.encode(keys.publicKey), box: box)
        let slotID = slotID
        let reply = await harbour.call { client, token in await client.ask(slotID, body, token: token) }
        switch reply {
        case .ok:
            startedAt = Date()
            expiresAt = startedAt.addingTimeInterval(TimeInterval(BringAboard.ttl(link: false)))
            words = HarbourSeal.words(pairKey: pairKey)
            stage = .comparing
            startPolling()
        case .lapsed, .used, .refused:
            // Run out, someone else scanned it first, or it's this phone's own code.
            finish(.ended(HarbourText.codeRanOut))
        default:
            finish(.ended(harbour.line(for: reply)))
        }
    }

    /// Bring aboard. Returns false, changing nothing, when the label for
    /// them isn't a name (`HarbourText.nameRule`).
    @discardableResult
    func bringAboard() -> Bool {
        guard stage == .comparing else { return false }
        if role == .opener || !theirName.isEmpty {
            guard let label = HarbourName.clean(theirName) else { return false }
            theirName = label
        }
        mine = .bringAboard
        problem = nil
        stage = .waiting
        if isDemo {
            finish(.aboard(theirName))
            return true
        }
        Task { await self.answer() }
        return true
    }

    /// Not them: ends it here, and on their phone.
    func notThem() {
        guard !stage.isOver else { return }
        mine = .notThem
        guard !isDemo else { return finish(.ended(HarbourText.endedNotThem)) }
        let canSay = role == .opener ? askerKey != nil : replied
        finish(.ended(HarbourText.endedNotThem))
        if canSay {
            Task { await self.answer() }
        } else {
            close()
        }
    }

    /// The sheet's Cancel: ends it and closes the slot.
    func cancel() {
        guard !stage.isOver else { return }
        finish(.ended(HarbourText.endedNotThem), quietly: true)
        if !isDemo { close() }
    }

    /// The sheet put away with a link's slot still open: its looks carry it on.
    func putAway() {
        polling = false
        pollTask?.cancel()
        pollTask = nil
        if !link || stage != .showing { cancel() }
    }

    /// The scene went to the background: nothing is polled there.
    func pause() {
        pollTask?.cancel()
        pollTask = nil
    }

    /// Back on screen: polling picks up where it is now, with one poll for
    /// the time away and none of the ones missed.
    func resume() {
        guard polling, pollTask == nil, !stage.isOver else { return }
        startPolling()
    }

    /// Takes a slot's state, from a poll or from a look.
    func absorb(_ state: HarbourAPI.HailState) {
        guard !isDemo, !stage.isOver else { return }
        switch role {
        case .opener:
            if askerKey == nil, let ask = state.ask { takeAsk(ask) }
            if replied, theirs == nil, let box = state.confirm, let pairKey,
               let plain = HarbourSeal.open(box, pairKey: pairKey, context: HarbourCrypto.aboardContext(slot: slot, part: .confirm)),
               let note = AboardNote(plaintext: plain) {
                theirs = note.answer
                settle()
            }
        case .asker:
            if !replied, let box = state.reply, let pairKey,
               let plain = HarbourSeal.open(box, pairKey: pairKey, context: HarbourCrypto.aboardContext(slot: slot, part: .reply)),
               let note = AboardNote(plaintext: plain) {
                replied = true
                theirs = note.answer
                offeredByThem = note.name
                if theirName.isEmpty, let name = note.name { theirName = name }
                if theirs == .notThem { return finish(.ended(HarbourText.endedNotThem)) }
                if mine != nil, !confirmSent { Task { await self.answer() } }
            }
        }
    }

    /// A: B's ask came. The words go up, with B's offered name.
    private func takeAsk(_ ask: HarbourAPI.HailAsk) {
        guard let theirKey = Base64URL.decode(ask.pub), theirKey.count == HarbourCrypto.publicKeyLength,
              let pairKey = HarbourSeal.pairKey(privateKey: keys.privateKey, theirs: theirKey, slot: slot,
                                                opener: keys.publicKey, asker: theirKey),
              let plain = HarbourSeal.open(ask.box, pairKey: pairKey, context: HarbourCrypto.aboardContext(slot: slot, part: .ask)),
              let note = AboardNote(plaintext: plain), let name = note.name else { return }
        askerKey = theirKey
        self.pairKey = pairKey
        words = HarbourSeal.words(pairKey: pairKey)
        offeredByThem = name
        theirName = name
        stage = .comparing
        Announcer.say(HarbourText.asking(name))
    }

    /// Sends this phone's answer: A's reply (with A's name), or B's confirm
    /// once A's reply has come (the server refuses a confirm before one).
    private func answer() async {
        guard !sending, let harbour, let pairKey, let mine else { return }
        sending = true
        defer { sending = false }
        let slotID = slotID
        let reply: HarbourReply
        switch role {
        case .opener:
            guard !replied else { return }
            let note = mine == .bringAboard ? AboardNote(name: harbour.offeredName, answer: mine) : AboardNote(answer: mine)
            guard let plain = note.plaintext(),
                  let box = HarbourSeal.seal(plain, pairKey: pairKey, context: HarbourCrypto.aboardContext(slot: slot, part: .reply)) else { return }
            reply = await harbour.call { client, token in await client.reply(slotID, box: box, token: token) }
            if reply == .ok || reply == .used { replied = true }
        case .asker:
            guard replied, !confirmSent else { return }
            guard let plain = AboardNote(answer: mine).plaintext(),
                  let box = HarbourSeal.seal(plain, pairKey: pairKey, context: HarbourCrypto.aboardContext(slot: slot, part: .confirm)) else { return }
            reply = await harbour.call { client, token in await client.confirm(slotID, box: box, token: token) }
            if reply == .ok || reply == .used {
                confirmSent = true
                if mine == .bringAboard { settle() }
            }
        }
        guard mine == .bringAboard, !stage.isOver else { return }
        switch reply {
        case .ok, .used: break
        case .lapsed: lapsed()
        default:
            // Back to the words, to try again.
            self.mine = nil
            stage = .comparing
            problem = harbour.line(for: reply)
        }
    }

    /// Both answers are in: crew, or not.
    private func settle() {
        guard let harbour, let pairKey else { return }
        switch BringAboard.outcome(mine: mine, theirs: theirs, slotLapsed: false) {
        case .crew:
            let theirKey = role == .opener ? askerKey : openerKey
            let label = HarbourName.clean(theirName) ?? offeredByThem ?? HarbourText.crew
            guard let theirKey, harbour.addMate(label: label, pairKey: pairKey, myKey: keys.publicKey, theirKey: theirKey) else {
                return finish(.ended(HarbourText.crewFull))
            }
            finish(.aboard(label))
        case .ended:
            finish(.ended(HarbourText.endedNotThem))
        case .waiting:
            break
        }
    }

    // MARK: Polling and ending

    /// Polls on `HarbourSchedule.hailPoll`'s times from when the code was
    /// shown. After each, on to the first poll still ahead
    /// (`HarbourSchedule.nextHailPoll`): polls missed to a slow answer, a
    /// 429's wait or time away aren't sent one after another.
    private func startPolling() {
        pollTask?.cancel()
        polling = true
        let started = startedAt
        pollTask = Task { [weak self] in
            guard let first = self?.nextPoll else { return }
            var poll = first
            while let offset = HarbourSchedule.hailPoll(poll, unit: Double.random(in: 0..<1)) {
                let wait = started.addingTimeInterval(offset).timeIntervalSinceNow
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                guard !Task.isCancelled, let self, !self.stage.isOver else { return }
                let notBefore = await self.pollOnce()
                guard !Task.isCancelled else { return }
                let from = max(Date(), notBefore ?? .distantPast)
                poll = HarbourSchedule.nextHailPoll(after: poll, elapsed: from.timeIntervalSince(started))
                self.nextPoll = poll
            }
            // Out of polls. A code has run out by now; a link rides on looks.
            guard let self, !self.link, !self.stage.isOver else { return }
            self.finish(.ended(HarbourText.codeRanOut))
        }
    }

    /// One poll. Returns when the harbour asked to wait until (a 429), if it did.
    private func pollOnce() async -> Date? {
        guard let harbour else { return nil }
        let slotID = slotID
        let answer = await harbour.fetch { client, token in await client.poll(slotID, token: token) }
        switch answer.reply {
        case .ok:
            if let state = answer.value { absorb(state) }
        case .lapsed:
            lapsed()
        case .wait(let seconds):
            return Date().addingTimeInterval(TimeInterval(max(seconds, 0)))
        default:
            break
        }
        return nil
    }

    /// The slot has gone: run out, or ended by the other phone's Not them or
    /// Cancel once the words were up.
    func lapsed() {
        guard !isDemo, !stage.isOver else { return }
        finish(.ended(words == nil ? HarbourText.codeRanOut : HarbourText.endedNotThem))
    }

    private func finish(_ end: Stage, quietly: Bool = false) {
        stage = end
        polling = false
        pollTask?.cancel()
        pollTask = nil
        if link { harbour?.forgetLinkHail(slotID) }
        guard !quietly else { return }
        switch end {
        case .aboard(let name):
            Announcer.say(HarbourText.aboard(name))
            harbour?.aboardHaptic()
        case .ended(let line):
            Announcer.say(line)
        default:
            break
        }
    }

    /// Closes the slot on the server, best effort.
    private func close() {
        guard let harbour, !isDemo else { return }
        let slotID = slotID
        Task { _ = await harbour.call { client, token in await client.closeHail(slotID, token: token) } }
    }
}
