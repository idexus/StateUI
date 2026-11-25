import StateUI

// listing: RestStrips
/// A strip of tiles a fixed distance apart - the shape both strips of the rest
/// example are cut from. A tile is 140 wide with 20 between them, so one
/// starts every 160, which is the interval the first strip is brought to rest on.
@MainActor
private func tileStrip() -> ScrollView {
    ScrollView {
        HStack {
            ForEach(1...40) { tile in
                Text("Tile \(tile)")
                    .fontSize(13)
                    .horizontalTextAlignment(.center)
                    .verticalAlignment(.center)
                    .width(140)
                    .height(100)
                    .background(Palette.well)
            }
        }
        .spacing(20)
    }
    .axes(.horizontal)
    .horizontalScrollIndicator(.never)
}
// listing: end

// listing: OffsetStrips
/// Forty numbered lines - the same strip in all three columns below, so the
/// only difference on the screen is what the offset costs.
@MainActor
private func numberedLines() -> ScrollView {
    ScrollView {
        VStack {
            ForEach(1...40) { line in
                Text("Line \(line)")
                    .fontSize(14)
                    .padding(horizontal: 8, vertical: 6)
            }
        }
    }
}
// listing: end

// listing: OffsetStrips
/// The heading over one column.
///
/// - Parameter text: what this column is.
/// - Returns: the words, styled.
@MainActor
private func columnTitle(_ text: String) -> Text {
    Text(text)
        .fontSize(12)
        .fontWeight(.bold)
        .textColor(Palette.subtle)
        .horizontalTextAlignment(.center)
}
// listing: end

// listing: OffsetStrips
/// The spelling that makes a column what it is, under its reading.
///
/// - Parameter text: the line of code this column is about.
/// - Returns: the words, in the code face.
@MainActor
private func spelling(_ text: String) -> Text {
    Text(text)
        .fontSize(11)
        .fontFamily("Menlo")
        .textColor(Palette.subtle)
        .horizontalTextAlignment(.center)
}
// listing: end

// listing: OffsetStrips
/// THE OFFSET DESCRIBED: the reading is a get in these braces, so this view is
/// the reader and is built again on every report the strip makes.
private struct DescribedOffset: View {
    /// Where the strip is - the state declared beside the buttons that move
    /// all three strips, handed down: the scroller gets it, and the label
    /// below reads it.
    @Binding var offset: Point

    /// The aim on this column's strip, which the buttons scroll it through.
    let strip: Aim<ScrollView>

    var body: some View {
        Grid {
            columnTitle("DESCRIBED")

            numberedLines()
                .scrollOffset($offset)
                .aim(strip)
                .gridRow(1)

            // THE GET. Reading where the scroller stands here is what makes
            // this Grid its reader, and a render is what every single report
            // then costs.
            Text("\(Int(($offset.journey.sample?.value ?? offset).y)) down")
                .fontSize(14)
                .horizontalTextAlignment(.center)
                .gridRow(2)

            DebugInfoLabel()
                .horizontalAlignment(.center)
                .horizontalTextAlignment(.center)
                .gridRow(3)

            spelling("a get in these braces")
                .gridRow(4)
        }
        .rows(.automatic, .fill, .automatic, .automatic, .automatic)
        .rowSpacing(6)
    }
}
// listing: end

// listing: OffsetStrips
/// THE SAME GET, OFF A SAMPLE: the scroller writes a state of its own, as the
/// column before does, and this column shows a READING of it taken at most ten
/// times a second - so the number is as right whenever it is read, and the
/// count climbs no faster than that.
private struct PacedOffset: View {
    /// Handed to the scroller, as the column before.
    @Binding var offset: Point

    /// The aim on this column's strip.
    let strip: Aim<ScrollView>

    /// Where the value had got to when the reading was taken. An ordinary
    /// state, so the get below is a get like any other.
    let shown: Point

    var body: some View {
        Grid {
            columnTitle("ON A CADENCE")

            numberedLines()
                .scrollOffset($offset)
                .aim(strip)
                .gridRow(1)

            // The same get as the column before, over the SAMPLE rather than
            // over the scroller's own state. The number is right the moment
            // the reading was taken; what the window holds back is how often
            // one is taken.
            Text("\(Int(shown.y)) down")
                .fontSize(14)
                .horizontalTextAlignment(.center)
                .gridRow(2)

            DebugInfoLabel()
                .horizontalAlignment(.center)
                .horizontalTextAlignment(.center)
                .gridRow(3)

            spelling(".samples($offset.journey, into: $shown, .every(.milliseconds(100)))")
                .gridRow(4)
        }
        .rows(.automatic, .fill, .automatic, .automatic, .automatic)
        .rowSpacing(6)
    }
}
// listing: end

