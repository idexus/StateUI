import StateUI

/// Two buttons standing for their picture alone, each drawn once per theme, and one whose picture stands beside its
/// words.
struct IconButtonSample: SampleContent, ExampleContent {
    // listing: IconButtonSample
    @State private var taps = 0
    @State private var pressed = false
    @State private var side = IconSide.start
    @State private var gap = 8.0
    @State private var wide = false
    @State private var words = true
    @State private var toolSize = 14.0

    static let sides: [IconSide] = [.start, .top, .end, .bottom]
    // listing: end

    static let id = "iconButton"
    static let title = "Icon button"
    static let summary = "A button that is a picture, and one whose picture stands beside its words."

    // listing: IconButtonSample
    var body: some View {
        VStack {
            // The count is read here, so a press builds this closure again.
            DebugInfoLabel()

            HStack {
                // Its words name it to a screen reader; the picture stands alone.
                Button("Media")
                    .icon(ImageSource(light: "nav_media.png", dark: "nav_media_dark.png"))
                    .showsText(false)
                    .style(.iconButton)
                    .contentMode(.fit)
                    .width(64)
                    .height(64)
                    .padding(12)
                    .stroke(Palette.outline)
                    .lineWidth(1)
                    .shape(.roundedRectangle(12))
                    .onClicked { taps += 1 }
                    .onPressed { pressed = true }
                    .onReleased { pressed = false }

                Button("Layout")
                    .icon(ImageSource(light: "nav_layout.png", dark: "nav_layout_dark.png"))
                    .showsText(false)
                    .style(.iconButton)
                    .contentMode(.fit)
                    .width(64)
                    .height(64)
                    .padding(12)
                    .background(Palette.accent)
                    .shape(.roundedRectangle(32))
                    .onClicked { taps += 1 }
            }
            .spacing(12)
            .horizontalAlignment(.center)

            Text(pressed ? "Held down" : "Tapped \(taps) time\(taps == 1 ? "" : "s")")
                .fontSize(14)
                .horizontalAlignment(.center)

            // Words and a picture: the picture on the side chosen, the gap
            // between them as the slider says - together, however wide.
            Button("Media")
                .icon(ImageSource(light: "nav_media.png", dark: "nav_media_dark.png"))
                .showsText($words)
                .iconSide(side)
                .iconSpacing(gap)
                .horizontalAlignment(wide ? .fill : .center)
                .onClicked { taps += 1 }

            Picker(Self.sides, selection: $side) { "\($0)".titled }
                .placeholder("Picture")
                .horizontalAlignment(.center)

            Slider($gap)
                .minimum(0)
                .maximum(24)

            SwitchRow("Full width", $wide)
            SwitchRow("Its words", $words)

            // Tools of the platform's glyphs, each in the square the slider says, on every platform alike.
            HStack {
                Button("Save").icon(.platform(.download)).showsText(false).iconSize(toolSize).onClicked { taps += 1 }
                Button("Add").icon(.platform(.add)).showsText(false).iconSize(toolSize).onClicked { taps += 1 }
                Button("Info").icon(.platform(.info)).showsText(false).iconSize(toolSize).onClicked { taps += 1 }
            }
            .spacing(8)
            .horizontalAlignment(.center)

            Slider($toolSize)
                .minimum(10)
                .maximum(32)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("A button standing for its picture keeps its words: `.showsText(false)` leaves "
                + "them out of sight, and they still name it to a screen reader. Its picture can "
                + "be drawn once per theme, like any other, which is what these two are.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("It is a button, not an `Image` that hears taps: a tapped image is pressed as a "
                + "button is, lighting its `.pressed` state, but it has no button's look, outline "
                + "or shape.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("The row of tools writes `.iconSize`: each glyph stands in a square that many points "
                + "across on every platform, whatever room its button is given.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
