import Foundation
import BinnacleCore

/// A friend brought aboard: your own label for them, when they came aboard,
/// and the keys only your two phones hold. Kept in the Keychain on this
/// phone only (`HarbourVault`), at most `HarbourRules.maxCrew`.
struct CrewMate: Codable, Hashable, Identifiable, Sendable {
    var id: UUID
    /// Your label for them: the name they offered, unless you changed it.
    var label: String
    var aboardSince: Date
    /// The pair key both phones derived (32 bytes).
    var pairKey: Data
    /// Your public key for this pair: notes you write are tagged with it.
    var myKey: [UInt8]
    /// Theirs: notes they write to you are tagged with it.
    var theirKey: [UInt8]
}

/// Tonight's tags for the crew, worked out once a night (they change at noon
/// local, `HarbourClock.tagNight`) and kept in memory: the tag each note of
/// yours is filed under, and the tag each friend's note to you is.
struct CrewTags: Sendable {
    let night: String
    /// By crew member: where your note for them goes (the writer's tag).
    let mine: [UUID: String]
    /// By crew member: where their note for you is (the reader's tag).
    let theirs: [UUID: String]
    /// The reverse of `theirs`, for reading a look's notes.
    let byTheirTag: [String: UUID]

    init(crew: [CrewMate], night: String) {
        self.night = night
        var mine: [UUID: String] = [:], theirs: [UUID: String] = [:], back: [String: UUID] = [:]
        for mate in crew {
            mine[mate.id] = HarbourSeal.tag(pairKey: mate.pairKey, senderKey: mate.myKey, night: night)
            let t = HarbourSeal.tag(pairKey: mate.pairKey, senderKey: mate.theirKey, night: night)
            theirs[mate.id] = t
            back[t] = mate.id
        }
        self.mine = mine
        self.theirs = theirs
        byTheirTag = back
    }

    /// The tags a look asks for, newest crew first, at most 24.
    func lookTags(for crew: [CrewMate]) -> [String] {
        Array(crew.compactMap { theirs[$0.id] }.prefix(HarbourRules.maxTagsPerLook))
    }
}

/// What the last look brought from one crew member.
struct HeardNote: Sendable {
    /// The box as it came, so an unchanged one isn't opened again.
    var box: String?
    /// The note it held; nil for crew who are dark (no box) or a box that didn't open.
    var note: CrewNote?
}
