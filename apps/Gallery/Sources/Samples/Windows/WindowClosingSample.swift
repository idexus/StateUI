import StateUI

/// A window asked before it closes: the gallery's window answers for itself, by a question to its user while the
/// switch is on.
struct WindowClosingSample: SampleContent, ExampleContent {
    // listing: WindowClosingSample
    /// Where the gallery is: whether its window asks before it closes is its state.
    let nav: Navigation

    /// The window this page stands in, closed from here.
    @Environment(\.window) private var window

    /// What the last close from here came to.
    @State private var said = ""
    // listing: end

    static let id = "windowClosing"
    static let title = "Closing"
    static let summary = "Turn the switch on, then close the window: it asks first."

    /// Listed where the host asks before its user closes a window.
    static func shows(_ device: Device) -> Bool { device.honors(WindowContract.closeRequested) }

    static var code: String { Listings.joined("MainPage.closing", "WindowClosingSample") }

    var notes: (any View)? { nil }

    // listing: WindowClosingSample
    var body: some View {
        VStack {
            Toggle("Ask before closing", isOn: nav.$asksBeforeClosing).kind(.switch)
                .accessibilityIdentifier("window.closing.asks")

            Button("Close this window", policy: .ignoreWhileRunning) { await close() }
                .accessibilityIdentifier("window.closing.close")

            Text(said)
                .font(.size(13))
                .textColor(Palette.accent)
                .accessibilityIdentifier("window.closing.said")
        }
        .spacing(10)
    }

    /// Closes the window as a program does: its page is asked as it is for the close button, and a refusal is
    /// thrown here.
    private func close() async {
        do {
            try await window.close()
        } catch WindowError.closeRefused {
            said = "WindowError.closeRefused - the window stays."
        } catch {
            said = "\(error)"
        }
    }
    // listing: end
}
