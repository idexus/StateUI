import StateUI

/// A button opening its menu, a split button, a button with its context menu, and a menu's arrow shown or not.
struct ButtonMenuSample: SampleContent, ExampleContent {
    // listing: ButtonMenuSample
    @State private var last = "nothing yet"
    @State private var showsArrow = true
    @State private var platformLook = false
    // listing: end

    static let id = "buttonMenu"
    static let title = "Button menu"
    static let summary = "A button opening a menu, a split button, and a button's context menu."

    // listing: ButtonMenuSample
    var body: some View {
        // The platform's own buttons, or the gallery's every button wears.
        let look: StyleKey<Button>? = platformLook ? .platform : nil

        return VStack {
            Text("Try each menu: Share's on a click, Save's on its arrow, Open's held or with the other mouse button.")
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
                    .contextMenu {
                        Button("Report.txt") { last = "Opened Report.txt" }
                        Button("Notes.txt") { last = "Opened Notes.txt" }
                    }
            }
            .spacing(12)

            HStack {
                Menu("More") {
                    Button("Rename") { last = "Renamed" }
                    Button("Delete") { last = "Deleted" }
                }
                .icon(.platform(.more))
                .shows(.iconOnly)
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
        Text("Open's menu is its context menu: a finger held opens it, and the other mouse button; "
            + "on a Mac and GNOME a held mouse too.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}
