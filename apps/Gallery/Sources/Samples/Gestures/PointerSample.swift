import StateUI

/// A pointer's hover, movement and button over one view.
struct PointerSample: SampleContent, ExampleContent {
    // listing: PointerSample
    @State private var pointer: Point?
    @State private var hovering = false
    @State private var pressing = false
    @State private var last = "nothing yet"
    // listing: end

    static let id = "pointer"
    static let title = "Pointer"
    static let summary = "A pointer entering, moving, pressing and letting go over one view."

    /// A phone has no pointer to come over a view: a finger presses and lets go.
    static let formFactors: Set<FormFactor> = [.tablet, .desktop]

    // A gesture sample is not put in a scroller: a scroller would claim the
    // drag before the example heard about it, so the page holds the example
    // still - see SampleContent.scrolls.
    static let scrolls = false

    // listing: PointerSample
    var body: some View {
        ZStack {
            VStack {
                // Where the pointer is is read here, so every move builds this
                // closure - which is what a get on a per-report value costs.
                DebugInfoLabel()

                Text(pointer.map { "at \(Int($0.x)), \(Int($0.y))" }
                    ?? "move a pointer over this box")
                    .font(.size(15))
                    .textAlignment(horizontal: .center)

                // Which of the five arrived last. Pressed and released say
                // where they happened; entered and exited carry no position at
                // all, and moved's is the line above.
                Text("last: \(last)")
                    .font(.size(13))
                    .textColor(Palette.subtle)
                    .textAlignment(horizontal: .center)
            }
            .spacing(6)
            .padding(horizontal: 40, vertical: 100)
        }
        .style(.card)
        // The box reacts, so its look is part of what it says: the outline is
        // the hover, the fill is the button held down.
        .stroke(hovering ? Palette.accent : Palette.outline)
        .lineWidth(hovering ? 2 : 1)
        .shape(.roundedRectangle(10))
        .background(pressing ? Palette.selected : .transparent)
        .onPointerEntered { hovering = true; last = "entered" }
        // The position is in the VIEW's own coordinates, not the window's.
        .onPointerMoved { point in
            pointer = point
            last = "moved"
        }
        .onPointerPressed { point in
            pressing = true
            pointer = point
            last = "pressed at \(Int(point.x)), \(Int(point.y))"
        }
        .onPointerReleased { point in
            pressing = false
            // A finger and a pen touching the screen leave no pointer behind.
            if !hovering { pointer = nil }
            last = "released at \(Int(point.x)), \(Int(point.y))"
        }
        // A button held down and taken out of the box can send exited with no
        // release after it, so the fill comes down here too.
        .onPointerExited { hovering = false; pressing = false; pointer = nil; last = "exited" }
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Five events: entered, exited, moved, pressed and released. Entered "
                + "and exited follow a hovering pointer - a mouse, a trackpad or a pen - "
                + "so a finger never sends them; a finger's touch still presses and releases.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Moved comes while the pointer hovers and while it is held down: a "
                + "pen pressed to the screen says where it is as it draws.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Three of them carry a position, in the VIEW's own coordinates and not "
                + "the window's: moved says where the pointer is, pressed and released "
                + "where the button went down and came back up. Entered and exited carry "
                + "nothing but the fact.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
