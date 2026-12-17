import Foundation

/// What the Almanac widget shows at one moment, worked out here so that
/// every face agrees and the rules are tested. The widget is the
/// instrument's almanac: the moon as it hangs in your sky, and when the lamp
/// is lit (the end of civil twilight, the sun 6° down, when the app's
/// binnacle lamp is fully lit too, `Lighting`). Nothing on it points
/// anywhere, and nothing mentions a pub.
///
/// By day (from sunrise until the lamp is lit) the headline is when it will
/// be, and the second line what the moon does tonight. By night it's the
/// moon's next rise or set before sunrise, else sunrise. Without a position
/// the page keeps to what needs none: the moon's phase, its lit fraction and
/// the next principal phases. Times aren't guessed from the time zone, which
/// puts dusk in Orkney and London twenty minutes apart in December.
public struct AlmanacPage: Sendable {
    /// One line: a caps label, and a figure where it has one (a time, a
    /// percentage), plus a 16-point direction for rises and sets.
    public enum Line: Hashable, Sendable {
        case event(Almanac.Event.Kind, Date, toward: String?)
        /// The moon is up now, in that direction.
        case moonUp(toward: String)
        case moonUpAllNight
        case noMoonTonight
        /// The lit fraction and the phase's name, when nothing else is due.
        case lit(Double, Almanac.Phase)
        /// The sun never gets 6° down: the Northern Isles' simmer dim.
        case twilightAllNight
        case sunUpAllNight
        case noSunriseToday
        /// A principal phase and its instant (the faces name the day).
        case phase(Almanac.Phase, Date)
        /// Location is allowed for widgets, but no fix has come.
        case positionNotKnown

        public var date: Date? {
            switch self {
            case .event(_, let d, _), .phase(_, let d): d
            default: nil
            }
        }
    }

    public struct Row: Hashable, Sendable {
        public enum State: Sendable { case past, next, toCome }
        public var line: Line
        public var state: State
    }

    /// The medium's foot.
    public enum Note: Hashable, Sendable {
        case positionNotKnown
        /// The kept fix is over a day old: say whose sky this is.
        case fixFrom(Date)
        case longestNight, shortestNight
    }

    public struct PhaseDate: Hashable, Sendable {
        public var phase: Almanac.Phase
        public var date: Date
    }

    public var date: Date
    public var moon: Almanac.Moon
    /// Degrees clockwise from straight up to the middle of the moon's lit
    /// edge, as it hangs in your sky (as it will when it next rises, while
    /// it's down). Without a position, the northern view: lit on the right
    /// while waxing.
    public var limb: Double
    public var hasPosition: Bool
    /// South of the equator a waxing moon is lit on its left, so a phase
    /// symbol drawn for northern skies is mirrored there.
    public var isSouthern: Bool
    public var headline: Line
    public var secondary: Line
    /// The medium's evening: sunset, lamp lit, the moon, sunrise; or, without
    /// a position, the next four principal phases.
    public var rows: [Row]
    public var note: Note?
    public var phases: [PhaseDate]
    /// The moon's next rise or set within a day, for the Lock Screen's
    /// circle; nil without a position or when there's none.
    public var nextMoonEvent: Almanac.Event?

    /// The events a page needs around `now`: from a day before to a day and
    /// two thirds after. A timeline works them out once (`events(around:)`)
    /// and passes them to every entry.
    public static func events(around start: Date, through end: Date, at coordinate: Coordinate) -> [Almanac.Event] {
        Almanac.events(from: start.addingTimeInterval(-26 * 3600), to: end.addingTimeInterval(40 * 3600), at: coordinate)
    }

