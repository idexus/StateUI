import StateUI

struct TextSample: SampleContent, ExampleContent {
    static let id = "text"
    static let title = "Text"
    static let summary = "Read-only native text with StateUI typography and alignment."

    // listing: TextSample
    @State private var box = HorizontalAlignment.end
    @State private var across = TextAlignment.start
    @State private var down = VerticalTextAlignment.center
    @State private var rightToLeft = false

    static let boxPlaces: [HorizontalAlignment] = [.start, .center, .end]
    static let acrossPlaces: [TextAlignment] = [.start, .center, .end]
    static let downPlaces: [VerticalTextAlignment] = [.top, .center, .bottom]

    var body: some View {
        VStack {
            Text("Plain")
                .font(.size(16))

            Text("Bold")
                .font(.size(16).weight(.bold))

            Text("Italic, and colored")
                .font(.size(16).attributes(.italic))
                .textColor(Palette.accent)

            Text("Underlined and struck through")
                .font(.size(16))
                .textDecorations([.underline, .strikethrough])

            Text("Centered, with room around it")
                .font(.size(16))
                .textAlignment(horizontal: .center)
                .padding(8)

            Text("A long line that has nowhere left to go, so it is cut short with an ellipsis")
                .font(.size(16))
                .lineBreak(.tailTruncation)
                .maximumLines(1)

            Text("Held to two lines, words that wrap end the second with an ellipsis where they go on past it")
                .font(.size(16))
                .maximumLines(2)
                .width(260)
                .alignment(horizontal: .start)

            Text("Letters spaced out")
                .font(.size(16))
                .letterSpacing(3)

            // The height of a line as a MULTIPLE of the font's own: the same
            // two lines packed tight, then opened out.
            HStack {
                Text("Two lines,\nlineHeight 0.8")
                    .font(.size(16))
                    .lineHeight(0.8)

                Text("Two lines,\nlineHeight 2")
                    .font(.size(16))
                    .lineHeight(2)
            }
            .spacing(16)

            // One string in mixed case, drawn twice. The case is the DRAWING;
            // the text stays as it was written.
            Text("One string, drawn in Two Ways")
                .font(.size(16))
                .textCase(.uppercase)

            Text("One string, drawn in Two Ways")
                .font(.size(16))
                .textCase(.lowercase)

            // Text follows the system's text-size setting unless a label says
            // it does not.
            Text("Grows with the system text size")
                .font(.size(16))

            Text("Stays at 16 whatever the system says")
                .font(.size(16))
                .isFontAutoScalingEnabled(false)

            SectionTitle("Where the letters sit")

            // The row places the box; the box places its letters. Moving one
            // leaves the other where it was.
            VStack {
                Text("Draft")
                    .font(.size(16))
                    .background(Palette.accent.opacity(0.15))
                    .width(200)
                    .height(80)
                    .alignment(horizontal: $box)
                    .textAlignment(horizontal: $across, vertical: $down)
            }
            .layoutDirection(rightToLeft ? .rightToLeft : .inherited)

            HStack {
                Text("Box")
                    .width(64)
                Picker(Self.boxPlaces, selection: $box) { "\($0)".titled }
                    .accessibilityLabel("Box")
                    .kind(.segmented)
            }
            .spacing(8)

            HStack {
                Text("Across")
                    .width(64)
                Picker(Self.acrossPlaces, selection: $across) { "\($0)".titled }
                    .accessibilityLabel("Letters across")
                    .kind(.segmented)
            }
            .spacing(8)

            HStack {
                Text("Down")
                    .width(64)
                Picker(Self.downPlaces, selection: $down) { "\($0)".titled }
                    .accessibilityLabel("Letters down")
                    .kind(.segmented)
            }
            .spacing(8)

            SwitchRow("Right to left", $rightToLeft)
        }
        .spacing(10)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The uppercase and the lowercase line are written the same way, in mixed "
                + "case: the transform changes the DRAWING and leaves the text alone.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The last two are both 16 until the system's text-size setting moves - "
                + "iOS ▸ Settings ▸ Display & Brightness ▸ Text Size, Android ▸ Settings ▸ "
                + "Display ▸ Font size, Windows ▸ Settings ▸ Accessibility ▸ Text size, "
                + "GNOME ▸ Settings ▸ Accessibility ▸ Large Text, or the browser's font size. "
                + "Then the first grows with it and the second stays where it is; a Mac "
                + "offers no such setting, so there the two never differ.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Formatting is expressed by StateUI properties and TextSpan runs; "
                + "the native host remains responsible for shaping and drawing glyphs.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(10)
    }
}
