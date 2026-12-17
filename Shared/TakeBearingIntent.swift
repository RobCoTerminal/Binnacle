import AppIntents

/// The screens a control can open. One for now: the compass.
enum BinnacleScreen: String, AppEnum {
    case compass

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Screen" }
    static var caseDisplayRepresentations: [BinnacleScreen: DisplayRepresentation] { [.compass: "Compass"] }
}

/// Take a Bearing: opens Binnacle at the compass, from Control Center, the
/// Lock Screen's controls or the Action button. A control's open intent has
/// to be in both the app and the widget extension, so it lives in Shared/,
/// which both targets compile. The system brings the app forward and runs
/// `perform()` there; the app closes any sheet and retakes the bearing, as a
/// double tap on the glass does (`ControlActions`). From a cold start the app
/// opens on a fresh bearing anyway.
struct TakeBearingIntent: OpenIntent {
    static var title: LocalizedStringResource { "Take a Bearing" }
    static var description: IntentDescription { IntentDescription("Opens Binnacle at the compass and takes a fresh bearing.") }

    @Parameter(title: "Screen", default: .compass)
    var target: BinnacleScreen

    init() {}

    func perform() async throws -> some IntentResult {
        await MainActor.run { ControlActions.takeBearing?() }
        return .result()
    }
}

/// What the app does when a control runs in it, set by the app at launch.
/// Nothing in the widget extension, which never runs `perform()`.
@MainActor
enum ControlActions {
    static var takeBearing: (() -> Void)?
}