    /// - Parameters:
    ///   - position: where the sky is read from; nil without a fix.
    ///   - events: `events(around:through:at:)` covering `now`; worked out here if nil.
    ///   - fixDate: when the position was taken, for the stale-fix note.
    ///   - positionAllowed: location reaches the widgets, so a missing fix is
    ///     worth saying.
    public init(at now: Date, position: Coordinate?, events: [Almanac.Event]? = nil, fixDate: Date? = nil,
                positionAllowed: Bool = false, calendar: Calendar = .autoupdatingCurrent) {
        date = now
        moon = Almanac.moon(at: now)
        phases = Self.principalPhases(after: now, count: 4)
        guard let position else {
            hasPosition = false
            isSouthern = false
            limb = moon.isWaxing ? 90 : 270
            headline = .lit(moon.illumination, moon.phase)
            secondary = positionAllowed ? .positionNotKnown : .phase(phases[0].phase, phases[0].date)
            rows = phases.enumerated().map { Row(line: .phase($1.phase, $1.date), state: $0 == 0 ? .next : .toCome) }
            note = positionAllowed ? .positionNotKnown : nil
            nextMoonEvent = nil
            return
        }
        hasPosition = true
        isSouthern = position.latitude < 0
        let events = events ?? Self.events(around: now, through: now, at: position)
        func first(_ kind: Almanac.Event.Kind, after t: Date, before u: Date? = nil) -> Almanac.Event? {
            events.first { $0.kind == kind && $0.date > t && (u == nil || $0.date < u!) }
        }
        func last(_ kind: Almanac.Event.Kind, atOrBefore t: Date) -> Almanac.Event? {
            events.last { $0.kind == kind && $0.date <= t }
        }
        func line(_ e: Almanac.Event) -> Line {
            .event(e.kind, e.date, toward: e.azimuth.map(CompassPoint.sixteenPoint(of:)))
        }
        // Every lookup for tonight stays within a day, so a polar sky, where
        // the next sunrise or moonset can be days off, never puts another
        // day's time on a row that shows only the clock.
        let day: TimeInterval = 24 * 3600
        func sunrise(after t: Date) -> Almanac.Event? {
            first(.sunrise, after: t, before: t.addingTimeInterval(day))
        }
        /// What the moon does over the night from `dusk` to `dawn`; with no
        /// sunrise to end it (a polar winter), until the next dawn, or a day.
        func moonLine(from dusk: Date, to dawn: Date?) -> Line {
            let end = dawn ?? first(.dawn, after: dusk, before: dusk.addingTimeInterval(day))?.date ?? dusk.addingTimeInterval(day)
            if Almanac.isUp(.moon, at: dusk, coordinate: position) {
                if let set = first(.moonset, after: dusk, before: end) { return line(set) }
                return .moonUpAllNight
            }
            if let rise = first(.moonrise, after: dusk, before: end) { return line(rise) }
            return .noMoonTonight
        }

        nextMoonEvent = events.first { ($0.kind == .moonrise || $0.kind == .moonset) && $0.date > now
            && $0.date < now.addingTimeInterval(24 * 3600) }
        let moonIsUp = Almanac.isUp(.moon, at: now, coordinate: position)
        let nextRise = first(.moonrise, after: now, before: now.addingTimeInterval(26 * 3600))
        limb = Almanac.brightLimb(at: moonIsUp ? now : (nextRise?.date ?? now), coordinate: position)

        let duskAhead = first(.dusk, after: now), riseAhead = first(.sunrise, after: now), setAhead = first(.sunset, after: now)
        let horizon = now.addingTimeInterval(36 * 3600)
        let within = { (e: Almanac.Event?) in e.flatMap { $0.date < horizon ? $0 : nil } }
        let d = within(duskAhead), r = within(riseAhead), s = within(setAhead)

        var night: (sunset: Almanac.Event?, dusk: Almanac.Event?, sunrise: Almanac.Event?)? = nil
        if d == nil && r == nil && s == nil {
            // Polar day or night: no sunrise, sunset or dusk for a day and a half.
            let sunUp = Almanac.isUp(.sun, at: now, coordinate: position)
            let moonEvent = [first(.moonrise, after: now), first(.moonset, after: now)]
                .compactMap { $0 }.filter { $0.date < now.addingTimeInterval(24 * 3600) }.min { $0.date < $1.date }
            headline = moonEvent.map(line) ?? .lit(moon.illumination, moon.phase)
            secondary = sunUp ? .sunUpAllNight : .noSunriseToday
        } else if let d, r == nil || d.date < r!.date {
            // Day: the lamp is lit tonight.
            headline = line(d)
            let rise = sunrise(after: d.date)
            secondary = moonLine(from: d.date, to: rise?.date)
            // Tonight's sunset: still to come, or just gone if the sky is in
            // its evening twilight; none in a polar winter.
            let set = events.last { $0.kind == .sunset && $0.date < d.date && $0.date > d.date.addingTimeInterval(-day / 2) }
            night = (set, d, rise)
        } else if let s, let r, s.date < r.date {
            // The sun will set but never get 6° down: twilight all night.
            headline = line(s)
            secondary = .twilightAllNight
            night = (s, nil, r)
        } else {
            // Night, until sunrise.
            let rise = sunrise(after: now)
            let end = rise?.date ?? now.addingTimeInterval(day)
            let moonEvent = [first(.moonrise, after: now, before: end), first(.moonset, after: now, before: end)]
                .compactMap { $0 }.min { $0.date < $1.date }
            if let moonEvent {
                headline = line(moonEvent)
            } else if let rise {
                headline = line(rise)
            } else {
                headline = .lit(moon.illumination, moon.phase)
            }
            if moonIsUp {
                secondary = .moonUp(toward: CompassPoint.sixteenPoint(of: Sky.moon(at: now, coordinate: position).azimuth))
            } else if moonEvent?.kind == .moonrise, let rise {
                secondary = line(rise)
            } else {
                secondary = .lit(moon.illumination, moon.phase)
            }
            let gone = last(.sunset, atOrBefore: now).flatMap { $0.date > now.addingTimeInterval(-day) ? $0 : nil }
            // The lamp was lit after that sunset, unless the twilight lasts all night.
            let lit = last(.dusk, atOrBefore: now).flatMap { e in gone.map { e.date > $0.date } == true ? e : nil }
            night = (gone, lit, rise)
        }

        if let night, night.sunset != nil || night.dusk != nil {
            // Sunset, lamp lit, the moon, sunrise. In a polar winter the lamp
            // is still lit (the sun gets within 6° of the horizon at noon)
            // with no sunset or sunrise to frame it.
            let lamp: Line = night.dusk.map(line) ?? .twilightAllNight
            let moonRow = moonLine(from: (night.dusk ?? night.sunset)!.date, to: night.sunrise?.date)
            let lines: [Line] = (night.sunset.map { [line($0)] } ?? []) + [lamp, moonRow]
                + [night.sunrise.map(line) ?? .noSunriseToday]
            var nextTaken = false
            rows = lines.map { l in
                guard let when = l.date else { return Row(line: l, state: .toCome) }
                if when < now { return Row(line: l, state: .past) }
                defer { nextTaken = true }
                return Row(line: l, state: nextTaken ? .toCome : .next)
            }
        } else {
            rows = phases.enumerated().map { Row(line: .phase($1.phase, $1.date), state: $0 == 0 ? .next : .toCome) }
        }

        if let fixDate, now.timeIntervalSince(fixDate) > 24 * 3600 {
            note = .fixFrom(fixDate)
        } else if night != nil {
            note = Self.solstice(tonight: now, calendar: calendar).map { december in
                (december == (position.latitude >= 0)) ? .longestNight : .shortestNight
            }
        } else {
            note = nil
        }
    }

