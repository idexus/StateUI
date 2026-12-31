// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) import StateUI
@testable import StateUIAppKit
import XCTest

/// Words nobody chooses on a bar as AppKit holds them: a glyph before the words, which alone say them.
@MainActor
final class AppKitBarLabelTests: XCTestCase {
    func testSidebarStatusHasRoomAroundBothLabels() throws {
        let host = AppKitRuntime.running(reducesMotion: true) {
            SidebarView {
                Text("Menu").toolbar(.bottom) {
                    Text("Version").placement(at: .start)
                    Text("Desktop")
                }
            } detail: {
                Text("Detail").toolbar(.bottom) { Button("Save") {} }
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 1200, height: 800))
        window.layoutIfNeeded()
        let bars = host.nativeViews(AppKitFootBar.self).filter { $0.showsAnything }
        XCTAssertEqual(bars.count, 2)
        let bar = try XCTUnwrap(bars.first { Self.labels(in: $0.toolbar).count == 2 })
        bar.layoutSubtreeIfNeeded()
        let labels = Self.labels(in: bar.toolbar).map { bar.convert($0.bounds, from: $0) }
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(labels.map(\.minX).min()), 14)
        XCTAssertGreaterThanOrEqual(bar.bounds.width - (try XCTUnwrap(labels.map(\.maxX).max())), 14)
        for label in labels {
            XCTAssertGreaterThanOrEqual(label.minY, 8)
            XCTAssertGreaterThanOrEqual(bar.bounds.height - label.maxY, 8)
        }
        for pane in bars { XCTAssertEqual(pane.frame.height, bar.frame.height, accuracy: 0.5) }
    }

    /// A LABEL'S PICTURE IS A GLYPH WHATEVER ITS IMAGE'S OWN SIZE: two labels whose images differ in size fit alike, as
    /// tall as a glyph; a wide picture keeps its shape, a glyph tall.
    func testALabelsPictureIsAGlyphWhateverItsImagesSize() {
        let large = AppKitBarLabel("Saved", image: NSImage(size: NSSize(width: 50, height: 50)))
        let small = AppKitBarLabel("Saved", image: NSImage(size: NSSize(width: 12, height: 12)))
        XCTAssertEqual(large.fittingSize, small.fittingSize, "the image's own size does not reach the bar")
        XCTAssertLessThanOrEqual(large.fittingSize.height, NSImage.glyphHeight)

        let wide = AppKitBarLabel("Saved", image: NSImage(size: NSSize(width: 40, height: 20)))
        XCTAssertEqual(wide.picture.intrinsicContentSize,
                       NSSize(width: 2 * NSImage.glyphHeight, height: NSImage.glyphHeight), "its shape kept")
    }

    /// ON A PAGE, A LABEL WITH A LARGE PICTURE STANDS INSIDE ITS BAR: at the page's foot within the thin bar, on the
    /// window's bar as small as there.
    func testALabelWithALargePictureStandsInsideItsBar() throws {
        let large = ImageSource.bytes(Self.png(side: 64))
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar { Label("Synced", icon: large) }
                    .toolbar(.bottom) { Label("Saved", icon: large) }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let controller = try XCTUnwrap(host.windowsForTesting.first)
        let window = try XCTUnwrap(controller.window)
        window.layoutIfNeeded()

        let foot = try XCTUnwrap(window.contentView.flatMap(Self.bottomToolbar))
        let footLabel = try XCTUnwrap(Self.label(in: foot), "the foot's label")
        XCTAssertNotNil(footLabel.picture.image, "the picture was found")
        let placed = footLabel.convert(footLabel.bounds, to: foot)
        XCTAssertTrue(foot.bounds.contains(placed), "\(placed) inside the foot's \(foot.bounds)")

        let barLabel = try XCTUnwrap(controller.toolbarForTesting.toolbar.items.lazy
            .compactMap { $0.view as? AppKitBarLabel }.first, "the window bar's label")
        XCTAssertNotNil(barLabel.picture.image, "the picture was found")
        XCTAssertLessThanOrEqual(barLabel.fittingSize.height, NSImage.glyphHeight)
    }

    /// WORDS LONGER THAN THE FOOT'S ROOM STAND BESIDE ITS ACTIONS, NOT UNDER THEM: the last words take the room the
    /// actions and the words before them leave and end short there - their whole words still said - while the words
    /// before them and their picture stand whole.
    func testWordsLongerThanTheFootsRoomStandBesideItsActions() throws {
        let long = String(repeating: "Synced every file in the list to the server ", count: 3)
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar(.bottom) {
                        Label("2 recent files", icon: .bytes(Self.png(side: 64))).placement(at: .start)
                        Text(long).placement(at: .start)
                        Button("Save") {}
                        Button("Export") {}.placement(at: .overflow)
                    }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.layoutIfNeeded()
        let foot = try XCTUnwrap(window.contentView.flatMap(Self.bottomToolbar))
        foot.layoutSubtreeIfNeeded()

        let labels = Self.labels(in: foot)
        XCTAssertEqual(labels.map(\.words.stringValue), ["2 recent files", long], "their whole words said")
        let (first, last) = (try XCTUnwrap(labels.first), try XCTUnwrap(labels.last))
        let more = try XCTUnwrap(Self.control(titled: nil, identified: AppKitBottomToolbar.more, in: foot))
        let save = try XCTUnwrap(Self.control(titled: "Save", in: foot))
        let placed = { (view: NSView) in view.convert(view.bounds, to: foot) }

        XCTAssertLessThanOrEqual(placed(first).maxX, placed(last).minX, "the words one after the other")
        XCTAssertLessThanOrEqual(placed(last).maxX, placed(save).minX, "\(placed(last)) beside Save, not under it")
        XCTAssertLessThanOrEqual(placed(save).maxX, placed(more).minX)
        XCTAssertTrue(foot.bounds.contains(placed(first)) && foot.bounds.contains(placed(more)), "inside the foot")

        XCTAssertEqual(first.frame.width, first.fittingSize.width, "the words before stand whole")
        XCTAssertEqual(first.picture.frame.size, first.picture.intrinsicContentSize, "the picture whole")
        XCTAssertLessThan(last.words.frame.width, last.words.intrinsicContentSize.width, "the last words end short")
        XCTAssertGreaterThan(last.words.frame.width, 0)
        XCTAssertEqual(last.words.lineBreakMode, .byTruncatingTail, "ending in an ellipsis, not cut")
    }

    /// A PLATFORM'S SYMBOL STAYS SHOWN: a label's glyph still draws a symbol whole.
    func testAPlatformsSymbolStaysShown() {
        let symbol = NSImage(systemSymbolName: "square.and.arrow.up", accessibilityDescription: nil)
        let label = AppKitBarLabel("Shared", image: symbol)
        label.frame.size = label.fittingSize
        label.layoutSubtreeIfNeeded()
        XCTAssertFalse(label.picture.isHidden)
        XCTAssertGreaterThan(label.picture.frame.width, 0)
        XCTAssertGreaterThan(label.picture.frame.height, 0)
    }

    /// A LABEL IS SAID BY ITS WORDS ALONE: assistive technology finds its words under it, with a picture as without,
    /// and no nameless picture beside them.
    func testALabelIsSaidByItsWordsAlone() {
        for image in [NSImage(size: NSSize(width: 50, height: 50)), nil] {
            let label = AppKitBarLabel("Saved", image: image)
            let children = NSAccessibility.unignoredChildren(from: label.accessibilityChildren() ?? [])
            let said = children.compactMap { $0 as? NSAccessibilityProtocol }
            XCTAssertEqual(said.map { $0.accessibilityRole() }, [NSAccessibility.Role.staticText], "its words alone")
            XCTAssertEqual(said.first?.accessibilityValue() as? String, "Saved")
        }
    }

    /// The bar at the foot of the window's page, where it shows anything.
    private static func bottomToolbar(_ view: NSView) -> AppKitBottomToolbar? {
        if let bar = view as? AppKitFootBar, bar.showsAnything { return bar.toolbar }
        return view.subviews.lazy.compactMap(bottomToolbar).first
    }

    /// The first control under `view` whose tip says `title`, or which `identified` names.
    private static func control(
        titled title: String?, identified: NSUserInterfaceItemIdentifier? = nil, in view: NSView
    ) -> NSView? {
        if let control = view as? NSControl, title.map({ control.toolTip == $0 }) ?? (control.identifier == identified) {
            return control
        }
        return view.subviews.lazy.compactMap { control(titled: title, identified: identified, in: $0) }.first
    }

    /// The labels under `view`, in the order they stand.
    private static func labels(in view: NSView) -> [AppKitBarLabel] {
        if let label = view as? AppKitBarLabel { return [label] }
        return view.subviews.flatMap(labels(in:))
    }

    /// The first label under `view`.
    private static func label(in view: NSView) -> AppKitBarLabel? {
        if let label = view as? AppKitBarLabel { return label }
        return view.subviews.lazy.compactMap(label).first
    }

    /// A PNG `side` pixels square, which AppKit reads at a point a pixel.
    private static func png(side: Int) -> [UInt8] {
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        return Array(bitmap?.representation(using: .png, properties: [:]) ?? Data())
    }
}
