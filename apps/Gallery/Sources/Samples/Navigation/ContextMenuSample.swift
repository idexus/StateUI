import StateUI

/// A native context menu attached to any StateUI view.
struct ContextMenuSample: SampleContent, ExampleContent {
    // listing: ContextMenuSample
    @State private var items = ["Alpha", "Beta", "Gamma"]
    @State private var chosen = "nothing yet"
    @State private var large = false
    @State private var removable = true
    @State private var offersRemove = true
    // listing: end

    static let id = "contextMenu"
    static let title = "Context menu"
    static let summary = "A menu on the view itself, opened with a right-click or a long press."

    // listing: ContextMenuSample
    var body: some View {
        VStack {
            // What was chosen is read here, so every menu item that acts
            // builds this closure.
            DebugInfoLabel()

            VStack {
                ForEach(Array(items.enumerated()), id: \.offset) { pair in
                    let (index, item) = pair
                    return Text(item)
                        .font(.size(large ? 20 : 16))
                        .padding(horizontal: 14, vertical: 10)
                        .background(Palette.raised)
                        .contextMenu {
                            Button {
                                duplicate(at: index)
                            } label: {
                                Label("Duplicate", icon: "menu_duplicate.png")
                            }

                            Menu {
                                Button("To the top") { moveToTop(at: index) }
                                    .isEnabled(index > 0)
                            } label: {
                                Label("Move", icon: .up)
                            }

                            // Words heading the section they start, and a
                            // setting under them: its check follows the
                            // state, and choosing it turns the state over.
                            Text("View")
                            Toggle("Large text", isOn: $large)

                            // Shown, with its line, as the second switch says.
                            Separator()
                                .isVisible($offersRemove)

                            // Enabled as the first switch below says.
                            Button {
                                remove(at: index)
                            } label: {
                                Label("Remove", icon: "menu_remove.png")
                            }
                            .role(.destructive)
                            .isEnabled($removable)
                            .isVisible($offersRemove)
                        }
                }
            }
            .spacing(2)

            Toggle("Rows can be removed", isOn: $removable).kind(.switch)
                .accessibilityIdentifier("switch.rows.can.be.removed")

            Toggle("Remove in the menu", isOn: $offersRemove).kind(.switch)
                .accessibilityIdentifier("switch.remove.in.the.menu")

            Text("Last: \(chosen)")
                .font(.size(13))
                .textColor(Palette.accent)

            Button("Start again", action: startAgain)
                .alignment(horizontal: .start)
        }
        .spacing(12)
    }

    private func duplicate(at index: Int) {
        items.insert(items[index] + " copy", at: index + 1)
        chosen = "duplicated \(items[index])"
    }

    private func moveToTop(at index: Int) {
        let item = items.remove(at: index)
        items.insert(item, at: 0)
        chosen = "moved \(item) to the top"
    }

    private func remove(at index: Int) {
        chosen = "removed \(items.remove(at: index))"
    }

    private func startAgain() {
        items = ["Alpha", "Beta", "Gamma"]
        chosen = "nothing yet"
        large = false
        removable = true
        offersRemove = true
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Right-click or long-press a row. The entries are the same a menu bar takes - "
                + "an item, a heading's words, a setting's toggle, a submenu and a separator - attached "
                + "to a view instead of to a page. A `Toggle` shows a check and turns its state when "
                + "chosen, and Remove is enabled by a state: turn the switch off and it dims.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Context menus are optional platform furniture. Never put the only "
                + "way to perform an essential action behind one.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("The menu is a slot on the view rather than one of its children: it is "
                + "written with a modifier, so a Text, a button or a stack all take one, and "
                + "whatever arranges that control's children leaves it alone.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
