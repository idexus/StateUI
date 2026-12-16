import StateUI

/// Text dragged from one view and dropped on another.
struct DragAndDropSample: SampleContent, ExampleContent {
    // listing: DragAndDropSample
    @State private var items = ["Alpha", "Beta", "Gamma"]
    @State private var basket: [String] = []
    @State private var over = false
    @State private var draggable = true
    @State private var finished = "nothing dragged yet"

    /// Whether a drag held over the basket swaps it for a new one, and which
    /// basket stands now.
    @State private var swaps = false
    @State private var basketNumber = 1
    // listing: end

    static let id = "dragAndDrop"
    static let title = "Drag and drop"
    static let summary = "Carrying something from one view to another."

    // A gesture sample is not put in a scroller: a scroller would claim the
    // drag before the example heard about it, so the page holds the example
    // still - see SampleContent.scrolls.
    static let scrolls = false

    // listing: DragAndDropSample
    var body: some View {
        VStack {
            // The basket, its light and what the last drag did are read here,
            // so a drop builds this closure.
            DebugInfoLabel()

            Toggle("Allow dragging", isOn: $draggable).kind(.switch)

            HStack {
                ForEach(items) { item in
                    ZStack {
                        Text(item)
                            .font(.size(14))
                            .padding(horizontal: 12, vertical: 8)
                    }
                    .style(.card)
                    .stroke(Palette.outline)
                    .lineWidth(1)
                    .shape(.roundedRectangle(8))
                    // What travels is decided before the drag starts: a
                    // native drag session needs its payload at once.
                    .dragText(item)
                    .isDraggable($draggable)
                    .onDragStarting { finished = "Dragging \(item)" }
                    // The view that was DRAGGED hears when its own drag ends,
                    // wherever it ended.
                    .onDragEnded { finished = "\(item): drop finished" }
                    .id(item)
                }
            }
            .spacing(8)

            Text(finished)
                .font(.size(12))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)

            SectionTitle("Drop here")

            ZStack {
                VStack {
                    Text("Basket \(basketNumber)")
                        .font(.size(12))
                        .textColor(Palette.subtle)
                        .textAlignment(horizontal: .center)

                    Text(over
                        ? "let go to drop it"
                        : (basket.isEmpty ? "nothing yet" : "\(basket.count) dropped"))
                        .font(.size(15))
                        .textAlignment(horizontal: .center)

                    ForEach(Array(basket.enumerated()), id: \.offset) { pair in
                        Text(pair.element)
                            .font(.size(13))
                            .textColor(Palette.subtle)
                            .textAlignment(horizontal: .center)
                    }
                }
                .spacing(4)
                .padding(24)
            }
            .style(.card)
            // Lit while something is over it and dark again once it leaves,
            // which is what the two events are for.
            .stroke(over ? Palette.accent : Palette.outline)
            .lineWidth(over ? 2 : 1)
            .shape(.roundedRectangle(10))
            .background(over ? Palette.selected : .transparent)
            .onDragEntered { over = true }
            .onDragExited { over = false }
            // A drop is not a leave, so the light comes down here too. Words
            // longer than 1 KB are left out.
            .onDropped { text in
                basket.append(text.utf8.count <= 1024 ? text : "left out: longer than 1 KB")
                over = false
            }
            // A new basket in the old one's place: the drag goes on over it.
            .id(basketNumber)

            Toggle("Swap the basket while a drag is over it", isOn: $swaps).kind(.switch)
                .accessibilityIdentifier("drag.swaps")

            Button("Empty it") { basket = [] }
                .alignment(horizontal: .center)
                .isEnabled(!basket.isEmpty)
        }
        .spacing(12)
        // A second over the basket swaps it; a drag leaving sooner cancels it.
        .onChanged(over, policy: .cancelPrevious) {
            guard over, swaps else { return }
            try await Task.sleep(for: .seconds(1))
            basketNumber += 1
            over = false
        }
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("What travels is a STRING, decided before the drag starts: a native "
                + "drag session needs its payload at once, so `dragText(_:)` says it "
                + "up front.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("On a touch screen, hold a word a moment before you drag it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`onDropped` is what makes a view accept a drop. `onDragEntered` puts the "
                + "basket's light up while a drag is over it, and `onDragExited` takes it "
                + "down when the drag goes away without being let go. A drop is not a "
                + "leave, so `onDropped` takes the light down as well.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("`onDragEnded` is the other end: it belongs to the view that was "
                + "dragged, beside its `dragText(_:)`, and runs when that drag ends "
                + "wherever it ended - over the basket, or over nothing at all.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Turn on Swap and hold a word over the basket for a second: a new "
                + "basket takes its place while the drag goes on. The old one leaves "
                + "the drag with it, and the new one hears the drag come over it as the "
                + "pointer next moves; let go there and the word lands in it.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
