// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CGTKTesting
import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) @testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

@MainActor
final class GTKImageViewTests: XCTestCase {
    /// The test's wide picture is an SVG, 40 by 20, of one color.
    private static let wide: UInt32 = 0xFF33_6699

    /// An SVG is asked for by its PNG name, found, and drawn at the size it declares, in its color.
    func testAnSVGAskedForByItsPNGNameIsDrawnAtItsOwnSize() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { Image("test_wide.png") }
                    .alignment(horizontal: .start, vertical: .top)
            }
            let image = try XCTUnwrap(host.views(GTKImageView.self).first)
            XCTAssertTrue(image.found)
            host.settle { image.frame.width == 40 }

            XCTAssertTrue(image.frame == (0, 0, 40, 20), "\(image.frame)")
            XCTAssertEqual(image.pixels(at: [(20, 10)]), [Self.wide])
        }
    }

    /// A bitmap is its own size, however much room its layout offers.
    func testABitmapIsItsOwnSize() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { Image("test_dot.png") }
                    .alignment(horizontal: .start, vertical: .top)
            }
            let image = try XCTUnwrap(host.views(GTKImageView.self).first)
            host.settle { image.frame.width == 6 }

            XCTAssertTrue(image.frame == (0, 0, 6, 4), "\(image.frame)")
            XCTAssertEqual(image.pixels(at: [(3, 2)]), [0xFFCC_3300])
        }
    }

    /// A picture read after its layouts were measured tells every layout above it, which grows around it.
    func testAPictureReadLateResizesTheLayoutsAboveIt() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { HStack { Image("test_dot.png") } }
                    .alignment(horizontal: .start, vertical: .top)
            }
            let row = try XCTUnwrap(host.views(GTKStackView.self).last)
            host.settle { row.frame.width == 6 }

            XCTAssertTrue(row.frame == (0, 0, 6, 4), "\(row.frame)")
        }
    }

    /// Fitted, a wide picture is drawn whole across its room, with bands above and below.
    func testAFittedPictureIsDrawnWhole() throws {
        let colors = try drawn(.fit, width: 30, height: 30, at: [(15, 15), (15, 3), (15, 27)])
        XCTAssertEqual(colors, [Self.wide, 0, 0])
    }

    /// Filling, a wide picture covers its room, its sides cut off.
    func testAFillingPictureCoversItsRoom() throws {
        let colors = try drawn(.fill, width: 30, height: 30, at: [(1, 1), (15, 15), (28, 28)])
        XCTAssertEqual(colors, [Self.wide, Self.wide, Self.wide])
    }

    /// Stretched, a picture covers all of its room, whatever its own proportions.
    func testAStretchedPictureCoversItsRoom() throws {
        let colors = try drawn(.stretch, width: 30, height: 30, at: [(1, 1), (15, 28), (28, 1)])
        XCTAssertEqual(colors, [Self.wide, Self.wide, Self.wide])
    }

    /// Centered, a picture is drawn at its own size in the middle of its room.
    func testACenteredPictureIsDrawnAtItsOwnSize() throws {
        let colors = try drawn(.center, width: 60, height: 60, at: [(30, 30), (12, 22), (5, 30), (30, 15)])
        XCTAssertEqual(colors, [Self.wide, Self.wide, 0, 0])
    }

    /// SVGs a second window shows cost it little: the pictures of the first window, shown again in another, add
    /// megabytes, each read at the size it stands at.
    func testASecondWindowShowingSVGsCostsLittle() throws {
        try onUIThread {
            let host = GTKRuntime.running(application: { PicturesApplication() })
            let open = try XCTUnwrap(host.views(GTKButtonView.self).first { $0.text == "Open" })
            host.settle { host.views(GTKImageView.self).allSatisfy { $0.frame.width > 0 } }
            let before = Self.privateBytes()

            open.click()
            host.settle { host.windows.count == 2 && host.views(GTKImageView.self).allSatisfy { $0.frame.width > 0 } }
            GTKTestHost.pump(0.5)
            let grown = Self.privateBytes() - before

            XCTAssertEqual(host.windows.count, 2)
            XCTAssertEqual(host.views(GTKImageView.self).count, 34)
            XCTAssertLessThan(grown, 200 << 20, "the second window took \(grown >> 20) MB")
        }
    }

    /// The bytes this process holds of its own: its private pages, clean and dirty.
    private static func privateBytes() -> Int {
        var contents: UnsafeMutablePointer<CChar>?
        guard g_file_get_contents("/proc/self/smaps_rollup", &contents, nil, nil) != 0, let contents else { return 0 }
        defer { g_free(contents) }
        let kilobytes = String(cString: contents).split(separator: "\n").reduce(0) { sum, line in
            let fields = line.split(separator: " ", omittingEmptySubsequences: true)
            guard fields.count == 3, fields[0] == "Private_Clean:" || fields[0] == "Private_Dirty:" else { return sum }
            return sum + (Int(fields[1]) ?? 0)
        }
        return kilobytes << 10
    }

    /// A picture the application does not have is found missing, and said so.
    func testAMissingPictureIsSaidMissing() throws {
        try onUIThread {
            let host = GTKRuntime.running { VStack { Image("nowhere.png") } }

            XCTAssertEqual(try XCTUnwrap(host.views(GTKImageView.self).first).found, false)
        }
    }

    /// A picture is met as an image, by the words the author gives it, none where it gives none; one hidden from a
    /// screen reader, named or not, is presented in no role. The panel drawing it is what assistive technology
    /// meets - nothing stands inside it.
    func testAPictureHiddenFromAScreenReaderIsMetByNone() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Image(.home).accessibilityPresence(.hidden)
                    Image(.share).accessibilityLabel("Share")
                    Image(.home)
                    Image(.share).accessibilityLabel("Share").accessibilityPresence(.hidden)
                }
            }
            let images = host.views(GTKImageView.self)
            XCTAssertEqual(images.count, 4)
            XCTAssertNil(gtk_widget_get_first_child(images[0].widget), "the panel draws the picture itself")

            XCTAssertEqual(images.map { gtk_accessible_get_accessible_role($0.widget.opaque) }, [
                GTK_ACCESSIBLE_ROLE_NONE, GTK_ACCESSIBLE_ROLE_IMG, GTK_ACCESSIBLE_ROLE_IMG, GTK_ACCESSIBLE_ROLE_NONE,
            ])
            // GTK's check answers nothing where the accessible holds the words, else what it holds.
            let named = stateui_test_accessible_property_is_words(
                UnsafeMutableRawPointer(images[1].widget.opaque), Int32(GTK_ACCESSIBLE_PROPERTY_LABEL.rawValue), "Share")
            XCTAssertNil(named, "named by the author's words")
            g_free(named)
            XCTAssertEqual(gtk_test_accessible_has_property(images[2].widget.opaque, GTK_ACCESSIBLE_PROPERTY_LABEL), 0)
        }
    }

    /// Every icon stands in Adwaita, which holds the fewest of the themes: what it has no icon of, the host brings.
    func testEveryIconStandsInAdwaita() {
        onUIThread {
            _ = GTKRuntime.running { VStack { Text("Icons") } }
            let theme = gtk_icon_theme_new()!
            defer { g_object_unref(UnsafeMutableRawPointer(theme)) }
            gtk_icon_theme_set_theme_name(theme, "Adwaita")
            for icon in PlatformIcon.allCases {
                let name = icon.name(in: theme)
                XCTAssertNotEqual(gtk_icon_theme_has_icon(theme, name), 0, "no \(name) for \(icon)")
            }
        }
    }

    /// An icon no theme is bound to hold - a heart, a split's panes - stands where the theme holds none of it: the
    /// host brings its own, found by the name it gives it.
    func testAnIconNoThemeIsBoundToHoldIsTheHostsWhereTheThemeHasNone() {
        onUIThread {
            _ = GTKRuntime.running { VStack { Text("Icons") } }
            let theme = gtk_icon_theme_new()!
            defer { g_object_unref(UnsafeMutableRawPointer(theme)) }
            gtk_icon_theme_set_theme_name(theme, "StateUI-none")
            var nowhere: [UnsafePointer<CChar>?] = [nil]
            gtk_icon_theme_set_search_path(theme, &nowhere)
            for icon in [PlatformIcon.heart, .splitRight, .splitDown] {
                let name = icon.name(in: theme)
                XCTAssertTrue(name.hasPrefix("stateui-"), "\(icon): the host's own, not \(name)")
                XCTAssertNotEqual(gtk_icon_theme_has_icon(theme, name), 0, "\(icon) found by \(name)")
            }
        }
    }

    /// Every icon is one the theme holds, by its symbolic name.
    func testEveryIconIsTheThemes() throws {
        try onUIThread {
            let host = GTKRuntime.running { VStack { Text("Icons") } }
            let text = try XCTUnwrap(host.views(GTKTextualView.self).first)
            let theme = gtk_icon_theme_get_for_display(gtk_widget_get_display(text.widget))
            for icon in PlatformIcon.allCases {
                let name = icon.name(in: theme)
                XCTAssertNotEqual(gtk_icon_theme_has_icon(theme, name), 0, "no \(name) for \(icon)")
            }
        }
    }

    func testTheOpenShackleExtendsBeyondTheLockBody() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { Image(.unlock).width(40).height(40).accessibilityLabel("Open") }
                    .alignment(horizontal: .start, vertical: .top)
            }
            let image = try XCTUnwrap(host.views(GTKImageView.self).first)
            host.settle { image.frame.width == 40 }
            let side = 40
            let points = [side / 4, side * 3 / 4].flatMap { y in
                (0..<side).map { x in (Double(x), Double(y)) }
            }
            let ink = image.pixels(at: points).map { $0 >> 24 > 0x80 }
            let tip = try XCTUnwrap(ink.prefix(side).lastIndex(of: true))
            let body = try XCTUnwrap(ink.suffix(side).lastIndex(of: true)) - side
            XCTAssertGreaterThan(tip - body, side / 6)
        }
    }

    /// An icon is the theme's symbolic one, filling its room in the color of the words around it.
    func testAnIconIsDrawnInTheWordsColor() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { Image(.add).width(32).height(32) }
                    .alignment(horizontal: .start, vertical: .top)
            }
            let image = try XCTUnwrap(host.views(GTKImageView.self).first)
            host.settle { image.frame.width == 32 }

            var color = GdkRGBA()
            gtk_widget_get_color(image.widget, &color)
            Self.assertDrawn(image, in: [color.red, color.green, color.blue])
        }
    }

    /// An icon given a tint is drawn in it and, the tint taken away, in the words' color again.
    func testAnIconsTintTakenAwayLeavesTheWordsColor() throws {
        try onUIThread {
            let tinted = State(wrappedValue: true)
            let host = GTKRuntime.running {
                VStack {
                    let icon = Image(.add)
                    (tinted.wrappedValue ? icon.tint(Color(hex: 0xFF0000)) : icon).width(32).height(32)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let image = try XCTUnwrap(host.views(GTKImageView.self).first)
            host.settle { image.frame.width == 32 }
            Self.assertDrawn(image, in: [1, 0, 0], "in its tint")

            tinted.wrappedValue = false
            host.runtime.pump.turn()
            var color = GdkRGBA()
            gtk_widget_get_color(image.widget, &color)
            Self.assertDrawn(image, in: [color.red, color.green, color.blue], "the words' color again")
        }
    }

    /// Asserts the icon `image` draws in its 32-point room is drawn in `color`, red, green and blue from 0 to 1: its
    /// lines are thin, so its most opaque pixel among a grid's, a pixel apart, is read.
    private static func assertDrawn(
        _ image: GTKImageView, in color: [Float], _ message: String = "", line: UInt = #line
    ) {
        var points: [(Double, Double)] = []
        for y in 0..<32 { for x in 0..<32 { points.append((Double(x), Double(y))) } }
        let drawn = image.pixels(at: points).max { $0 >> 24 < $1 >> 24 } ?? 0
        let alpha = Double(drawn >> 24)
        XCTAssertGreaterThan(alpha, 0, "the icon is drawn \(message)", line: line)
        // The pixel is premultiplied: each channel over its alpha is the color's own.
        for (shift, channel) in zip([16, 8, 0], color) {
            let own = Double(drawn >> UInt32(shift) & 0xFF) / max(alpha, 1)
            XCTAssertEqual(own, Double(channel), accuracy: 0.03, "\(String(drawn, radix: 16)) \(message)", line: line)
        }
    }

    /// A button's icon, with its words or alone, is drawn in the color written for the words.
    func testAButtonsIconTakesTheWordsWrittenColor() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button(label: { Label("Share", icon: .share) }).textColor(Color(hex: 0xFF0000))
                    Button().setValue(IconElementContract.icon, .settings).textColor(Color(hex: 0xFF0000))
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let buttons = host.views(GTKButtonView.self)
            host.settle { buttons.allSatisfy { ($0.picture?.frame.width ?? 0) > 0 } }

            for button in buttons {
                let picture = try XCTUnwrap(button.picture)
                var points: [(Double, Double)] = []
                for y in 0..<Int(picture.frame.height) { for x in 0..<Int(picture.frame.width) { points.append((Double(x), Double(y))) } }
                let drawn = picture.pixels(at: points).max { $0 >> 24 < $1 >> 24 } ?? 0
                let alpha = Double(drawn >> 24)
                XCTAssertGreaterThan(alpha, 0, "the icon is drawn")
                XCTAssertEqual(Double(drawn >> 16 & 0xFF) / max(alpha, 1), 1, accuracy: 0.03, String(drawn, radix: 16))
                XCTAssertEqual(Double(drawn & 0xFF) / max(alpha, 1), 0, accuracy: 0.03, String(drawn, radix: 16))
            }
        }
    }

    /// The colors at `points` of the test's wide picture drawn as `aspect` says in a room `width` by `height`,
    /// read from the layout holding it, from the room's corner.
    private func drawn(
        _ aspect: ContentMode, width: Double, height: Double, at points: [(Double, Double)]
    ) throws -> [UInt32] {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { Image("test_wide.png").contentMode(aspect).width(width).height(height) }
                    .alignment(horizontal: .start, vertical: .top)
            }
            let stack = try XCTUnwrap(host.views(GTKStackView.self).first)
            host.settle { stack.pixels(at: [(width / 2, height / 2)]) == [Self.wide] }
            return stack.pixels(at: points)
        }
    }

    /// A PICTURE THAT ARRIVES IS PLACED AGAIN BY THE LAYOUT MEASURING IT, with no patch behind it: told to its view
    /// as a late file is, it stands the words after it right of its width.
    /// Design: docs/design/host/layout.md#a-view-its-toolkit-sized-anew
    func testAPictureThatArrivesIsPlacedAgainByTheLayoutMeasuringIt() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                Layout([0, 1], parameters: State(wrappedValue: 0.0).projectedValue) { index in
                    if index == 0 { Image("nowhere.png") } else { Text("after") }
                } placements: { context, _ in
                    var across = 0.0
                    return context.subviews.map { view in
                        let size = view.sizeThatFits()
                        defer { across += size.width }
                        return Placement(Rect(x: across, y: 0, width: size.width, height: size.height))
                    }
                }
            }
            defer { host.finish() }
            let picture = try XCTUnwrap(host.views(GTKImageView.self).first)
            let layout = try XCTUnwrap(host.runtime.tree.root?.first(type: .layout))
            // Where the layout's program puts the words: after the picture, as wide as it measured.
            let words = { layout.placements?.places.last?.bounds.x ?? -1 }
            host.settle { words() == 0 }
            XCTAssertEqual(words(), 0, "no picture yet: the words stand where the row begins")

            picture.apply(picture: HostPicture("test_wide.png", dark: false), aspect: .fit)
            host.settle { words() > 0 }
            XCTAssertEqual(words(), 40, accuracy: 0.5, "placed by the size the picture arrived at")
        }
    }
}

/// An application whose first window shows a run of SVGs and opens a second window showing them again.
private struct PicturesApplication: Application {
    var body: some Scene { PicturesScene() }
}

private struct PicturesScene: Scene {
    var body: some Scene {
        WindowGroup { PicturesPage(opens: true) }
        Window(WindowKind("pictures.again")) { PicturesPage(opens: false) }
    }
}

private struct PicturesPage: View {
    let opens: Bool

    @Environment(\.application) private var application

    var body: some View {
        let application = self.application
        return VStack {
            if opens {
                Button("Open", policy: .ignoreWhileRunning) { try await application.openWindow(WindowKind("pictures.again")) }
            }
            ForEach(0..<17) { _ in
                Image("test_wide.svg").width(177).height(248)
            }
        }
    }
}
