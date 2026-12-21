import StateUI

/// Content built from the space it was given, and frames reported on request.
struct GeometryReaderSample: SampleContent, ExampleContent {
    // listing: GeometryReaderSample
    @State private var slot = Rect(x: 0, y: 0, width: 0, height: 0)
    @State private var window = Rect(x: 0, y: 0, width: 0, height: 0)
    @State private var safe = Rect(x: 0, y: 0, width: 0, height: 0)

    @State private var width = 220.0

    // The rectangle read by its key into a state: the first, or the second
    // while the switch says so. A state named is handed it as it is named.
    @State private var first = Rect(x: 0, y: 0, width: 0, height: 0)
    @State private var second = Rect(x: 0, y: 0, width: 0, height: 0)
    @State private var readsSecond = false

    // One number of the frame, read by a key of its own into words no body
    // reads: the panel's width alone.
    @State private var widthWords = "its width alone · -"
    // listing: end

    static let id = "geometryReader"
    static let title = "Measuring a frame"
    static let summary = "GeometryReader builds from its measured frame; `.onFrameChanged` reports any view's."

    var examples: [Example] {
        [Example(self), Example(FrameStages())]
    }

    // listing: GeometryReaderSample
    var body: some View {
        VStack {
            // No measurement is read in these braces: the lines below are
            // handed the states by `$`, so a frame report builds the reader
            // alone and this count stands still.
            DebugInfoLabel()

            // THE PARENT, DRAWN in a gentle tint, because `slot` below is
            // measured against THIS box and the numbers say nothing until
            // there is something on the screen for them to be relative to.
            // It fills the page's width, so narrowing the panel moves its x
            // in towards the middle.
            VStack {
                Text("the parent")
                    .font(.size(11))
                    .textColor(Palette.brand)

                // The reader's content is built FROM the measurement, which
                // is the reader's own @State - each fact its own, so these
                // words, reading the size alone, stand still as a scroll
                // moves the reader. The three handlers write the page's
                // states instead, and the three lines below are handed them
                // - so a settled frame builds the reader alone.
                GeometryReader { geometry in
                    Text("\(Int(geometry.size.width)) × \(Int(geometry.size.height))")
                        .font(.size(22).weight(.bold))
                        .textColor(Palette.onAccent)
                        .alignment(horizontal: .center, vertical: .center)
                }
                // Driven: the host carries the width, and no render
                // describes it.
                .width($width)
                .height(120)
                .background(Palette.accent)
                .alignment(horizontal: .center)
                // Reporting is a modifier on ANY view - one handler per
                // space. Nothing is measured unless something asks: a view
                // with no handler and no reading of its frame is not even
                // subscribed.
                .onFrameChanged { slot = $0 }
                .onFrameChanged(in: .global) { window = $0 }
                .onFrameChanged(in: .safeArea) { safe = $0 }
                // Read by its key into a state, with no handler; the text
                // below is handed the state, so a new size builds nothing.
                .samples(\.layoutFrame, into: readsSecond ? $second : $first)
                // ONE NUMBER OF THE FRAME is a key of its own, delivered as
                // that number changes - a panel moved aside says nothing.
                .samples(\.layoutFrame.width) { width in
                    let next = "its width alone · \(Int(width.rounded()))"
                    if widthWords != next { widthWords = next }
                }
            }
            .spacing(8)
            .padding(16)
            .background(Palette.selected)

            Slider($width)
                .accessibilityIdentifier("frameReader.width")
                .accessibilityLabel("Width")
                .minimum(140)
                .maximum(340)

            Toggle("Read the rectangle into the second state", isOn: $readsSecond).kind(.switch)
                .accessibilityIdentifier("frameReader.second")

            Text(.multi($first, $second).convert { first, second in
                "first · \(Int(first.width)) × \(Int(first.height))     second · \(Int(second.width)) × \(Int(second.height))"
            })
                .font(.size(13))
                .textAlignment(horizontal: .center)

            Text($widthWords)
                .font(.size(13))
                .textAlignment(horizontal: .center)

            // Where the panel sits, in three spaces. The first is against the
            // tinted box above, which is why that box is drawn at all.
            Text($slot.convert { "in its parent · \(Int($0.x)), \(Int($0.y))" })
                .font(.size(13))
                .textColor(Palette.brand)
                .textAlignment(horizontal: .center)

            Text($window.convert { "in the window · \(Int($0.x)), \(Int($0.y))" })
                .font(.size(13))
                .textAlignment(horizontal: .center)

            Text($safe.convert { "in the safe area · \(Int($0.x)), \(Int($0.y))" })
                .font(.size(13))
                .textAlignment(horizontal: .center)

            // A plain write: the host carries the panel's width and the
            // slider's thumb off the same state, together, and the frame
            // reports say where the panel actually got to.
            Button("Animate the width") { width = width < 240 ? 340 : 140 }
                .alignment(horizontal: .center)
        }
        .spacing(12)
        // HOW THE WIDTH TRAVELS IS SAID ONCE, FOR THE BINDING - not by the
        // panel and not by the slider, which only show it.
        .motionLaw(.eased(.milliseconds(500)), for: $width)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The tinted box is the parent, drawn because the first reading is measured "
                + "against it: `in its parent` is where the panel sits inside that box. "
                + "Narrowing the panel moves its x in towards the middle, while the window "
                + "and safe-area readings move by the same amount from wherever the page is.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A frame costs nothing until something asks for it: an `.onFrameChanged` "
                + "handler, or a reading of `\\.layoutFrame` or `\\.presentationFrame` - a "
                + "view with none of them is not even subscribed. A report comes when the frame "
                + "settles somewhere new, so dragging the slider re-lays the panel out and "
                + "the button reports every step of its way.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The panel's width and the slider's thumb are one driven state - "
                + "`.width($width)` and `Slider($width)` - so dragging the thumb "
                + "resizes the panel without the page being described for it, and the "
                + "button writes that same state: both go together, under the motion "
                + "`.motionLaw(_:for: $width)` declares for it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A state named by `.samples(\\.layoutFrame, into:)` is handed the rectangle as it is named: "
                + "turn the switch while nothing moves, and the second state says the panel's size at once.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("One number of a frame is a key of its own: `.samples(\\.layoutFrame.width)` writes the last "
                + "line as the width changes, and builds nothing.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The width costs no build - a driven state describes nothing by itself - "
                + "and the measurement costs one: the reader builds its content from the frame "
                + "it was given. The handlers beside it write the page's own states, which the "
                + "lines under the panel are handed by `$` - `$slot.convert { … }` - so the page "
                + "reads none of them, and the count at the top stands still.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}

/// A view's two rectangles: where its layout puts it, and the rectangle
/// around what is drawn of it.
struct FrameStages: ExampleContent {
    // listing: FrameStages
    @State private var placed = Rect(x: 0, y: 0, width: 0, height: 0)
    @State private var drawn = Rect(x: 0, y: 0, width: 0, height: 0)

    @State private var larger = false
    @State private var far = false

    // THE SAME VIEW, ASKED ONCE through its handle: both rectangles, and how
    // it is drawn at that moment.
    @State private var card = Control<Rectangle>()
    @State private var asked = "asked · -"

    var body: some View {
        VStack {
            VStack {
                Rectangle()
                    .fill(Palette.accent)
                    .cornerRadius(8)
                    .width(80)
                    .height(48)
                    // A TRANSFORM: it moves what is drawn, never the layout.
                    .scale(larger ? 1.4 : 1)
                    // THE LAYOUT'S OWN: the stack carries the card across.
                    .alignment(horizontal: far ? .end : .start)
                    // ONE VIEW, TWO RECTANGLES, a state each: where its layout
                    // puts it, and the rectangle around what is drawn of it.
                    .samples(\.layoutFrame, into: $placed)
                    .samples(\.presentationFrame, into: $drawn)
                    .control(card)
                    .accessibilityIdentifier("stages.card")
            }
            // Slow enough to read the numbers on the way.
            .motionLaw(.eased(.milliseconds(1200)))
            .padding(24)
            .background(Palette.selected)

            SwitchRow("Larger", $larger)
            SwitchRow("At the far end", $far)

            Text($placed.convert { "layout · \(Self.words($0))" })
                .accessibilityIdentifier("stages.layout")
                .font(.size(13))
                .textAlignment(horizontal: .center)

            Text($drawn.convert { "drawn · \(Self.words($0))" })
                .accessibilityIdentifier("stages.drawn")
                .font(.size(13))
                .textColor(Palette.brand)
                .textAlignment(horizontal: .center)

            // ONE READING, where the two above follow: pressed while the
            // card moves, it says where the movement has got it to.
            Button("Ask once", policy: .ignoreWhileRunning, action: askOnce)
                .accessibilityIdentifier("stages.ask")

            Text($asked)
                .accessibilityIdentifier("stages.asked")
                .font(.size(13))
                .textAlignment(horizontal: .center)
        }
        .spacing(12)
    }

    private func askOnce() async throws {
        let sample = try await card.presentationSample()
        asked = "asked · \(Self.words(sample.presentationFrame)) at \(Int((sample.scaleX * 100).rounded()))%"
    }

    /// A rectangle in whole points: its corner, then its size.
    static func words(_ rect: Rect) -> String {
        "\(Int(rect.x.rounded())), \(Int(rect.y.rounded())) · \(Int(rect.width.rounded())) × \(Int(rect.height.rounded()))"
    }
    // listing: end

    var notes: (any View)? {
        Text("Turn Larger on: the card grows and `drawn` grows with it, while `layout` stands. Turn At the far "
            + "end on: `layout` says the far end at once, and `drawn` counts the way there. Ask once reads "
            + "the card through its handle, at the moment it is pressed.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
