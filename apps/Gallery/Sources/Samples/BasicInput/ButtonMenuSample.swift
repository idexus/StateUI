import StateUI

/// A button opening its menu, a split button, a button whose menu a long press opens, and a menu's arrow shown or not.
struct ButtonMenuSample: SampleContent, ExampleContent {
    // listing: ButtonMenuSample
    @State private var last = "nothing yet"
    @State private var showsArrow = true
    @State private var platformLook = false
    // listing: end

    static let id = "buttonMenu"
    static let title = "Button menu"
    static let summary = "A button opening a menu, a split button, and a menu on a long press."

    // listing: ButtonMenuSample
    var body: some View {
        // The platform's own buttons, or the gallery's every button wears.
        let look: StyleKey<Button>? = platformLook ? .platform : nil

        return VStack {
            Text("Try each menu: Share's on a click, Save's on its arrow, Open's on a long press.")
                .fontSize(14)

            HStack {
                Menu("Share") {
                    Button("Mail") { last = "Share by mail" }
                    Button("Message") { last = "Share by message" }
                    Separator()
                    Button("Copy link") { last = "Link copied" }
                }
                .style(look)

                Button("Save") { last = "Saved" }
                    .style(look)
                    .menu {
                        Button("Save as…") { last = "Saved as" }
                        Button("Save a copy") { last = "Saved a copy" }
                    }

                Button("Open") { last = "Opened" }
                    .style(look)
                    .menu(.longPress) {
                        Button("Report.txt") { last = "Opened Report.txt" }
                        Button("Notes.txt") { last = "Opened Notes.txt" }
                    }
            }
            .spacing(12)

            HStack {
                Menu("More", icon: .platform(.more)) {
                    Button("Rename") { last = "Renamed" }
                    Button("Delete") { last = "Deleted" }
                }
                .showsText(false)
                .style(look)
                .showsMenuArrow(showsArrow)

                Toggle($showsArrow).kind(.switch)
                    .accessibilityLabel("Arrow")
                    .verticalAlignment(.center)

                Text("Arrow")
                    .verticalAlignment(.center)
            }
            .spacing(12)

            Toggle("Platform look", isOn: $platformLook).kind(.switch)

            Text("Last: \(last)")
                .fontSize(14)
        }
        .spacing(16)
    }
    // listing: end

    var notes: (any View)? {
        Text("Open's menu opens on a long press; on Windows and the Web, with the mouse's other button too.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}
