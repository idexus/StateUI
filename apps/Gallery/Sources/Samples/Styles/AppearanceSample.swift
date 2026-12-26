import StateUI

/// The look the gallery wears, all of it in one place: its bars, what its
/// window and its sidebar are made of, each in a color of its own, and its
/// theme.
struct AppearanceSample: SampleContent, ExampleContent {
    // listing: AppearanceSample
    /// The gallery's look, which every gallery window wears.
    let appearance: SessionAppearance

    /// The application, whose theme is held here.
    @Environment(\.application) private var application

    /// The device - a phone stands the two looks one under the other.
    @Environment(\.device) private var device
    // listing: end

    static let id = "appearance"
    static let title = "Appearance"
    static let summary = "What the bars, the window and the sidebar are made of, and the theme: "
        + "the platform's own, or yours."

    static var code: String { Listings.joined("AppearanceSample", "MainPage.look", "Gallery.Looks", "AppStyles.bars") }

    // listing: AppearanceSample
    /// The themes the application may hold, in the order they are offered.
    private static let themes: [(name: String, theme: Theme?)] = [
        ("The system's", nil), ("Light", .light), ("Dark", .dark),
    ]

    /// How the bars' items may stand, in the order they are offered.
    private static let barItemLooks: [(name: String, look: BarItemLook)] = [
        ("The Web's own", .automatic), ("Glass", .glass), ("Plain", .plain), ("Rounded", .rounded),
    ]

    /// The accents the application may hold, the platform's first.
    private static let accents: [(name: String, color: Color?)] =
        [("The platform's", nil)] + AccentChoice.own.map { ($0.name, $0.color(system: .accent, for: .bar)) }

