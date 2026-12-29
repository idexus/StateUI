import StateUI

/// Native window identity, geometry, constraints and operations - and what it is made of, as the gallery's look says.
struct WindowSample: SampleContent, ExampleContent {
    // listing: WindowSample
    @Environment(\.device) private var device
    @Environment(\.window) private var window

    @State private var renames = 0
    @State private var maximizable = true
    @State private var minimizable = true
    @State private var bounded = false
    @State private var width = 0.0
    @State private var height = 0.0
    // listing: end

    static let id = "window"
    static let title = "Window"
    static let summary = "Change the native window while it stays on screen."

    /// Listed where the host sizes a window: where the system or the browser does, its buttons would do nothing.
    static func shows(_ device: Device) -> Bool { device.honors(WindowContract.width) }

    static var code: String { Listings.joined("MainPage.created", "MainPage.look", "WindowSample") }

    var notes: (any View)? {
        Text("The available actions depend on the window system. Choose a background in Appearance.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }

    // listing: WindowSample
    var body: some View {
        VStack {
            DebugInfoLabel()

            Text(window.title ?? "Platform title")
                .font(.size(15).weight(.bold))

            HStack {
                action("Rename") {
                    renames += 1
                    window.title = "Gallery \(renames)"
                }
                .accessibilityIdentifier("window.rename")

                if device.honors(WindowContract.x), device.honors(WindowContract.y) {
                    action("Move to 80, 80") {
                        window.x = 80
                        window.y = 80
                    }
                    .accessibilityIdentifier("window.move")
                }
            }
            .spacing(10)

            HStack {
                action("900 × 650") {
                    window.width = 900
                    window.height = 650
                }
                .accessibilityIdentifier("window.compact")

                action("1100 × 800") {
                    window.width = 1100
                    window.height = 800
                }
                .accessibilityIdentifier("window.regular")
            }
            .spacing(10)

            if device.honors(WindowContract.isMaximizable) {
                option("Can maximize", id: "window.maximize", value: $maximizable)
                    .onChanged(maximizable) {
                        window.isMaximizable = maximizable
                    }
            }

            if device.honors(WindowContract.isMinimizable) {
                option("Can minimize", id: "window.minimize", value: $minimizable)
                    .onChanged(minimizable) {
                        window.isMinimizable = minimizable
                    }
            }

            if device.honors(WindowContract.maximumWidth), device.honors(WindowContract.maximumHeight) {
                // A maximum bounds maximizing too: maximized, the window grows to
                // it at most, and on a Mac it takes no full screen.
                option("At most 1200 × 900", id: "window.bounded", value: $bounded)
                    .onChanged(bounded) {
                        window.maximumWidth = bounded ? 1200 : nil
                        window.maximumHeight = bounded ? 900 : nil
                    }
            }

            Text("Sample frame: \(Int(width)) × \(Int(height))")
                .font(.size(13))
                .textColor(Palette.accent)
        }
        .spacing(12)
        .samples(\.layoutFrame[in: .global]) { frame in
            width = frame.width
            height = frame.height
        }
    }

    /// An action that writes the surrounding window session.
    private func action(_ title: String, _ write: @escaping () -> Void) -> some View {
        Button(title) { write() }
    }

    /// A native boolean window capability.
    private func option(_ title: String, id: String, value: Binding<Bool>) -> some View {
        Toggle(title, isOn: value).kind(.switch)
            .accessibilityIdentifier(id)
    }
    // listing: end
}
