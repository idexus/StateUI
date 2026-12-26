import StateUI

/// A button opening its menu, a split button, a button with its context menu, and a menu's arrow shown or not.
struct ButtonMenuSample: SampleContent, ExampleContent {
    // listing: ButtonMenuSample
    @State private var last = "nothing yet"
    @State private var showsArrow = true
    @State private var platformStyle = false
    @State private var snap = false
    @State private var exports = true
    // listing: end

    static let id = "buttonMenu"
    static let title = "Button menu"
    static let summary = "A button opening a menu, a split button, and a button's context menu."

    // listing: ButtonMenuSample
    @MenuBuilder private func fileCommands() -> MenuEntries {
        Button("Rename") { last = "Renamed" }
        Button("Delete") { last = "Deleted" }
    }

    var body: some View {
        // The platform's own buttons, or the gallery's every button wears.
        let style: StyleKey<Button>? = platformStyle ? .platform : nil

        return VStack {
            Text("Open Share, then choose Send to see its additional actions.")
                .font(.size(14))

            HStack {
                Menu("Share") {
                    Button("Send") { last = "Sent" }
                        .menu {
                            // A menu's entry shows its label's picture where the platform's menus have pictures.
                            Button {
                                last = "Share by mail"
                            } label: {
                                Label("Mail", icon: .mail)
                            }
                            Button("Message") { last = "Share by message" }
                        }
                        .contextMenu {
                            Button("Pin to the bar") { last = "Share pinned" }
                        }
                    Button("Copy link") { last = "Link copied" }
                }
                .style(style)

                Button("Save") { last = "Saved" }
                    .style(style)
                    .menu {
                        Button("Save as…") { last = "Saved as" }
                        Button("Save a copy") { last = "Saved a copy" }
                    }

                Button("Open") { last = "Opened" }
                    .style(style)
                    .contextMenu {
                        Button("Report.txt") { last = "Opened Report.txt" }
                        Button("Notes.txt") { last = "Opened Notes.txt" }
                    }
            }
            .spacing(12)

            HStack {
                // A split beside its own context menu, enabled as the switch says.
                Button("Export") { last = "Exported" }
                    .style(style)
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
                Menu("View") {
                    Toggle("Snap", isOn: $snap)
                    Separator()
                    fileCommands()
                }
                .style(style)
                .alignment(vertical: .center)

                Menu {
                    fileCommands()
                } label: {
                    Label("More", icon: .more)
                }
                .shows(.iconOnly)
                .style(style)
                .showsMenuArrow(showsArrow)
                .alignment(vertical: .center)

                Toggle($showsArrow).kind(.switch)
                    .accessibilityLabel("Arrow")
                    .alignment(vertical: .center)

                Text("Arrow")
                    .alignment(vertical: .center)
            }
            .spacing(12)
            .wraps(true)

            Toggle("Platform style", isOn: $platformStyle).kind(.switch)

            Text("Last: \(last)")
                .font(.size(14))
        }
        .spacing(16)
    }
    // listing: end

    var notes: (any View)? {
        Text("Send keeps its main action first, followed by its menu and context actions. "
            + "Try the arrow on Save or Export, then hold Open or Export.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
