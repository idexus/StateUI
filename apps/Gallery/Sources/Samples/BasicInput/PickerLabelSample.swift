import StateUI

/// A picker whose values show by their words, their pictures or both: in a field, as segments and as radio buttons, and as a
/// bar of tabs over the rows it chooses.
struct PickerLabelSample: SampleContent {
    static let id = "picker-labels"
    static let title = "Picker with pictures"
    static let summary = "Values shown by words, pictures or both - in every form, and as a bar of tabs over a list."

    var examples: [Example] {
        [Example(PickerForms()), Example(PickerBar()), Example(PickerWords())]
    }
}

// listing: PickerForms, PickerBar, PickerWords
/// The shelves of a library, each with its picture where it has one.
enum Shelf: String, CaseIterable {
    case all = "All", favorites = "Favorites", people = "People"
    case shared = "Shared"

    var icon: ImageSource? {
        switch self {
        case .all: nil
        case .favorites: .star
        case .people: .person
        case .shared: .share
        }
    }

    @MainActor var label: Label { Label(rawValue, icon: icon) }
}
// listing: end

/// One selection in every form, their words and pictures shown as the reader asks.
struct PickerForms: ExampleContent {
    // listing: PickerForms
    @State private var shelf = Shelf.favorites
    @State private var shows = TextAndIconShown.automatic
    @State private var side = IconSide.automatic

    var body: some View {
        VStack {
            Picker(TextAndIconShown.allCases, selection: $shows) { shown in
                switch shown {
                case .automatic: "Automatic"
                case .textAndIcon: "Both"
                case .textOnly: "Words"
                case .iconOnly: "Pictures"
                }
            }
            .accessibilityLabel("Shows")
            .accessibilityIdentifier("picker-labels.shows")

            Picker(IconSide.allCases, selection: $side) { "\($0)".titled }
                .accessibilityLabel("Picture's side")
                .accessibilityIdentifier("picker-labels.side")

            // Each value's label says the side its picture stands on.
            Picker(Shelf.allCases, selection: $shelf) { $0.label.iconSide(side) }
                .shows(shows)
                .accessibilityLabel("Shelf")
                .accessibilityIdentifier("picker-labels.menu")

            Picker(Shelf.allCases, selection: $shelf) { $0.label.iconSide(side) }
                .kind(.segmented)
                .shows(shows)
                .accessibilityLabel("Shelf as segments")
                .accessibilityIdentifier("picker-labels.segments")

            Picker(Shelf.allCases, selection: $shelf) { $0.label.iconSide(side) }
                .kind(.radio)
                .shows(shows)
                .accessibilityLabel("Shelf as radio buttons")
                .accessibilityIdentifier("picker-labels.radio")

            // The bar of tabs stands in a stack as any other form.
            Picker(Shelf.allCases, selection: $shelf) { $0.label.iconSide(side) }
                .kind(.tabBar)
                .shows(shows)
                .accessibilityLabel("Shelf as a bar of tabs")
                .accessibilityIdentifier("picker-labels.tabs")

            Text("Selected: \(shelf)")
                .font(.size(17))
        }
        .spacing(16)
    }
    // listing: end

    var notes: (any View)? {
        Text("Choose what shows and on which side of the words the pictures stand, then a shelf in any of the four forms. "
            + "`Automatic` is each form's own side, and a form whose control places its pictures itself keeps it. A value with "
            + "no picture says `icon: nil`, and shows its words whatever is asked for; words out of sight still name each value to "
            + "a screen reader.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// A bar of tabs standing by itself at a page's foot, over the rows of the shelf it chooses.
struct PickerBar: ExampleContent {
    // listing: PickerBar
    @State private var presented = false
    @State private var path: [Int] = []
    @State private var shelf = Shelf.all
    @State private var picturesAlone = false

    var body: some View {
        VStack {
            SwitchRow("Pictures alone", $picturesAlone)
            Button("Open the library") { presented = true }
                .accessibilityIdentifier("picker-labels.open")
                .sheet(isPresented: $presented) { library }
        }
        .spacing(12)
    }

    private var library: some View {
        NavigationStack($path) {
            ItemsView(rows) { row in
                Text(row).padding(horizontal: 16, vertical: 12)
            }
            // The rows run under the bar, which stands clear of the
            // screen's own edge.
            .ignoresSafeArea(.bottom)
            .safeAreaInset(edge: .bottom) {
                Picker(Shelf.allCases, selection: $shelf) { $0.label }
                    .kind(.tabBar)
                    .shows(picturesAlone ? .iconOnly : .automatic)
                    .margin(horizontal: 16, vertical: 8)
                    .maximumWidth(480)
                    .accessibilityLabel("Shelf")
                    .accessibilityIdentifier("picker-labels.bar")
            }
            .galleryPage("Library")
        } destination: { _ in
            Text("")
        }
    }

    /// What the shelf holds: the bar picks a value, and the page shows it.
    private var rows: [String] {
        (1...60).map { "\(shelf)".titled + " \($0)" }
    }
    // listing: end

    var notes: (any View)? {
        Text("Open the library, scroll and choose a shelf. The bar only selects a value: the page is one page, and "
            + "its rows read the state. A `TabView` shows a page for each of its tabs and keeps each as it was left.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

/// The ways a value says how it shows: its own description, words, and a label, whose words may come from a state.
struct PickerWords: ExampleContent {
    // listing: PickerWords
    @State private var size = "Medium"
    @State private var shelf = Shelf.all
    @State private var chosen: Shelf?
    @State private var everything = "All"

    var body: some View {
        VStack {
            // Nothing said: each value's description.
            Picker(["Small", "Medium", "Large"], selection: $size)
                .accessibilityLabel("Size")

            // Words made of the value.
            Picker(Shelf.allCases, selection: $shelf) { "\($0.rawValue) books" }
                .accessibilityLabel("Shelf by its words")

            // A label each. The first one's words come from a state, with no
            // picture; nothing is selected until the reader chooses.
            Picker(Shelf.allCases, selection: $chosen) {
                $0 == .all ? Label($everything, icon: nil) : $0.label
            }
            .placeholder("Choose a shelf")
            .accessibilityLabel("Shelf by its label")
            .accessibilityIdentifier("picker-labels.optional")

            TextField($everything)
                .placeholder("What the first shelf is called")

            Button("Choose none") { chosen = nil }
        }
        .spacing(16)
    }
    // listing: end

    var notes: (any View)? {
        Text("Type another name for the first shelf: the last picker says it, open or closed. `Choose none` brings back its "
            + "placeholder, and the picture of the shelf chosen before goes with it.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
