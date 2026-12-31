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
    @State private var shown = TextAndIconShown.textAndIcon
    @State private var toolSize = 14.0

    static let sides: [IconSide] = [.start, .top, .end, .bottom]
    static let showings: [TextAndIconShown] = [.textAndIcon, .textOnly, .iconOnly]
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
                Button {
                    taps += 1
                } label: {
                    Label("Media", icon: "nav_media.png")
                }
                .shows(.iconOnly)
                .style(.iconButton)
                .contentMode(.fit)
                .width(64)
                .height(64)
                .padding(12)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(12))
                .onPressed { pressed = true }
                .onReleased { pressed = false }

                Button {
                    taps += 1
                } label: {
                    Label("Layout", icon: "nav_layout.png")
                }
                .shows(.iconOnly)
                .style(.iconButton)
                .contentMode(.fit)
                .width(64)
                .height(64)
                .padding(12)
                .background(Palette.accentWash)
                .shape(.roundedRectangle(32))
            }
            .spacing(12)
            .alignment(horizontal: .center)

            Text(pressed ? "Held down" : "Tapped \(taps) time\(taps == 1 ? "" : "s")")
                .font(.size(14))
                .alignment(horizontal: .center)

            // Words and a picture: the picture on the side chosen, the gap
            // between them as the slider says - together, however wide; a
            // capsule however tall its picture makes it.
            Button {
                taps += 1
            } label: {
                Label("Media", icon: .play).iconSize(34).iconSide(side).iconSpacing(gap)
            }
            .shape(.capsule)
            .shows($shown)
            .alignment(horizontal: wide ? .fill : .center)

            Picker(Self.sides, selection: $side) { "\($0)".titled }
                .placeholder("Picture")
                .alignment(horizontal: .center)

            Slider($gap)
                .minimum(0)
                .maximum(24)

            Picker(Self.showings, selection: $shown) { "\($0)".titled }
                .placeholder("Shows")
                .alignment(horizontal: .center)

            SwitchRow("Full width", $wide)

            // Tools of the platform's glyphs, each in the square the slider says, on every platform alike.
            HStack {
                Button {
                    taps += 1
                } label: {
                    Label("Save", icon: .download).iconSize(toolSize)
                }
                .shows(.iconOnly)
                Button {
                    taps += 1
                } label: {
                    Label("Add", icon: .add).iconSize(toolSize)
                }
                .shows(.iconOnly)
                Button {
                    taps += 1
                } label: {
                    Label("Info", icon: .info).iconSize(toolSize)
                }
                .shows(.iconOnly)
            }
            .spacing(8)
            .alignment(horizontal: .center)

            Slider($toolSize)
                .minimum(10)
                .maximum(32)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("A button standing for its picture keeps its words: `.shows(.iconOnly)` leaves "
                + "them out of sight, and they still name it to a screen reader. Its picture can "
                + "be drawn once per theme, like any other, which is what these two are.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("It is a button, not an `Image` that hears taps: a tapped image is pressed as a "
                + "button is, lighting its `.pressed` state, but it has no button's look, outline "
                + "or shape.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The row of tools writes `.iconSize`: each glyph stands in a square that many points "
                + "across on every platform, whatever room its button is given.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}
