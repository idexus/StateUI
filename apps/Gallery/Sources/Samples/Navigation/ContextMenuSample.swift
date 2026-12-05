import StateUI

/// A native context menu attached to any StateUI view.
struct ContextMenuSample: SampleContent, ExampleContent {
    // listing: ContextMenuSample
    @State private var items = ["Alpha", "Beta", "Gamma"]
    @State private var chosen = "nothing yet"
    @State private var large = false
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
                        .fontSize(large ? 20 : 16)
                        .padding(horizontal: 14, vertical: 10)
                        .background(Palette.raised)
                        .contextMenu {
                            Button("Duplicate")
                                .icon(ImageSource(light: "menu_duplicate.png", dark: "menu_duplicate_dark.png"))
                                .onClicked {
                                    items.insert(item + " copy", at: index + 1)
                                    chosen = "duplicated \(item)"
                                }

                            Menu("Move", icon: .platform(.up)) {
                                Button("To the top")
                                    .isEnabled(index > 0)
                                    .onClicked {
                                        items.remove(at: index)
                                        items.insert(item, at: 0)
                                        chosen = "moved \(item) to the top"
                                    }
                            }

                            // A setting: its check follows the state, and
                            // choosing it turns the state over.
                            Toggle("Large text", isOn: $large)

                            Separator()

                            Button("Remove")
                                .icon(ImageSource(light: "menu_remove.png", dark: "menu_remove_dark.png"))
                                .role(.destructive)
                                .onClicked {
                                    items.remove(at: index)
                                    chosen = "removed \(item)"
                                }
                        }
                }
            }
            .spacing(2)

            Text("Last: \(chosen)")
                .fontSize(13)
                .textColor(Palette.accent)

            Button("Start again")
                .horizontalAlignment(.start)
                .onClicked {
                    items = ["Alpha", "Beta", "Gamma"]
                    chosen = "nothing yet"
                    large = false
                }
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Right-click or long-press a row. The entries are the same a menu bar takes - "
                + "an item, a setting's toggle, a submenu and a separator - attached to a view "
                + "instead of to a page. A `Toggle` shows a check and turns its state when chosen.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("Context menus are optional platform furniture. Never put the only "
                + "way to perform an essential action behind one.")
                .fontSize(12)
                .textColor(Palette.subtle)

            Text("The menu is a slot on the view rather than one of its children: it is "
                + "written with a modifier, so a Text, a button or a stack all take one, and "
                + "whatever arranges that control's children leaves it alone.")
                .fontSize(12)
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
