import StateUI

/// Stack direction, wrapping and the space between lines.
struct StackLayoutSample: SampleContent, ExampleContent {
    // listing: StackLayoutSample
    @State private var spaced = true
    @State private var asksAGap = true
    @State private var onBaseline = true
    @State private var wraps = true
    @State private var vertical = false
    @State private var widerLines = false

    /// Where a line shorter than the available space stands along the stack.
    @State private var lines = TextAlignment.start

    /// The folder last opened from either side of the separator.
    @State private var opened = "nothing"
    static let tags = [
        "One", "Two", "Three", "Four", "Five", "Six", "Seven",
    ]
    // listing: end

    static let id = "stackLayout"
    static let title = "Stack layouts"
    static let summary = "Children top to bottom or left to right, with room and lines between them."

    // listing: StackLayoutSample
    var body: some View {
        VStack {
            SectionTitle("Vertical")

            VStack {
                StackCell(text: "One")
                StackCell(text: "Two")
                StackCell(text: "Three")
            }
            .spacing(8)

            SectionTitle("Horizontal")

            HStack {
                StackCell(text: "One")
                StackCell(text: "Two")
                StackCell(text: "Three")
            }
            .spacing(8)

            SectionTitle("Alignment")

            // Where a child sits in the room its stack gives it.
            VStack {
                StackCell(text: "start")
                    .alignment(horizontal: .start)

                StackCell(text: "center")
                    .alignment(horizontal: .center)

                StackCell(text: "end")
                    .alignment(horizontal: .end)

                StackCell(text: "fill")
                    .alignment(horizontal: .fill)
            }
            .spacing(8)

            SectionTitle("First baseline")

            // A label and a value of other sizes reading as one line: each
            // rests its first line of words on the row's baseline.
            HStack {
                Text("Total")
                    .font(.size(13))
                    .alignment(vertical: onBaseline ? .firstBaseline : .center)
                Text("€120")
                    .font(.size(34).weight(.bold))
                    .alignment(vertical: onBaseline ? .firstBaseline : .center)
            }
            .spacing(8)

            Toggle("On one baseline", isOn: $onBaseline).kind(.switch)
                .accessibilityIdentifier("stackLayout.baseline")

            SectionTitle("Spacer")

            // A spacer takes the room the other children leave.
            HStack {
                StackCell(text: "Draft")
                if spaced { Spacer() }
                StackCell(text: "Send")
            }
            .spacing(8)

            Toggle("Spacer", isOn: $spaced).kind(.switch)
                .accessibilityIdentifier("stackLayout.spaced")

            // A row only as long as its children: a spacer asking a width
            // keeps that gap, and gives it back first where room runs short.
            HStack {
                StackCell(text: "Draft")
                Spacer().preferredWidth(asksAGap ? 48 : 0)
                StackCell(text: "Send")
            }
            .spacing(8)
            .alignment(horizontal: .start)

            Toggle("Ask 48 wide", isOn: $asksAGap).kind(.switch)
                .accessibilityIdentifier("stackLayout.asksAGap")

            SectionTitle("Short of room")

            // A row short of room takes it from its words: the button stays
            // whole, and the title wraps to what is left - or, kept to one
            // line, ends where the room does.
            HStack {
                Text("A title longer than the row has room for beside its button")
                Button("Open") {}
            }
            .spacing(8)

            HStack {
                Text("A title longer than the row has room for beside its button")
                    .maximumLines(1)
                Button("Open") {}
            }
            .spacing(8)

            SectionTitle("Direction and wrapping")

            wrappedCells
                .width(220)
                .height(160)
                .clipsContent(true)

            Toggle("Vertical", isOn: $vertical).kind(.switch)
                .accessibilityIdentifier("stackLayout.vertical")

            Toggle("Wraps", isOn: $wraps).kind(.switch)
                .accessibilityIdentifier("stackLayout.wraps")

            Toggle("Extra space between lines", isOn: $widerLines).kind(.switch)
                .accessibilityIdentifier("stackLayout.widerLines")

            // Where a shorter row or column stands along its axis.
            Picker([TextAlignment.start, .center, .end], selection: $lines) { "\($0)".titled }
                .accessibilityLabel("Lines")
                .kind(.segmented)

            SectionTitle("Separator")

            // The platform's own line, across its stack: what stands on
            // either side of it acts as it would without it.
            VStack {
                Button("Inbox") { opened = "Inbox" }
                    .accessibilityIdentifier("stackLayout.inbox")
                Separator()
                Button("Archive") { opened = "Archive" }
                    .accessibilityIdentifier("stackLayout.archive")
            }
            .spacing(8)

            Text("Opened \(opened)")
                .accessibilityIdentifier("stackLayout.opened")
                .font(.size(13))
                .textColor(Palette.subtle)

            HStack {
                Text("Bold")
                    .font(.weight(.bold))
                Separator()
                Text("Italic")
                    .font(.attributes(.italic))
            }
            .spacing(8)
        }
        .spacing(12)
    }

    private var wrappedCells: Stack {
        // Changing the axis moves the same seven cells. Without a separate
        // line spacing, the gap is 8 both along and between lines.
        let stack = Stack(vertical ? .vertical : .horizontal) {
            ForEach(Self.tags) { tag in
                StackCell(text: tag).width(64).height(32)
            }
        }
        .wraps(wraps)
        .lineAlignment(lines)
        .spacing(8)

        return widerLines ? stack.lineSpacing(16) : stack
    }
    // listing: end

    var notes: (any View)? {
        Text("`.alignment(horizontal:)` places a child across the room its stack gives it; `.firstBaseline` rests "
            + "words of other sizes on one line. A `Spacer` takes the room its siblings leave and keeps the length it "
            + "asks while there is room; a row short of room takes it from its spacers, then its words. A wrapping stack fills rows or columns according to its axis. Each line stands where "
            + "`.lineAlignment` says; a `Separator` draws the platform's line across its stack, "
            + "between Inbox and Archive, which both open.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

// listing: StackLayoutSample
/// One block of color with a word in it, so an arrangement is visible.
private struct StackCell: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.size(13))
            .textColor(.white)
            .background(Palette.accent)
            // A cell is 64 wide: its words keep 48 of it, room for the longest of them.
            .padding(horizontal: 8, vertical: 8)
            .textAlignment(horizontal: .center)
    }
}
// listing: end
