import StateUI

/// A button opening its menu, a split button, a button with its context menu, and a menu's arrow shown or not.
struct ButtonMenuSample: SampleContent, ExampleContent {
    // listing: ButtonMenuSample
    @State private var last = "nothing yet"
    @State private var showsArrow = true
    @State private var platformLook = false
    @State private var exports = true
    // listing: end

    static let id = "buttonMenu"
    static let title = "Button menu"
    static let summary = "A button opening a menu, a split button, and a button's context menu."

    // listing: ButtonMenuSample
    var body: some View {
        // The platform's own buttons, or the gallery's every button wears.
        let look: StyleKey<Button>? = platformLook ? .platform : nil

        return VStack {
            Text("Try each menu: Share on a click, Save on its arrow, Open held, Export both.")
                .font(.size(14))

            HStack {
                Menu("Share") {
                    Button("Mail") { last = "Share by mail" }
                    Button("Message") { last = "Share by message" }
                    Separator()
                    Button("Copy link") { last = "Link copied" }
                }
                .style(look)
                // A menu's click opens its entries; the user's other way of asking, its context menu.
                .contextMenu { Button("Pin to the bar") { last = "Share pinned" } }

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
                // A split beside its own context menu, enabled as the switch says.
                Button("Export") { last = "Exported" }
                    .style(look)
                    .menu { Button("As PDF") { last = "Exported as PDF" } }
                    .contextMenu { Button("Copy") { last = "Copied" } }
                    .isEnabled($exports)
                    .alignment(vertical: .center)

                Toggle("Export", isOn: $exports).kind(.switch)
                    .accessibilityIdentifier("switch.export")
                    .alignment(vertical: .center)
            }
            .spacing(12)

            HStack {
                Menu("More") {
                    Button("Rename") { last = "Renamed" }
                    Button("Delete") { last = "Deleted" }
                }
                .icon(.more)
                .shows(.iconOnly)
                .style(look)
                .showsMenuArrow(showsArrow)
                .alignment(vertical: .center)

                Toggle($showsArrow).kind(.switch)
                    .accessibilityLabel("Arrow")
                    .alignment(vertical: .center)

                Text("Arrow")
                    .alignment(vertical: .center)
            }
            .spacing(12)

            Toggle("Platform look", isOn: $platformLook).kind(.switch)

            Text("Last: \(last)")
                .font(.size(14))
        }
        .spacing(16)
    }
    // listing: end

    var notes: (any View)? {
        Text("Share's click opens its menu; its context menu opens the way the platform asks for one where its "
            + "menu button leaves that way free. "
            + "Open's menu is its context menu: a finger held opens it, and the other mouse button; "
            + "on a Mac and GNOME a held mouse too. Export holds both: its arrow opens its menu, a press held its "
            + "context menu, and a screen reader meets its arrow on its own.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