    /// The next `count` principal phases after `date`.
    public static func principalPhases(after date: Date, count: Int) -> [PhaseDate] {
        var found: [PhaseDate] = []
        var from = date
        for _ in 0..<count {
            let next = Almanac.nextPrincipalPhase(after: from)
            found.append(PhaseDate(phase: next.phase, date: next.date))
            from = next.date.addingTimeInterval(3600)
        }
        return found
    }

    /// Whether tonight (the night whose midnight is nearest `now`'s evening)
    /// holds a solstice: true for December's, false for June's, nil for
    /// neither. The longest night is the one the solstice falls in.
    static func solstice(tonight now: Date, calendar: Calendar) -> Bool? {
        let startOfDay = calendar.startOfDay(for: now)
        let midnight = calendar.component(.hour, from: now) >= 12
            ? (calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay) : startOfDay
        let before = Sky.sunLongitude(at: midnight.addingTimeInterval(-12 * 3600))
        let after = Sky.sunLongitude(at: midnight.addingTimeInterval(12 * 3600))
        if before < 270 && after >= 270 { return true }
        if before < 90 && after >= 90 { return false }
        return nil
    }

    /// When a timeline needs an entry, from `start` for `hours`: now, a
    /// second after every event (so a line turns over at the minute), every
    /// local :00 and :30 (the moon's direction and lit fraction drift), and
    /// each local midnight (for the day names). Events are always kept, even
    /// close to the start or to each other; the half hours and midnights are
    /// left out within five minutes of any kept entry, as Apple asks.
    public static func entryDates(from start: Date, hours: Double = 24, events: [Almanac.Event],
                                  calendar: Calendar = .autoupdatingCurrent) -> [Date] {
        let end = start.addingTimeInterval(hours * 3600)
        let eventDates = Set(events.map { $0.date.addingTimeInterval(1) }.filter { $0 > start && $0 <= end })
        var midnights: [Date] = []
        var day = calendar.startOfDay(for: start)
        while let next = calendar.date(byAdding: .day, value: 1, to: day), next <= end {
            midnights.append(next); day = next
        }
        let fixed = ([start] + eventDates).sorted()
        var kept = fixed
        for d in (ShipsBell.strikeDates(after: start, through: end, calendar: calendar) + midnights).sorted() {
            if !kept.contains(where: { abs($0.timeIntervalSince(d)) < 300 }) { kept.append(d) }
        }
        return kept.sorted()
    }
}
