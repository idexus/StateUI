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
            Button("Save") {}.icon("save.png")
            Toggle("Lock", isOn: true).kind(.button).icon(on: "locked.png", off: "unlocked.png")
            Menu("Sort") {
                Button("Up") {}.icon("up.png")
                Toggle("Pinned", isOn: false).icon("pin.png")
                Menu("More") { Button("Down") {} }.icon("more.png")
            }
            .icon("sort.png")
            Label("Home", icon: "home.png")
            Text("Row").contextMenu { Button("Copy") {}.icon("copy.png") }
        }
        .pageIcon("page.png")
        .toolbar {
            Button("Add") {}.icon("add.png")
            Toggle("Grid", isOn: false).icon(on: "grid_on.png", off: "grid_off.png")
            Menu("File") { Button("Open") {}.icon("open.png") }.icon("file.png")
            Label("Saved", icon: "saved.png")
        }
        .menuBar { Menu("Edit") { Button("Undo") {}.icon("undo.png") } }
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
                    for (key, value) in element.properties ?? [:] {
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
