import AppIntents
import SwiftUI
import WidgetKit

/// Take a Bearing, for Control Center, the Lock Screen's two controls and the
/// Action button: one press opens the compass. A launcher belongs here, where
/// Apple puts launchers, rather than as a Lock Screen widget.
struct TakeBearingControl: ControlWidget {
    static let kind = "com.example.binnacle.take-a-bearing"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: TakeBearingIntent()) {
                Label("Take a Bearing", systemImage: "location.north.circle")
            }
        }
        .displayName("Take a Bearing")
        .description("Opens Binnacle at the compass.")
    }
}