// listing: OffsetStrips
/// THE OFFSET THROUGH A CHANNEL: nothing here reads it. The words are written
/// by an engine following the offset's journey on the host's own frames, so the
/// number keeps up with the finger and this view is never built again.
private struct DrivenOffset: View {
    /// Handed to the scroller and, as its journey, to the engine; read by nobody.
    @Binding var offset: Point

    /// The aim on this column's strip.
    let strip: Aim<ScrollView>

    /// The words the engine writes and the host shows.
    @State private var down = "0 down"

    var body: some View {
        Grid {
            columnTitle("A CHANNEL")

            numberedLines()
                .scrollOffset($offset)
                .aim(strip)
                .gridRow(1)

            // NO GET. The engine writes a state the host shows, so the reading
            // moves without a view being built - and it reads the sample's
            // `value`, where the offset IS, so it follows a glide frame by
            // frame rather than jumping to where it is going.
            Text($down)
                .fontSize(14)
                .horizontalTextAlignment(.center)
                .gridRow(2)
                .engine(following: $offset.journey) { _ in
                    guard let sample = $offset.journey.sample else { return }
                    down = "\(Int(sample.value.y)) down"
                }

            DebugInfoLabel()
                .horizontalAlignment(.center)
                .horizontalTextAlignment(.center)
                .gridRow(3)

            spelling(".engine(following: $offset.journey) { … }")
                .gridRow(4)
        }
        .rows(.automatic, .fill, .automatic, .automatic, .automatic)
        .rowSpacing(6)
    }
}
// listing: end

/// What an offset costs, three ways over three identical strips - and the
/// write that moves all three.
private struct OffsetStrips: ExampleContent {
    // listing: OffsetStrips
    /// One state per strip, and the three roads the columns are about: a get,
    /// a get on a cadence, and a value nothing reads. THE DECLARATIONS ARE
    /// IDENTICAL - what differs is what each column asks for and how it reads
    /// - and the buttons below write all three.
    @State private var described = Point.zero

    @State private var paced = Point.zero

    /// What the middle column shows: a reading of `paced`, taken at most ten
    /// times a second. An ordinary state, rebuilt from by an ordinary get.
    @State private var pacedShown = Point.zero

    @State private var driven = Point.zero

    /// An aim per strip: what the buttons scroll each one through.
    @Aim(ScrollView.self) private var describedStrip
    @Aim(ScrollView.self) private var pacedStrip
    @Aim(ScrollView.self) private var drivenStrip

    var body: some View {
        Grid {
            // THREE IDENTICAL STRIPS over three states. What differs is where
            // each column's reading comes from, and the count under it is
            // what that costs - drag them and watch.
            Grid {
                DescribedOffset(offset: $described, strip: describedStrip)

                // THE READING IS ASKED FOR WHERE IT IS SHOWN, and it is a
                // reading of where the value HAS GOT TO - which the state
                // itself never says, standing at its destination.
                PacedOffset(offset: $paced, strip: pacedStrip, shown: pacedShown)
                    .samples($paced.journey, into: $pacedShown, .every(.milliseconds(100)))
                    .gridColumn(1)

                DrivenOffset(offset: $driven, strip: drivenStrip)
                    .gridColumn(2)
            }
            .columns(.fill, .fill, .fill)
            .columnSpacing(12)
            .gridRow(0)

            HStack {
                Button("Top")
                    .onClicked(policy: .cancelPrevious) { try await move(to: 0) }

                Button("Line 9")
                    .onClicked(policy: .cancelPrevious) { try await move(to: 240) }
            }
            .spacing(16)
            .horizontalAlignment(.center)
            .gridRow(1)
        }
        .rows(.fill, .automatic)
        .rowSpacing(10)
    }

    /// Scrolls all three strips to the same offset, one after another.
    ///
    /// Each strip is sent through its aim, and the movement's result is
    /// awaited: it answers when the glide has FINISHED, so the three strips
    /// move in turn rather than together - which is what `await` on a
    /// movement's `result()` means, said on the screen.
    ///
    /// - Parameter y: how far down each strip is sent.
    private func move(to y: Double) async throws {
        for strip in [describedStrip, pacedStrip, drivenStrip] {
            try await strip.move(\.scrollOffset, to: Point(x: 0, y: y), .eased(.milliseconds(300))).result()
        }
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Three strips, three states. `.scrollOffset($offset)` hands the state over, "
                + "so the scroller is no reader of it: what the offset costs is decided "
                + "by who reads it, and each column reads it differently.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Described reads the offset in its own braces, so the column is built "
                + "again on every report. On a cadence reads a sample of it - "
                + "`.samples($offset.journey, into: $shown, .every(.milliseconds(100)))` - at most "
                + "ten times a second, so its count climbs no faster. A channel reads nothing: "
                + "`.engine(following: $offset.journey) { … }` writes the words on the host's "
                + "own frames, and the count stays at one.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Hand the value on where it moves with a finger, read it where "
                + "something decides by it, and put a cadence on the read where the "
                + "difference cannot be seen. `A state on a cadence`, under Using state, "
                + "shows the cadence on its own.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("`.scrollOffset($offset)` goes both ways: scrolling writes the state, and a "
                + "write moves the scroller. A strip is also sent through its aim - "
                + "`try await strip.move(\\.scrollOffset, to:).result()` - which moves the state "
                + "bound to it and returns when the glide finishes: that is why Top moves the "
                + "strips one after another. Sent with `.none`, the strip is put there at once.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("A ScrollView holds one view; several children are wrapped in a stack.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}

/// A scroller brought to rest on a tile of its own: the platform's throw stops
/// wherever it stops, and a write to the offset carries the strip on from there.
private struct RestStrips: ExampleContent {
    // listing: RestStrips
    @State private var offset = Point.zero

