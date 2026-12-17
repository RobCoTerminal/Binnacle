import SwiftUI
import WidgetKit

/// Binnacle's widgets: the Almanac on the Home Screen and the Lock Screen,
/// and Take a Bearing in Control Center, on the Lock Screen and on the Action
/// button. The fonts come from the app's own bundle (`FontShelf`), so the
/// extension carries no copy of them.
@main
struct BinnacleWidgets: WidgetBundle {
    init() {
        FontShelf.registerBundled()
    }

    var body: some Widget {
        AlmanacWidget()
        TakeBearingControl()
    }
}