    var body: some View {
        // Read here, so a theme held anywhere builds the picker again at its
        // new place.
        let application = self.application
        let themes = Self.themes
        let accents = Self.accents

        return VStack {
            // The theme first: which of the two looks below the gallery wears.
            SectionTitle("The theme")
            Picker(themes.map(\.theme), selection: application.$theme) { theme in
                themes.first { $0.theme == theme }?.name ?? ""
            }
                .accessibilityIdentifier("appearance.theme")
                .accessibilityLabel("Theme")

            // The accent the platform draws its controls in, where the user
            // chooses none for the system.
            SectionTitle("The accent")
            Picker(accents.map(\.color), selection: application.$accentColor) { color in
                accents.first { $0.color == color }?.name ?? ""
            }
                .accessibilityIdentifier("appearance.accent")
                .accessibilityLabel("Accent")

            // A glyph in the accent, and one in the color the platform
            // writes words in - the color a panel's tools wear.
            SectionTitle("The words color")
            HStack {
                Button {} label: {
                    Label("In the accent", icon: .info)
                }
                .textColor(.accent)
                .background(.transparent).lineWidth(0)
                Button {} label: {
                    Label("In the words color", icon: .info)
                }
                .textColor(.text)
                .background(.transparent).lineWidth(0)
            }
            .spacing(8)
            .wraps(true)

            #if WEB
            // The bars' items, which the Web draws itself: one look for both
            // bars, and one for the bar at a page's foot in its place.
            SectionTitle("The bars' items")
            Picker(Self.barItemLooks.map(\.look), selection: appearance.$barItemLook) { option in
                Self.barItemLooks.first { $0.look == option }?.name ?? ""
            }
                .accessibilityIdentifier("appearance.barItemLook")
                .accessibilityLabel("Items on both bars")
            Toggle("Another look at the foot", isOn: appearance.$footHasItsOwnLook).kind(.switch)
                .accessibilityIdentifier("appearance.footHasItsOwnLook")
            if appearance.footHasItsOwnLook {
                Picker(Self.barItemLooks.map(\.look), selection: appearance.$footItemLook) { option in
                    Self.barItemLooks.first { $0.look == option }?.name ?? ""
                }
                    .accessibilityIdentifier("appearance.footItemLook")
                    .accessibilityLabel("Items at the foot")
            }
            Text("Room between the groups at the foot")
            Slider(appearance.$footGroupSpacing)
                .minimum(0).maximum(40)
                .accessibilityIdentifier("appearance.footGroupSpacing")
                .accessibilityLabel("Room between the groups at the foot")
            // The application's own style for them: one for every group and
            // every button on a bar, its states included (AppStyles.bars).
            Toggle("In the gallery's own style", isOn: appearance.$barsInOwnStyle).kind(.switch)
                .accessibilityIdentifier("appearance.barsInOwnStyle")
                .onToggled { owns in application.styles = AppStyles.sheet(barsInOwnStyle: owns) }
            #endif

            // A look for each theme: the gallery wears the one of the theme in
            // force, and changes with it. Side by side where there is room,
            // one under the other on a phone.
            if device.info.formFactor == .phone {
                LookColumn(title: "Light", dark: false, appearance: appearance)
                LookColumn(title: "Dark", dark: true, appearance: appearance)
            } else {
                Grid {
                    LookColumn(title: "Light", dark: false, appearance: appearance)
                        .gridColumn(0)
                    LookColumn(title: "Dark", dark: true, appearance: appearance)
                        .gridColumn(1)
                }
                .columns(.fill, .fill)
                .columnSpacing(16)
            }
        }
        .spacing(10)
        #if WEB
        .toolbar(.bottom) {
            Text("The bar at the foot")
            Button("Light") { application.theme = .light }
            Button("Dark") { application.theme = .dark }
        }
        #endif
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Each theme has a look of its own: the gallery wears the one of the "
                + "theme in force, and turns to the other when the system's theme turns, "
                + "or the one the application holds. \"The gallery's own\" keeps no look: it is "
                + "the one this version of the gallery draws on this platform, at every start. "
                + "\"The platform's own\" leaves a choice "
                + "unwritten: each platform draws its own, in the user's accent, material "
                + "and theme. A color, or the gradient the bars offer, paints the bars alone; "
                + "what the window shows behind the pages is its background. The sidebar stands on one material beside "
                + "the page and on another as it slides over it - a phone's drawer.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Clear lets the desktop through the window sharp, a blur blurred - "
                + "where the platform can show it. The theme is the whole application's.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("\"The system's accent\" is the one the user chose, as `app.info.accentColor` "
                + "reports it - a change in the system's settings repaints the gallery.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("An accent of the application's own draws the controls where the user chooses none for the "
                + "system - the Web, the iPhone and the iPad, GNOME before 47; elsewhere the user's stands. "
                + "The bars' items - on glass, plain or rounded - are the Web's own to draw.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`Color.text` is the color the platform writes words in, in the theme in force: a button "
                + "wearing it reads as the platform's own words, where it would otherwise wear the tint.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}

// listing: AppearanceSample
/// One theme's look: its bars, and what its window, its sidebar and its
/// sidebar over the page are made of - each field a state the scene keeps,
/// written by its picker, which makes the look the user's own.
private struct LookColumn: View {
    let title: String
    let dark: Bool
    let appearance: SessionAppearance

    var body: some View {
        let (appearance, dark) = (self.appearance, self.dark)
        let name = title.lowercased()
        let composed = dark ? appearance.$darkComposed : appearance.$lightComposed

        return VStack {
            SectionTitle(title)

            // Back to the look this gallery draws on this platform, whatever
            // it was when the user composed another.
            Button("The gallery's own") { appearance.wearOwnLook(dark: dark) }
                .accessibilityIdentifier("appearance.\(name).own")
                .isEnabled(composed.wrappedValue)

            SurfacePickers(
                title: "The bars", label: "Bars", theme: name, part: .bar, composed: composed,
                material: dark ? appearance.$darkBarsMaterial : appearance.$lightBarsMaterial,
                color: dark ? appearance.$darkBarsColor : appearance.$lightBarsColor,
                blur: dark ? appearance.$darkBarsBlur : appearance.$lightBarsBlur)
            SurfacePickers(
                title: "The window", label: "Window", theme: name, part: .window, composed: composed,
                material: dark ? appearance.$darkWindowMaterial : appearance.$lightWindowMaterial,
                color: dark ? appearance.$darkWindowColor : appearance.$lightWindowColor,
                blur: dark ? appearance.$darkWindowBlur : appearance.$lightWindowBlur)
            SurfacePickers(
                title: "The sidebar", label: "Sidebar", theme: name, part: .sidebar, composed: composed,
                material: dark ? appearance.$darkSidebarMaterial : appearance.$lightSidebarMaterial,
                color: dark ? appearance.$darkSidebarColor : appearance.$lightSidebarColor,
                blur: dark ? appearance.$darkSidebarBlur : appearance.$lightSidebarBlur)
            SurfacePickers(
                title: "The sidebar over the page", label: "Overlay", theme: name, part: .sidebarOverlay,
                composed: composed,
                material: dark ? appearance.$darkSidebarOverlayMaterial : appearance.$lightSidebarOverlayMaterial,
                color: dark ? appearance.$darkSidebarOverlayColor : appearance.$lightSidebarOverlayColor,
                blur: dark ? appearance.$darkSidebarOverlayBlur : appearance.$lightSidebarOverlayBlur)
        }
        .spacing(10)
    }
}

/// One surface's choices: what it is made of, in which color, and how thick
/// a blur - each a state of its own; a choice makes the theme's look the
/// user's composition.
private struct SurfacePickers: View {
    let title: String
    let label: String
    let theme: String
    let part: GallerySurface
    let composed: Binding<Bool>
    let material: Binding<SurfaceMaterial>
    let color: Binding<AccentChoice>
    let blur: Binding<Int>

    var body: some View {
        let composed = self.composed
        let made = material.wrappedValue
        let blurs = ["Ultra thin", "Thin", "Regular", "Thick", "Ultra thick"]
        let id = "appearance.\(theme).\(label.lowercased())"

        return VStack {
            Text(title)
                .font(.size(12))
                .textColor(Palette.subtle)
            Picker(SurfaceMaterial.offered(on: part), selection: material) {
                $0.name
            }
                .accessibilityIdentifier(id)
                .accessibilityLabel("\(label), \(theme)")
                .onSelectionChanged { composed.wrappedValue = true }
            Picker(AccentChoice.allCases, selection: color) {
                $0.name
            }
                .accessibilityIdentifier("\(id)Color")
                .accessibilityLabel("\(label)'s color, \(theme)")
                .isEnabled(made.showsColor)
                .onSelectionChanged { composed.wrappedValue = true }
            Picker(Array(SurfaceLook.blurs.indices), selection: blur) { blurs[$0] }
                .accessibilityIdentifier("\(id)Blur")
                .accessibilityLabel("\(label)'s blur, \(theme)")
                .isEnabled(made.showsBlur)
                .onSelectionChanged { composed.wrappedValue = true }
        }
        .spacing(10)
    }
}
// listing: end
