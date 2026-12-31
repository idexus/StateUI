import StateUI

/// The galleries are a SCENE: as many gallery windows as the user opens, the
/// windows beside them, and the look they share.
struct MultiWindowSample: SampleContent, ExampleContent {
    // listing: MultiWindowSample
    /// The look every gallery window wears, which the Fonts and Colors
    /// windows change.
    let appearance: SessionAppearance

    /// The galleries' scene as it runs: its windows, and closing it whole.
    @Environment(\.scene) private var scene

    /// The application as it runs - which opens a window in the scene
    /// declaring it.
    @Environment(\.application) private var application

    /// What the last button answered: the window it opened or closed, or what
    /// it was refused with.
    @State private var said = "Nothing asked yet."
    // listing: end

    static let id = "multi-window"
    static let title = "More than one window"
    static let summary = "Tools, a window per value, and more gallery windows sharing one scene."

    static var code: String { Listings.joined("Gallery.SessionAppearance", "GalleryScene", "GalleryWindow", "MultiWindowSample") }

    /// Devices whose host can present independent windows.
    static let formFactors: Set<FormFactor> = [.tablet, .desktop]

    // listing: MultiWindowSample
    var body: some View {
        VStack {
            preview

            SectionTitle("The scene's windows")

            HStack {
                opens("Fonts", .fonts)
                opens("Colors", .colors)
            }
            .spacing(10)
            .alignment(horizontal: .center)

            HStack {
                closes("Close fonts", .fonts)
                closes("Close colors", .colors)
            }
            .spacing(10)
            .alignment(horizontal: .center)

            VStack {
                DebugInfoLabel()

                Text(said)
                    .font(.monospaced.size(13))
                    .textColor(Palette.accent)
                    .textAlignment(horizontal: .center)

                Text("Windows in this scene: \(scene.windows.count)")
                    .font(.size(13))
                    .textAlignment(horizontal: .center)

                Text(scene.windows.map { $0.title ?? "untitled" }.joined(separator: " · "))
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(4)

            SwitchRow("Hide them behind another scene", appearance.$hidesTools)
            SwitchRow("Keep them on top", appearance.$floatsTools)

            SectionTitle("A window per value")

            HStack {
                swatch(1)
                swatch(2)
                swatch(3)
            }
            .spacing(10)
            .alignment(horizontal: .center)

            Button("Close swatch 2", policy: .ignoreWhileRunning) { await closeSwatch(2) }
                .alignment(horizontal: .center)

            SectionTitle("More gallery windows")

            Button("New gallery window", policy: .ignoreWhileRunning) { await openAnother() }
                .alignment(horizontal: .center)
                .accessibilityIdentifier("scene.open")

            Button("Close every gallery window", policy: .ignoreWhileRunning) { await closeThis() }
                .alignment(horizontal: .center)
                .accessibilityIdentifier("scene.close")
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Fonts and Colors are windows of the galleries' scene: they change the "
            + "look every gallery window wears, and close with the scene. A swatch "
            + "window exists once per value, its number lent to it as a binding: open "
            + "Swatch 1 and Swatch 2, and Next or a step in Swatch 1 is refused, as "
            + "Swatch 2 shows that number. Another gallery window has a place of its "
            + "own and the scene's look.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }

    // listing: MultiWindowSample
    /// A line in the scene's font, on its color - what its two windows change.
    private var preview: some View {
        let worn = appearance.look(dark: application.info.theme == .dark).bars.color

        return Text("The quick brown fox jumps over the lazy dog.")
            .font(.family(appearance.font.isEmpty ? .system : "\(appearance.font)").size(20))
            .textColor(worn.carriesThemesWords ? Palette.text : .white)
            .textAlignment(horizontal: .center)
            .padding(12)
            .background(worn.color(system: application.info.accentColor, for: .bar))
    }

    /// The button that opens one of the scene's windows.
    private func opens(_ caption: String, _ kind: WindowKind<Void>) -> some View {
        Button(caption, policy: .ignoreWhileRunning) { await open(kind, caption) }
            .accessibilityIdentifier(handle("window.open", caption))
    }

    /// The button that closes it.
    private func closes(_ caption: String, _ kind: WindowKind<Void>) -> some View {
        Button(caption, policy: .ignoreWhileRunning) { await close(kind, caption) }
            .accessibilityIdentifier(handle("window.close", caption))
    }

    /// Opens a window of the scene, and says what came of it.
    private func open(_ kind: WindowKind<Void>, _ caption: String) async {
        do {
            try await application.openWindow(kind)
            said = "\(caption): opened."
        } catch WindowError.alreadyOpen {
            said = "\(caption): WindowError.alreadyOpen - it is open already."
        } catch {
            said = "\(caption): \(error)"
        }
    }

    /// Closes one, and says what came of it.
    private func close(_ kind: WindowKind<Void>, _ caption: String) async {
        do {
            try await application.closeWindow(kind)
            said = "\(caption): closed."
        } catch WindowError.notOpen {
            said = "\(caption): WindowError.notOpen - it is not open."
        } catch {
            said = "\(caption): \(error)"
        }
    }

    /// Opens one more gallery window, as *File ▸ New Window* does.
    private func openAnother() async {
        do {
            try await application.openWindow()
            said = "Another gallery window is open."
        } catch {
            said = "Another gallery window: \(error)"
        }
    }

    /// The button that opens one swatch's window.
    private func swatch(_ number: Int) -> some View {
        Button("Swatch \(number)", policy: .ignoreWhileRunning) { await openSwatch(number) }
            .background(SwatchPage.color(of: number))
            .textColor(.white)
            .shape(.roundedRectangle(8))
            .accessibilityIdentifier("window.open.swatch.\(number)")
    }

    /// Opens a swatch's window, and says what came of it.
    private func openSwatch(_ number: Int) async {
        do {
            try await application.openWindow(.swatch, value: number)
            said = "Swatch \(number): opened."
        } catch WindowError.alreadyOpen {
            said = "Swatch \(number): WindowError.alreadyOpen - it is open already."
        } catch {
            said = "Swatch \(number): \(error)"
        }
    }

    /// Closes one, and says what came of it.
    private func closeSwatch(_ number: Int) async {
        do {
            try await application.closeWindow(.swatch, value: number)
            said = "Swatch \(number): closed."
        } catch WindowError.notOpen {
            said = "Swatch \(number): WindowError.notOpen - it is not open."
        } catch {
            said = "Swatch \(number): \(error)"
        }
    }

    /// Ends the scene - every gallery window and every window beside them.
    private func closeThis() async {
        do {
            try await scene.close()
        } catch {
            said = "The scene: \(error)"
        }
    }
    // listing: end
}
