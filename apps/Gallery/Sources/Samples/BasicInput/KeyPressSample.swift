import StateUI

/// A field taking the arrows and Escape while it holds the keyboard.
struct KeyPressSample: SampleContent, ExampleContent {
    // listing: KeyPressSample
    @State private var query = ""
    @State private var row = 0
    // listing: end

    static let id = "keyPress"
    static let title = "Key presses"
    static let summary = "Keys a field takes while it holds the keyboard."

    // listing: KeyPressSample
    var body: some View {
        VStack {
            Text("Type in the field: the arrows move through the list, and Escape empties the field.")
                .font(.size(14))

            VStack {
                TextField($query)
                    .placeholder("Search")
                    // A word suggestion standing in the field would take the arrows and Escape first.
                    .isTextPredictionEnabled(false)
                    // The field takes these keys while it holds the keyboard. Page Up and Page Down go to the
                    // ends; Tab goes down a row, and back up with Shift held.
                    .onKeyPressed([.upArrow, .downArrow, .pageUp, .pageDown, .tab, .escape]) { press in
                        switch press.key {
                        case .escape: query = ""
                        case .pageUp: row = 0
                        case .pageDown: row = 2
                        case .tab: row = min(2, max(0, row + (press.modifiers.contains(.shift) ? -1 : 1)))
                        default: row = min(2, max(0, row + (press.key == .upArrow ? -1 : 1)))
                        }
                    }
                    .accessibilityIdentifier("keyPress.search")

                Text(row == 0 ? "▸ Apples" : "Apples")
                Text(row == 1 ? "▸ Bread" : "Bread")
                Text(row == 2 ? "▸ Cheese" : "Cheese")
            }
            .spacing(6)
        }
        .spacing(16)
    }
    // listing: end

    var notes: (any View)? {
        Text("The keys the field takes never type into it; every other key types as before. The arrows and "
            + "Escape come from a hardware keyboard; on Android an on-screen keyboard's first Escape puts it away.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