    @State private var rested = 1

    var body: some View {
        Grid {
            tileStrip()
                .scrollOffset($offset)
                // Once a movement has ended - a drag let go of, a throw that
                // ran out - a write carries the strip on to the tile it is
                // nearest.
                .onScrollStopped {
                    // Where the scroller stands as it stops: its journey's sample.
                    let stands = $offset.journey.sample?.value ?? offset
                    let tile = max((stands.x / 160).rounded(), 0)
                    rested = Int(tile) + 1
                    offset = Point(x: tile * 160, y: 0)
                }
                .gridRow(0)

            Text("at rest on tile \(rested)")
                .fontSize(12)
                .fontFamily("Menlo")
                .textColor(Palette.accent)
                .horizontalTextAlignment(.center)
                .gridRow(1)

            Text("`.onScrollStopped` + a write to `.scrollOffset`")
                .fontSize(11)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
                .gridRow(2)

            // The same strip with nothing said about where it rests, so the
            // difference on screen is the handler and nothing else.
            tileStrip()
                .gridRow(3)

            Text("the platform's own rest")
                .fontSize(11)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
                .gridRow(4)
        }
        .rows(.automatic, .automatic, .automatic, .automatic, .automatic)
        .rowSpacing(10)
        // The bands are as tall as they need to be, so the pair sits in the
        // middle of whatever height the window gave the cell.
        .verticalAlignment(.center)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Drag the first strip and let go: the throw stops where the platform "
                + "stops it, and the strip then glides on to the tile it is nearest. The "
                + "strip under it stays wherever the throw ends.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("`.onScrollStopped` runs once a movement of the user's has ended - "
                + "a drag, a throw, a wheel - and not after the glide it asked for itself. "
                + "That is the moment work no longer shows as a hitch, so it is also where "
                + "a list builds the rows the next swipe needs.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
}

/// The bar down the side, asked for and taken away.
private struct BarStrips: ExampleContent {

    // listing: BarStrips
    var body: some View {
        Grid {
            barCase(.visible, "verticalScrollIndicator(.visible)")
                .gridColumn(0)

            barCase(.never, "verticalScrollIndicator(.never)")
                .gridColumn(1)
        }
        .columns(.fill, .fill)
        .columnSpacing(12)
    }

    /// One scroller with the setting that made it named underneath, so the pair
    /// reads as one difference rather than as two scrollers.
    ///
    /// - Parameter visibility: what this half asks for.
    /// - Parameter caption: the words under it.
    private func barCase(_ visibility: ScrollIndicatorVisibility, _ caption: String) -> Grid {
        Grid {
            ScrollView {
                VStack {
                    ForEach(1...40) { line in
                        Text("Line \(line)")
                            .fontSize(13)
                            .padding(horizontal: 6, vertical: 4)
                    }
                }
            }
            .verticalScrollIndicator(visibility)
            .gridRow(0)

            Text(caption)
                .fontSize(11)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
                .gridRow(1)
        }
        .rows(.fill, .automatic)
        .rowSpacing(6)
    }
    // listing: end

    var notes: (any View)? {
        Text("`.never` takes the bar away and nothing brings it back; `.visible` asks for "
            + "one that stays whether or not a drag is under way. Where the platform draws "
            + "an overlay bar that fades on its own, the two look alike until the scroller "
            + "is dragged.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}

/// A scroller: what reading its offset costs, where it comes to rest, and its
/// bar.
struct ScrollViewSample: SampleContent {
    static let id = "scrollView"
    static let title = "ScrollView"
    static let summary = "A scrollable container - what its offset costs read three ways, and a write that moves it."

    // Every example here IS a scroller, so the page must not put one inside
    // another: the wrong one moves under the user's finger, and a scroller
    // inside a scroller cannot be given a height worth having.
    static let scrolls = false

    /// Each example is given the WINDOW's height, which is what a scroller
    /// needs to be worth dragging.
    static let fills = true

    var examples: [Example] {
        [Example(OffsetStrips()), Example(RestStrips()), Example(BarStrips())]
    }
}
