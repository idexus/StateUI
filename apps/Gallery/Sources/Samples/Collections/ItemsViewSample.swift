import StateUI

/// A thousand rows, of which only those on screen and near it are built.
private struct LongList: ExampleContent {
    // listing: LongList
    @State private var numbers = Array(0..<1_000)
    @State private var selectedRowID: Int?
    @State private var openedRowID: Int?

    var body: some View {
        Grid {
            // Every row one place down, or one place up: the list moves each
            // row it shows, and the selection goes with its row.
            HStack {
                Button("Rotate +1") { numbers.insert(numbers.removeLast(), at: 0) }

                Button("Rotate −1") { numbers.append(numbers.removeFirst()) }
            }
            .spacing(10)
            .alignment(horizontal: .center)
            .gridRow(0)

            // One view per item, the item its identity - built as the
            // platform's own list comes near it, never all at once.
            ItemsView(numbers) { number in
                HStack {
                    Text("\(number)")
                        .font(.size(14))
                        .width(90)
                        .alignment(vertical: .center)

                    Text("\(number * number)")
                        .font(.size(13))
                        .textColor(Palette.subtle)
                        .alignment(vertical: .center)
                }
                .spacing(12)
                .padding(horizontal: 14, vertical: 10)
            }
            .header {
                Text("N and N², a thousand times")
                    .font(.size(11).weight(.bold))
                    .textColor(Palette.subtle)
                    .padding(horizontal: 14, vertical: 8)
                    .background(Palette.raised)
            }
            .footer {
                Text("That is all of them.")
                    .font(.size(12))
                    .textColor(Palette.subtle)
                    .padding(horizontal: 14, vertical: 8)
            }
            .selection($selectedRowID)
            // A tap or a click opens a row; on a keyboard, Return opens the selected one.
            .onItemActivated { openedRowID = $0 }
            .gridRow(1)

            // Built again only for the selection and the row opened: scrolling
            // builds rows, never the page.
            DebugInfoLabel()
                .gridRow(3)

            Text((selectedRowID.map { "Row \($0) is selected." } ?? "Tap a row.")
                + (openedRowID.map { " Row \($0) opened." } ?? ""))
                .font(.size(13))
                .textColor(Palette.accent)
                .gridRow(2)
        }
        .rows(.automatic, .fill, .automatic, .automatic)
        .rowSpacing(10)
    }
    // listing: end

    var notes: (any View)? {
        Text("Tap a row to open it, or move with the arrows and press Return; scroll to the end, and rotate the rows.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// Two strips running across: cards of one width, and tags as wide as their words.
private struct AcrossList: ExampleContent {
    // listing: AcrossList
    static let tags = [
        "State", "Binding", "Channel", "Engine", "Motion", "Placement", "Environment", "Scene", "Window",
        "Page", "Handle", "Style", "Theme", "Gesture", "Frame", "Conversion", "Sample", "Identity", "Session",
        "Persistence",
    ]

    var body: some View {
        VStack {
            DebugInfoLabel()

            // A row: one card beside another, each as wide as it says.
            ItemsView(1...200) { number in
                Text("Card \(number)")
                    .font(.size(14))
                    .textAlignment(horizontal: .center, vertical: .center)
                    .width(120)
                    .background(Palette.well)
            }
            .layout(.row(spacing: 8))
            .height(80)

            // Each tag as wide as its word.
            ItemsView(Self.tags) { tag in
                Text(tag)
                    .font(.size(13))
                    .padding(horizontal: 14, vertical: 0)
                    .textAlignment(vertical: .center)
                    .background(Palette.raised)
            }
            .layout(.row(spacing: 8))
            .height(40)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Swipe both strips: the cards share one width, and every tag is as wide as its word.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// Tiles in as many columns as the width holds.
private struct GridList: ExampleContent {
    // listing: GridList
    @State private var opened: Int?

    static let hues: [Color] = [.tomato, .orange, .teal, .steelBlue, .purple, .firebrick]

    var body: some View {
        Grid {
            // Columns at least 100 wide: as many as the width holds.
            ItemsView(0..<120) { number in
                Text("\(number)")
                    .font(.size(15).weight(.bold))
                    .textColor(.white)
                    .textAlignment(horizontal: .center, vertical: .center)
                    .height(72)
                    .background(Self.hues[number % Self.hues.count])
            }
            .layout(.grid(minimumItemWidth: 100, spacing: 8))
            .onItemActivated { opened = $0 }
            .gridRow(0)

            DebugInfoLabel()
                .gridRow(1)

            Text(opened.map { "Tile \($0) opened." } ?? "Open a tile.")
                .font(.size(13))
                .textColor(Palette.accent)
                .gridRow(1)
        }
        .rows(.fill, .automatic)
        .rowSpacing(10)
    }
    // listing: end

    var notes: (any View)? {
        Text("Turn the device or widen the window: the columns follow the width.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// Items under headings of their own, with a count under each section.
private struct GroupedList: ExampleContent {
    // listing: GroupedList
    @State private var counts = true

    struct Shelf {
        let name: String
        let items: [String]
    }

    static let shelves = [
        Shelf(name: "Fruit", items: ["Apple", "Pear", "Plum", "Cherry", "Quince", "Apricot"]),
        Shelf(name: "Vegetables", items: ["Leek", "Carrot", "Parsnip", "Beetroot", "Celery"]),
        Shelf(name: "Bakery", items: ["Rye loaf", "Bagel", "Croissant", "Pretzel"]),
        Shelf(name: "Dairy", items: ["Butter", "Kefir", "Cheddar", "Quark", "Cream", "Yoghurt"]),
        Shelf(name: "Pantry", items: ["Rice", "Lentils", "Flour", "Oats", "Honey", "Salt"]),
        Shelf(name: "Drinks", items: ["Water", "Tea", "Coffee", "Juice"]),
    ]

    var body: some View {
        Grid {
            SwitchRow("Counts", $counts)
                .gridRow(0)

            // A section per shelf, known by its name.
            ItemsView(sections: Self.shelves.map { (shelf: Shelf) -> ItemsSection<String> in
                let section = ItemsSection(shelf.items) { item in
                    Text(item)
                        .font(.size(14))
                        .padding(horizontal: 14, vertical: 10)
                }
                .id(shelf.name)
                .header {
                    Text(shelf.name)
                        .font(.size(12).weight(.bold))
                        .textColor(Palette.subtle)
                        .padding(horizontal: 14, vertical: 8)
                        .background(Palette.raised)
                }

                return counts
                    ? section.footer {
                        Text("\(shelf.items.count) items")
                            .font(.size(12))
                            .textColor(Palette.subtle)
                            .padding(horizontal: 14, vertical: 6)
                    }
                    : section
            })
            .gridRow(1)

            DebugInfoLabel()
                .gridRow(2)
                .alignment(horizontal: .end)
        }
        .rows(.automatic, .fill, .automatic)
        .rowSpacing(10)
    }
    // listing: end

    var notes: (any View)? {
        Text("Turn Counts off: the sections close up where their footers stood.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// The shapes a list takes: a thousand rows down the page, strips running across it, tiles in columns, and items under
/// headings of their own.
struct ItemsViewSample: SampleContent {
    static let id = "itemsView"
    static let title = "ItemsView"
    static let summary = "Only the items on screen and near it are built - down, across, in columns or in groups."

    // Every example IS a scroller, so the page does not put one inside another, and each takes the window's height.
    static let scrolls = false
    static let fills = true

    var examples: [Example] {
        [
            Example(LongList()),
            Example(AcrossList()),
            Example(GridList()),
            Example(GroupedList()),
        ]
    }
}
