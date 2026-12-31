// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CGTKTesting
import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

@MainActor
final class GTKButtonViewTests: XCTestCase {
    func testChangingThePictureAndCaptionKeepsBothOnTheButton() throws {
        try onUIThread {
            let playing = State(wrappedValue: false)
            let host = GTKRuntime.running {
                Button {
                    playing.wrappedValue.toggle()
                } label: {
                    playing.wrappedValue ? Label("Stop", icon: .pause) : Label("Play", icon: .play)
                }
            }
            host.layOut()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let box = try XCTUnwrap(button.pictureAndCaption)
            // A pointer over the contents can keep the old box alive during the click.
            g_object_ref(box)
            defer { g_object_unref(box) }
            for title in ["Stop", "Play"] {
                button.clicked()
                host.settle { button.shownWords == title }
                host.layOut()
                XCTAssertEqual(button.shownWords, title)
                XCTAssertEqual(gtk_widget_get_parent(try XCTUnwrap(button.picture?.widget)), button.pictureAndCaption)
                XCTAssertEqual(gtk_widget_get_parent(try XCTUnwrap(button.caption?.widget)), button.pictureAndCaption)
            }
        }
    }

    func testZeroPaddingLetsRowContentReachTheButtonsEdges() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button("Row", action: {}) {
                        Rectangle().fill(.blue).height(54)
                    }
                    .padding(0).lineWidth(0).shape(.rectangle)
                }.width(320)
            }
            host.layOut()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let content = try XCTUnwrap(button.contentLayout)
            let parent = try XCTUnwrap(gtk_widget_get_parent(button.widget))
            var outer = graphene_rect_t(), inner = graphene_rect_t()
            XCTAssertNotEqual(gtk_widget_compute_bounds(button.widget, parent, &outer), 0)
            XCTAssertNotEqual(gtk_widget_compute_bounds(content.widget, parent, &inner), 0)
            XCTAssertGreaterThan(inner.size.height, 0)
            XCTAssertEqual(inner.origin.x, outer.origin.x, accuracy: 0.5)
            XCTAssertEqual(inner.origin.y, outer.origin.y, accuracy: 0.5)
            XCTAssertEqual(inner.size.width, outer.size.width, accuracy: 0.5)
            XCTAssertEqual(inner.size.height, outer.size.height, accuracy: 0.5)
        }
    }

    /// GTK's criticals said while a test ran - a call on a widget gone among them.
    nonisolated(unsafe) private static var criticals = 0

    /// A toggle's button given a background stands in it alone, on as off - no tint filling it while on: what the tree
    /// paints is its face; one given none shows its state in GNOME's own look.
    func testAToggleButtonGivenABackgroundStandsInItAloneWhileOn() {
        onUIThread {
            let (red, blue) = (Color(hex: 0xFF0000), Color(hex: 0x0000FF))
            let host = GTKRuntime.running {
                VStack {
                    Toggle("On", isOn: true).kind(.button).tint(blue).background(red)
                    Toggle("On", isOn: false).kind(.button).tint(blue).background(red)
                    Toggle("On", isOn: true).kind(.button)
                    Toggle("On", isOn: false).kind(.button)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            let buttons = host.views(GTKToggleButtonView.self)
            XCTAssertEqual(buttons.count, 4)

            XCTAssertTrue(Self.grid(of: buttons[0]).contains { near($0, 0xFFFF_0000, within: 8) }, "its box red")
            XCTAssertEqual(Self.grid(of: buttons[0]), Self.grid(of: buttons[1]), "on as off: no tint over it")
            XCTAssertNotEqual(Self.grid(of: buttons[2]), Self.grid(of: buttons[3]), "GNOME's own face shows its state")
        }
    }

    /// A menu is written again as a row's value moves, though its number and its caption read as one string alike: 1 with `2B`,
    /// 12 with `B`.
    func testAPickersNumberIsSeparateFromItsCaption() throws {
        try onUIThread {
            let values = State(wrappedValue: Array(0..<12))
            let selected = State<Int?>(wrappedValue: nil)
            let driver = GTKDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                Text("Draft").contextMenu {
                    Picker(values.wrappedValue, selection: selected.projectedValue) {
                        $0 == 1 ? "2B" : $0 == 12 ? "B" : "Row \($0)"
                    }
                    .id("choice")
                }
            }
            defer { driver.close() }
            let picker = try XCTUnwrap(tree.root?.first(id: .named("choice")))
            values.wrappedValue[1] = 12
            driver.turn()

            let row = try driver.heldRow(1, of: picker)
            try row.choose()
            driver.turn()
            XCTAssertEqual(selected.wrappedValue, 12,
                           "the menu kept the target of 2B")
        }
    }

    /// An item's action is its own in whatever menu it is written, so an entry come before it takes no choice of its.
    func testAnItemsActionIsItsOwnThoughAnotherComesBeforeIt() throws {
        try onUIThread {
            let first = State(wrappedValue: false)
            var heard: [String] = []
            let driver = GTKDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                Text("Draft").contextMenu {
                    if first.wrappedValue { Button("Delete") { heard.append("delete") }.id("delete") }
                    Button("Copy") { heard.append("copy") }.id("copy")
                }.id("draft")
            }
            defer { driver.close() }
            let draft = try XCTUnwrap((tree.root?.first(id: .named("draft"))?.native as? GTKElement)?.view)
            let menu = try XCTUnwrap(draft.contextMenu?.menu)
            let held = menu.group + "." + (try XCTUnwrap(menu.items.keys.first))

            first.wrappedValue = true
            driver.turn()
            XCTAssertEqual(draft.contextMenu?.menu.items.count, 2)
            _ = gtk_widget_activate_action_variant(draft.widget, held, nil)
            driver.turn()
            XCTAssertEqual(heard, ["copy"], "the press on Copy")
        }
    }

    /// A row held as another picker's options come to the menu chooses in its own picker.
    func testAHeldRowBelongsToItsPickerWhenAnotherGroupAppears() throws {
        try onUIThread {
            let printers = State(wrappedValue: [String]())
            let printer = State<String?>(wrappedValue: nil)
            let document = State<String?>(wrappedValue: nil)
            let driver = GTKDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                Text("Draft").contextMenu {
                    Picker(printers.wrappedValue, selection: printer.projectedValue)
                        .id("printers")
                    Picker(["A", "B"], selection: document.projectedValue)
                        .id("documents")
                }
            }
            defer { driver.close() }
            let picker = try XCTUnwrap(tree.root?.first(id: .named("documents")))
            let held = try driver.heldRow(1, of: picker)

            printers.wrappedValue = ["Office", "Studio"]
            driver.turn()
            try held.choose()
            driver.turn()

            XCTAssertNil(printer.wrappedValue,
                         "the document row selected a printer")
            XCTAssertEqual(document.wrappedValue, "B")
        }
    }

    /// A toggle's button draws its picture in its words' color, as a button does.
    func testAToggleButtonsPictureStandsInItsWordsColor() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Toggle(isOn: false) { Label("Settings", icon: .settings) }.kind(.button).shows(.iconOnly)
                        .textColor(Color(hex: 0xFF0000)).background(.transparent)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            let toggle = host.views(GTKToggleButtonView.self)
            XCTAssertEqual(toggle.count, 1)
            XCTAssertTrue(toggle.map { Self.grid(of: $0) }.first?.contains { near($0, 0xFFFF_0000, within: 40) } == true,
                          "the picture in the words' red")
        }
    }

    /// The colors of `view` at seven by seven points spread over it.
    private static func grid(of view: GTKView) -> [UInt32] {
        let size = view.frame
        return view.pixels(at: (1..<8).flatMap { across in
            (1..<8).map { down in (size.width * Double(across) / 8, size.height * Double(down) / 8) }
        })
    }

    /// A button's context menu leaves with the button: its popover, its actions and its place in the menus shown -
    /// once, GTK saying nothing of a popover let go twice.
    func testAButtonsContextMenuLeavesWithItsButton() {
        Self.criticals = 0
        let heard = g_log_set_handler(
            "Gtk", GLogLevelFlags(rawValue: 1 << 3), { _, _, _, _ in GTKButtonViewTests.criticals += 1 },
            nil)
        defer { g_log_remove_handler("Gtk", heard) }
        onUIThread {
            let shown = State(wrappedValue: true)
            let host = GTKRuntime.running {
                VStack {
                    if shown.wrappedValue {
                        Button("Save") {}.contextMenu { Button("Save as") }
                    }
                }
            }
            host.settle { GTKContextMenu.shownCount > 0 }
            let menus = GTKContextMenu.shownCount

            shown.wrappedValue = false
            host.settle { host.views(GTKButtonView.self).isEmpty && GTKContextMenu.shownCount < menus }
            XCTAssertEqual(GTKContextMenu.shownCount, menus - 1, "the context menu outlived its button")
        }
        XCTAssertEqual(Self.criticals, 0, "GTK said a critical as the button left")
    }

    /// A page's button's context menu opens on a mouse held too, as GNOME's buttons open a held menu - a plain button's
    /// and a split one's alike; any other view's opens on a finger held and the secondary button alone.
    func testAButtonsContextMenuOpensOnAHeldMouse() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button("Open") {}.contextMenu { Button("Report.txt") }
                    Button("Save") {}.menu { Button("Save as") }.contextMenu { Button("Copy") }
                    Text("Notes").contextMenu { Button("Archive") }
                }
            }
            let buttons = { host.views(GTKButtonView.self) }
            host.settle { buttons().count == 2 && buttons().allSatisfy { $0.contextMenu != nil } }
            XCTAssertEqual(buttons().map { $0.contextMenu?.longPressedByMouse }, [true, true], "a button's, held")
            let notes = host.views(GTKView.self).first { !($0 is GTKButtonView) && $0.contextMenu != nil }
            XCTAssertEqual(notes?.contextMenu?.longPressedByMouse, false, "a view's, the secondary button")
        }
    }

    /// A context menu opens from the keyboard too: Shift+F10 and the Menu key, on a button's widget and on a view's
    /// alike, the menu standing over the view's middle.
    func testAContextMenuOpensFromTheKeyboard() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button("Open") {}.contextMenu { Button("Report.txt") }
                    Text("Notes").contextMenu { Button("Archive") }
                }
            }
            let menus = { host.views(GTKView.self).compactMap(\.contextMenu) }
            host.settle { menus().count == 2 }
            XCTAssertEqual(menus().count, 2)
            for menu in menus() {
                XCTAssertEqual(menu.keys, "<Shift>F10|Menu", "the keys opening it")
                XCTAssertEqual(gtk_widget_get_visible(menu.popover), 0, "shut")
                menu.openFromKeys()
                XCTAssertNotEqual(gtk_widget_get_visible(menu.popover), 0, "open")
                gtk_popover_popdown(menu.popover.of(GtkPopover.self))
            }
        }
    }

    /// A bar's button holding a menu opened as it is held lets the menu go as the bar lets the button go: the bar's
    /// buttons are no element's, and leave with no element's farewell.
    func testABarsLongPressMenuLeavesWithItsButton() {
        onUIThread {
            let shown = State(wrappedValue: true)
            let host = GTKRuntime.running {
                Text("Notes").pageTitle("Notes").toolbar {
                    if shown.wrappedValue {
                        Button("Keep") {}.contextMenu { Button("Keep a copy") }
                    }
                    Button("Share")
                }
            }
            host.settle { GTKContextMenu.shownCount > 0 }
            let menus = GTKContextMenu.shownCount

            shown.wrappedValue = false
            host.settle { GTKContextMenu.shownCount < menus }
            XCTAssertEqual(GTKContextMenu.shownCount, menus - 1, "the long press's menu outlived the bar's button")
        }
    }

    /// A split button's menu and its context menu each run their own items: GTK finds an item's action by its group's
    /// name on the widget, and two menus under one name would run each other's.
    func testASplitButtonsMenuAndItsContextMenuRunTheirOwnItems() throws {
        try onUIThread {
            var heard: [String] = []
            let driver = GTKDriver()
            let tree = driver.start(clock: nil, reducesMotion: false) {
                Button("Share") { heard.append("share") }
                    .menu { Button("Mail") { heard.append("mail") }.id("mail") }
                    .contextMenu { Button("Delete") { heard.append("delete") }.id("delete") }
            }
            let root = try XCTUnwrap(tree.root)

            try driver.chooseMenuItem(try XCTUnwrap(root.first(id: .named("delete"))))
            driver.runtime?.settle { !heard.isEmpty }
            try driver.chooseMenuItem(try XCTUnwrap(root.first(id: .named("mail"))))
            driver.runtime?.settle { heard.count == 2 }

            XCTAssertEqual(heard, ["delete", "mail"])
        }
    }

    /// A menu has one native menu: it opens its own entries, a context menu written on it is refused - its entries
    /// are never made - and its own item runs its own action.
    func testAMenuHasOneNativeMenu() throws {
        try onUIThread {
            var heard: [String] = []
            let driver = GTKDriver()
            let tree = driver.start(clock: nil, reducesMotion: false) {
                Menu("Share") { Button("Mail") { heard.append("mail") }.id("mail") }
                    .contextMenu { Button("Delete") { heard.append("delete") }.id("delete") }
            }
            let root = try XCTUnwrap(tree.root)

            XCTAssertNil(root.first(id: .named("delete")), "the context menu is refused")
            try driver.chooseMenuItem(try XCTUnwrap(root.first(id: .named("mail"))))
            driver.runtime?.settle { !heard.isEmpty }

            XCTAssertEqual(heard, ["mail"])
        }
    }

    /// A button's caption takes the font and color the tree gives it, and its box the fill, the outline and the
    /// corners, drawn in the fill.
    func testAButtonTakesItsWordsAndItsBox() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button("Save")
                        .font(.size(20).weight(.bold))
                        .textColor(Color(hex: 0xFFFFFF))
                        .background(Color(hex: 0x0000FF))
                        .stroke(Color(hex: 0xFF0000))
                        .lineWidth(2)
                        .shape(.roundedRectangle(10))
                        .padding(horizontal: 16, vertical: 11)
                }
            }
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let label = try XCTUnwrap(button.captionLabel)
            let said = try XCTUnwrap(gtk_label_get_attributes(label)).kinds
            host.layOut()
            let (width, height) = (button.frame.width, button.frame.height)

            XCTAssertTrue(said.contains(PANGO_ATTR_SIZE.rawValue), "the font's size, in points the text scale applies to")
            XCTAssertTrue(said.contains(PANGO_ATTR_WEIGHT.rawValue), "bold")
            XCTAssertTrue(said.contains(PANGO_ATTR_FOREGROUND.rawValue), "the words' color")
            XCTAssertNotEqual(gtk_widget_has_css_class(button.widget, "stateui-box-f0000FFFF-sFF0000FF-w2-r10"), 0)
            XCTAssertNotEqual(gtk_widget_has_css_class(button.widget, "stateui-padding-11-16-11-16"), 0)
            let fill = try XCTUnwrap(button.pixels(at: [(8, height / 2)]).first)
            XCTAssertTrue(near(fill, 0xFF00_00FF), "filled in the fill, \(width) by \(height): \(String(fill, radix: 16))")
        }
    }

    /// An outline nought wide is none at all, the theme's neither; a button nothing outlines keeps the theme's.
    func testAnOutlineNoughtWideTakesTheThemesBorderAway() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button("Own").background(.transparent)
                    Button("Plain").background(.transparent).lineWidth(0)
                }
            }
            let buttons = host.views(GTKButtonView.self)
            XCTAssertEqual(buttons.count, 2)
            let (own, plain) = (try XCTUnwrap(buttons.first), try XCTUnwrap(buttons.last))
            XCTAssertNotEqual(gtk_widget_has_css_class(plain.widget, "stateui-box-fFFFFFF00-w0"), 0, "no border")
            XCTAssertNotEqual(gtk_widget_has_css_class(own.widget, "stateui-box-fFFFFFF00"), 0, "the theme's")
        }
    }

    /// A button opening a menu and a split button wear their box as one face: the fill from edge to edge, no button
    /// of the theme's standing inside it.
    func testAMenuButtonsBoxIsOneFace() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Menu("Share") { Button("Mail") }
                        .background(Color(hex: 0x0000FF))
                        .padding(horizontal: 16, vertical: 11)
                    Button("Save") {}.menu { Button("Save as") }
                        .background(Color(hex: 0x0000FF))
                        .padding(horizontal: 16, vertical: 11)
                }
                .alignment(horizontal: .start)
            }
            host.layOut()
            for button in host.views(GTKButtonView.self) {
                let height = button.frame.height
                // At the edge, then inside the room the padding keeps above the words and below them.
                let middle = button.frame.width / 2
                let colors = button.pixels(at: [(3, height / 2), (middle, 13), (middle, height - 13)])
                let said = "\(button.text): \(colors.map { String($0, radix: 16) })"
                XCTAssertTrue(near(colors[0], 0xFF00_00FF), said)
                // The theme's button would lighten its own part of the face.
                for color in colors.dropFirst() {
                    for shift: UInt32 in [0, 8, 16, 24] {
                        XCTAssertLessThanOrEqual(abs(Int(color >> shift & 0xFF) - Int(colors[0] >> shift & 0xFF)), 3, said)
                    }
                }
            }
        }
    }

    /// A button holding a menu stands as tall as a plain one beside it, the platform's own or the same box and
    /// padding given to each.
    func testAMenuButtonStandsAsTallAsAPlainOne() {
        onUIThread {
            let host = GTKRuntime.running {
                HStack {
                    Button("Go") {}
                    Menu("Share") { Button("Mail") }
                    Button("Save") {}.menu { Button("Save as") }
                    Button("Go") {}.background(Color(hex: 0x0000FF)).lineWidth(0).shape(.roundedRectangle(10))
                        .padding(horizontal: 16, vertical: 11)
                    Menu("Share") { Button("Mail") }
                        .background(Color(hex: 0x0000FF)).lineWidth(0).shape(.roundedRectangle(10))
                        .padding(horizontal: 16, vertical: 11)
                    Button("Save") {}.menu { Button("Save as") }
                        .background(Color(hex: 0x0000FF)).lineWidth(0).shape(.roundedRectangle(10))
                        .padding(horizontal: 16, vertical: 11)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()
            let heights = host.views(GTKButtonView.self).map(\.frame.height)
            XCTAssertEqual(Set(heights.prefix(3)).count, 1, "the platform's own: \(heights)")
            XCTAssertEqual(Set(heights.suffix(3)).count, 1, "with a box and padding: \(heights)")
        }
    }

    /// A see-through button draws its outline alone: nothing inside it, neither a fill nor a shadow.
    func testASeeThroughButtonDrawsOnlyItsOutline() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button("Quiet")
                        .background(Color(red: 0, green: 0, blue: 0, opacity: 0))
                        .stroke(Color(hex: 0xFFFFFF))
                        .lineWidth(2)
                        .shape(.roundedRectangle(8))
                        .padding(horizontal: 16, vertical: 11)
                }
            }
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            host.layOut()
            let height = button.frame.height

            let (edge, inside) = try (XCTUnwrap(button.pixels(at: [(0.5, height / 2)]).first),
                                      XCTUnwrap(button.pixels(at: [(6, height / 2)]).first))
            XCTAssertTrue(near(edge, 0xFFFF_FFFF), "its outline: \(String(edge, radix: 16))")
            XCTAssertEqual(inside >> 24, 0, "nothing inside: \(String(inside, radix: 16))")
        }
    }

    /// A wide button's picture stands beside its words in its middle, as a narrow one's does: the two are centered
    /// together, never laid from its leading edge.
    func testAWideButtonsPictureStandsBesideItsWordsInItsMiddle() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { Button(label: { Label("Media", icon: "test_dot.png") }).alignment(horizontal: .fill) }
            }
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let picture = try XCTUnwrap(button.picture?.widget)
            let words = try XCTUnwrap(button.captionLabel.map { GTKWidget($0) })
            host.settle { button.frame.width > 200 }

            var (left, right) = (graphene_rect_t(), graphene_rect_t())
            XCTAssertNotEqual(gtk_widget_compute_bounds(picture, button.widget, &left), 0)
            XCTAssertNotEqual(gtk_widget_compute_bounds(words, button.widget, &right), 0)
            let middle = Double(left.origin.x + right.origin.x + right.size.width) / 2
            let room = Double(gtk_widget_get_width(button.widget))
            XCTAssertEqual(middle, room / 2, accuracy: 1, "the picture \(left) and the words \(right) across \(room)")
        }
    }

    /// A button with a picture is named by its words, shown or out of sight: no label GTK made for its words before
    /// the picture came still names it.
    func testAButtonWithAPictureIsNamedByItsWords() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button(label: { Label("Media", icon: "test_dot.png") }).shows(.iconOnly)
                    Button(label: { Label("Layout", icon: "test_dot.png") })
                }
            }
            let buttons = host.views(GTKButtonView.self)
            XCTAssertEqual(buttons.count, 2)
            for button in buttons {
                XCTAssertEqual(
                    gtk_test_accessible_has_relation(button.widget.opaque, GTK_ACCESSIBLE_RELATION_LABELLED_BY), 0,
                    "no label let go names \(button.text)")
            }
            let alone = stateui_test_accessible_property_is_words(
                UnsafeMutableRawPointer(buttons[0].widget.opaque), Int32(GTK_ACCESSIBLE_PROPERTY_LABEL.rawValue), "Media")
            XCTAssertNil(alone.map { String(cString: $0) }, "the picture alone named by its words out of sight")
            g_free(alone)
        }
    }

    /// A split button's action is named by its words: libadwaita names the split's main part by the split itself, so
    /// the split says them - its words, its words written anew, or the element's label where it says one.
    /// Design: docs/design/platforms/gtk/controls.md#what-assistive-technology-meets
    func testASplitsActionIsNamedByItsWords() {
        onUIThread {
            let words = State(wrappedValue: "Export")
            let host = GTKRuntime.running {
                VStack {
                    Button(words.projectedValue) {}.menu { Button("As PDF") {} }
                    Button("Save") {}.menu { Button("Save as") {} }.accessibilityLabel("Save the file")
                }
            }
            let splits = host.views(GTKButtonView.self).filter { $0.opening == .arrow }
            XCTAssertEqual(splits.count, 2)
            @MainActor func failure(_ split: GTKButtonView, _ expected: String) -> String? {
                let said = stateui_test_accessible_property_is_words(
                    UnsafeMutableRawPointer(split.widget.opaque), Int32(GTK_ACCESSIBLE_PROPERTY_LABEL.rawValue), expected)
                defer { g_free(said) }
                return said.map { String(cString: $0) }
            }
            XCTAssertNil(failure(splits[0], "Export"), "named by its words")
            XCTAssertNil(failure(splits[1], "Save the file"), "named by the element's label")

            words.wrappedValue = "Export all"
            host.settle { failure(splits[0], "Export all") == nil }
            XCTAssertNil(failure(splits[0], "Export all"), "named by its words written anew")
        }
    }

    /// A button the tree says nothing of stands as the platform's own.
    func testAButtonWithNothingSaidIsThePlatformsOwn() throws {
        try onUIThread {
            let host = GTKRuntime.running { VStack { Button("Plain") } }
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let label = try XCTUnwrap(button.captionLabel)

            XCTAssertEqual(gtk_label_get_attributes(label).map(\.kinds) ?? [], [])
            XCTAssertFalse(GTKTestHost.classes(of: button.widget).contains { $0.hasPrefix("stateui-") })
        }
    }

    /// A platform icon in a square of a written size shows as large in a button as in an image of that size.
    func testAnIconInASquareIsAsLargeInAButtonAsInAnImage() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button(label: { Label("Info", icon: .info).iconSize(14) }).shows(.iconOnly).textColor(Color(hex: 0xFF0000))
                        .alignment(horizontal: .start)
                    Image(.info).width(14).height(14).alignment(horizontal: .start)
                }
            }
            host.layOut()
            let button = try XCTUnwrap(host.views(GTKButtonView.self).first)
            let image = try XCTUnwrap(host.views(GTKImageView.self).first)
            let red = { (pixel: UInt32) in pixel >> 16 & 0xFF > 0xC0 && pixel >> 8 & 0xFF < 0x60 }
            let (inButton, inImage) = (Self.inkWidth(of: button, red), Self.inkWidth(of: image) { _ in true })

            // An icon theme draws its glyph narrower than its square - 14 of 14 here, 10 of 14 in CI's container.
            XCTAssertGreaterThan(inImage, 14 / 2, "the probe reads the glyph: more than half its square")
            XCTAssertEqual(inButton, inImage, accuracy: 1, "button \(inButton), image \(inImage)")
        }
    }

    /// The width of the columns `view` draws opaque `ink` in.
    @MainActor
    private static func inkWidth(of view: GTKView, _ ink: (UInt32) -> Bool) -> Int {
        let (width, height) = (Int(gtk_widget_get_width(view.widget)), Int(gtk_widget_get_height(view.widget)))
        var points: [(Double, Double)] = []
        for y in 0..<height { for x in 0..<width { points.append((Double(x), Double(y))) } }
        let columns = zip(points, view.pixels(at: points)).filter { $1 >> 24 > 0x80 && ink($1) }.map { Int($0.0.0) }
        return (columns.max() ?? 0) - (columns.min() ?? 0) + (columns.isEmpty ? 0 : 1)
    }

    /// A caption beginning with an exclamation mark is another caption, never a disabled entry.
    func testACaptionsExclamationMarkIsNotDisablement() throws {
        try onUIThread {
            let available = State(wrappedValue: false)
            var heard = 0
            let driver = GTKDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                Text("Draft").contextMenu {
                    Button(available.wrappedValue ? "!Run" : "Run") {
                        heard += 1
                    }
                    .isEnabled(available.wrappedValue)
                    .id("run")
                }.id("draft")
            }
            defer { driver.close() }
            let view = try XCTUnwrap(
                (tree.root?.first(id: .named("draft"))?.native as? GTKElement)?.view)
            let old = try XCTUnwrap(view.contextMenu?.menu)
            available.wrappedValue = true
            driver.turn()

            let current = try XCTUnwrap(view.contextMenu?.menu)
            XCTAssertFalse(old === current, "a different menu compared equal")
            let name = try XCTUnwrap(current.items.keys.first)
            _ = gtk_widget_activate_action_variant(
                view.widget, current.group + "." + name, nil)
            driver.turn()
            XCTAssertEqual(heard, 1, "the enabled command was still disabled")
        }
    }
}

private extension OpaquePointer {
    /// The types of a Pango attribute list's attributes.
    var kinds: [UInt32] {
        let first = pango_attr_list_get_attributes(self)
        var kinds: [UInt32] = []
        var each = first
        while let node = each {
            kinds.append(node.pointee.data.assumingMemoryBound(to: PangoAttribute.self).pointee.klass.pointee.type.rawValue)
            each = node.pointee.next
        }
        g_slist_free_full(first) { pango_attribute_destroy($0?.assumingMemoryBound(to: PangoAttribute.self)) }
        return kinds
    }
}
