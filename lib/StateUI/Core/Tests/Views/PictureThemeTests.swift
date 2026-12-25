// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
import XCTest

/// A page with a picture on every member that takes one: an image, a button's, a toggle's two, a menu's and its
/// entries', a label's, its bar's and its own.
private struct PicturesPage: View {
    var body: some View {
        VStack {
            Image("photo.png")
            Button {} label: { Label("Save", icon: "save.png") }
            Toggle(isOn: true) { Label("Lock", icon: "locked.png") }.offIcon("unlocked.png").kind(.button)
            Menu {
                Button {} label: { Label("Up", icon: "up.png") }
                Toggle(isOn: false) { Label("Pinned", icon: "pin.png") }
                Menu {
                    Button("Down") {}
                } label: {
                    Label("More", icon: "more.png")
                }
            } label: {
                Label("Sort", icon: "sort.png")
            }
            Label("Home", icon: "home.png")
            Text("Row").contextMenu { Button {} label: { Label("Copy", icon: "copy.png") } }
        }
        .pageIcon("page.png")
        .toolbar {
            Button {} label: { Label("Add", icon: "add.png") }
            Toggle(isOn: false) { Label("Grid", icon: "grid_on.png") }.offIcon("grid_off.png")
            Menu {
                Button {} label: { Label("Open", icon: "open.png") }
            } label: {
                Label("File", icon: "file.png")
            }
            Label("Saved", icon: "saved.png")
        }
        .menuBar { Menu("Edit") { Button {} label: { Label("Undo", icon: "undo.png") } } }
    }
}

/// A picture's file stands on a node with its dark file's, and reaches a host as one name whatever road it takes.
/// Design: docs/design/types/color-and-theme.md#pictures-for-each-theme
@MainActor
final class PictureThemeTests: XCTestCase {
    /// NO PAIR REACHES A HOST: every picture a page says - in its content, on its bar, in its menus - crosses as one
    /// file's name in the light theme and as its dark file's in the dark one.
    func testEveryPictureCrossesAsOneNameInEitherTheme() {
        for theme in [Theme.light, .dark] {
            withTheme(theme) {
                let patch = Renders().settled(PicturesPage().node)
                var names: [String] = []
                for element in patch.subtree {
                    for (key, value) in element.properties {
                        XCTAssertFalse(value.isThemed, "\(theme): \(element.type.name).\(key.name) reaches a host as a pair")
                        if case .string(let name) = value, name.hasSuffix(".png") { names.append(name) }
                    }
                }
                XCTAssertGreaterThanOrEqual(names.count, 14, "\(theme): the pictures said, found: \(names.sorted())")
                for name in names {
                    XCTAssertEqual(ImageSource.plain(ofTwin: name) != nil, theme == .dark, "\(theme): \(name)")
                }
            }
        }
    }
}
