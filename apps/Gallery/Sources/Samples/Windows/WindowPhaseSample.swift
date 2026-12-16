import StateUI

/// The three lifecycle scopes available to every view in a window.
struct WindowPhaseSample: SampleContent, ExampleContent {
    // listing: WindowPhaseSample
    /// The application as it runs.
    @Environment(\.application) var application

    /// The galleries - the scene the page is in.
    @Environment(\.scene) var scene

    /// The window this page is in.
    @Environment(\.window) var window
    // listing: end

    static let id = "windowPhase"
    static let title = "Phases"
    static let summary = "Read application, scene, and window lifecycle as state."

    var notes: (any View)? { nil }

    // listing: WindowPhaseSample
    var body: some View {
        VStack {
            DebugInfoLabel()

            PhaseRow(name: "application", value: "\(application.phase)")   // active, inactive or background
            PhaseRow(name: "the galleries", value: "\(scene.phase)")   // active, inactive or background
            PhaseRow(name: "this window", value: "\(window.phase)")   // active, inactive or background

            Text(verdict)
                .font(.size(14))
                .textColor(Palette.accent)
                .textAlignment(horizontal: .center)
        }
        .spacing(10)
    }

    /// What the three say together.
    private var verdict: String {
        if application.phase == .background {
            return "The application is out of sight."
        }

        if application.phase != .active {
            return "Another application is in front."
        }

        if scene.phase != .active {
            return "Another scene is in front of the galleries."
        }

        return "A gallery window is the one in front."
    }
    // listing: end
}

// listing: WindowPhaseSample
/// One phase: whose it is, and where it stands.
private struct PhaseRow: View {
    let name: String
    let value: String

    var body: some View {
        HStack {
            Text(name)
                .font(.size(13))
                .textColor(Palette.subtle)
                .width(110)
                .alignment(vertical: .center)

            Text(value)
                .font(.size(24).weight(.bold))
                .alignment(vertical: .center)
        }
        .spacing(12)
        .alignment(horizontal: .center)
    }
}
// listing: end
