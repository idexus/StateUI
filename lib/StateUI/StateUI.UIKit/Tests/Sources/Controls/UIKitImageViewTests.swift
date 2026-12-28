// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIApple
import XCTest

/// A picture is read from the application's images and measured in points.
@MainActor
final class UIKitImageViewTests: XCTestCase {
    /// A picture with frames runs them where its view says nothing, stands where it is told to, and runs again
    /// from the frame it stood on; a still picture has none to run, and a picture keeps its name all the while.
    func testAPictureWithFramesRunsThemUnlessItIsToldToStand() throws {
        let runs = State(wrappedValue: true)
        let host = UIKitRuntime.running {
            VStack {
                Image("test_turning.gif")
                Image("test_turning.gif").isAnimating(runs.projectedValue)
                Image("test_dot.png")
            }
        }
        defer { host.finish() }
        host.layOut()
        let images = host.views(UIKitImageView.self)
        XCTAssertEqual(images.count, 3)
        let (unsaid, told, still) = (images[0], images[1], images[2])
        XCTAssertTrue(unsaid.isAnimating, "nothing said: its frames run")
        XCTAssertGreaterThan(unsaid.animationImages?.count ?? 0, 1, "the picture's own frames")
        XCTAssertTrue(told.isAnimating, "told to run")
        XCTAssertFalse(still.isAnimating, "a still picture has none to run")

        runs.wrappedValue = false
        host.settle { !told.isAnimating }
        XCTAssertFalse(told.isAnimating, "told to stand")
        let stood = try XCTUnwrap(told.image)
        XCTAssertTrue(told.animationImages?.contains(stood) == true, "on one of its frames")
        XCTAssertEqual(stood.accessibilityIdentifier, unsaid.image?.accessibilityIdentifier, "named as its picture")

        runs.wrappedValue = true
        host.settle { told.isAnimating }
        XCTAssertTrue(told.isAnimating, "running again")
        XCTAssertTrue(told.animationImages?.first === stood, "from the frame it stood on")
    }

    /// An SVG of 40 by 20 points, drawn three times over; a PNG of 6 by 4 pixels kept at a pixel a point; a name
    /// with no picture, which takes no room.
    @MainActor
    func testAPictureIsMeasuredAtItsOwnSizeInPoints() {
        let host = UIKitRuntime.running {
            VStack {
                Image("test_wide.png").alignment(horizontal: .start)
                Image("test_dot.png").alignment(horizontal: .start)
                Image("nowhere.png").alignment(horizontal: .start)
            }
        }
        defer { host.finish() }

        let images = host.views(UIKitImageView.self)
        XCTAssertEqual(images.count, 3)
        XCTAssertEqual(images.map(\.frame), [
            CGRect(x: 0, y: 0, width: 40, height: 20), CGRect(x: 0, y: 20, width: 6, height: 4),
            CGRect(x: 0, y: 24, width: 0, height: 0),
        ])
        XCTAssertEqual(images[0].image?.scale, 3, "the SVG's drawing, three pixels a point")
    }

    /// An icon is the SF Symbol drawn in the color of the words around it, not the accent; a file keeps its own.
    @MainActor
    func testAnIconIsDrawnInTheWordsColor() {
        let host = UIKitRuntime.running {
            VStack {
                Image(.add)
                Image("test_dot.png")
            }
        }
        defer { host.finish() }

        let images = host.views(UIKitImageView.self)
        XCTAssertTrue(images[0].image?.isSymbolImage == true)
        XCTAssertEqual(images[0].tintColor, .label)
        XCTAssertNotEqual(images[1].tintColor, .label)
    }

    /// An icon given a tint is drawn in it and, the tint taken away, in the words' color again.
    @MainActor
    func testAnIconsTintTakenAwayLeavesTheWordsColor() throws {
        let tinted = State(wrappedValue: true)
        let host = UIKitRuntime.running {
            VStack {
                let icon = Image(.add)
                tinted.wrappedValue ? icon.tint(Color(hex: 0xFF0000)) : icon
            }
        }
        defer { host.finish() }
        let image = try XCTUnwrap(host.views(UIKitImageView.self).first)
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        image.tintColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        XCTAssertEqual([red, green, blue], [1, 0, 0], "in its tint")

        tinted.wrappedValue = false
        host.settle { host.views(UIKitImageView.self).first?.tintColor == .label }
        XCTAssertEqual(host.views(UIKitImageView.self).first?.tintColor, .label, "the words' color again")
    }

    /// A picture hidden from a screen reader is met by none, though the author names it; one the author names is met
    /// once, by those words; one left to the platform is met once at most.
    @MainActor
    func testAPictureHiddenFromAScreenReaderIsMetByNone() throws {
        let host = UIKitRuntime.running {
            VStack {
                Image(.home).accessibilityPresence(.hidden)
                Image(.share).accessibilityLabel("Share")
                Image(.home)
                Image(.share).accessibilityLabel("Share").accessibilityPresence(.hidden)
            }
        }
        defer { host.finish() }
        let images = host.views(UIKitImageView.self)
        XCTAssertEqual(images.count, 4)
        // What VoiceOver meets of a view: the view where it is an element, else the elements among what it holds -
        // nothing where it hides them.
        func met(_ view: UIView) -> [String] {
            guard !view.accessibilityElementsHidden, !view.isHidden else { return [] }
            if view.isAccessibilityElement { return [view.accessibilityLabel ?? ""] }
            return view.subviews.flatMap(met)
        }

        XCTAssertEqual(met(images[0]), [], "hidden")
        XCTAssertEqual(met(images[1]), ["Share"], "met once, by the author's words")
        XCTAssertLessThanOrEqual(met(images[2]).count, 1, "met once at most: \(met(images[2]))")
        XCTAssertEqual(met(images[3]), [], "hidden, though named")
    }

    /// A button's icon is drawn in its words' color where the tree writes one - with its words or alone.
    @MainActor
    func testAButtonsIconTakesItsWordsColor() throws {
        let host = UIKitRuntime.running {
            VStack {
                Button(label: { Label("Share", icon: .share) }).textColor(Color(hex: 0xFF0000))
                Button().setValue(IconElementContract.icon, .settings).textColor(Color(hex: 0xFF0000))
                Button(label: { Label("Plain", icon: .add) })
            }
        }
        defer { host.finish() }

        let buttons = host.views(UIKitButtonView.self)
        for button in buttons.prefix(2) {
            let transform = try XCTUnwrap(button.configuration?.imageColorTransformer)
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
            transform(.blue).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
            XCTAssertEqual([red, green, blue], [1, 0, 0])
        }
        XCTAssertNil(buttons[2].configuration?.imageColorTransformer, "the platform's color where none is written")
    }

    /// SVGs a second window shows cost it little: the pictures of the first window, shown again in a scene of their
    /// own, add megabytes. An iPad gives an application a second scene.
    @MainActor
    func testASecondWindowShowingSVGsCostsLittle() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("an iPhone shows one window") }
        let host = UIKitRuntime.running { PicturesApplication() }
        host.ownsScenes = true
        TestScene.connecting = { host.connect($0) }
        defer {
            host.closeTheOtherScenes()
            host.finish()
        }
        let open = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        let before = Self.footprint()

        open.sendActions(for: .touchUpInside)
        host.settle { host.roster.windows.count == 2 && host.roster.windows.allSatisfy { $0.1.window != nil } }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        let grown = Self.footprint() - before

        let second = try XCTUnwrap(host.roster.windows.last?.1.window)
        XCTAssertFalse(second.windowScene === TestScene.scene, "a scene of its own")
        XCTAssertEqual(host.views(UIKitImageView.self).filter { $0.image?.scale == 3 }.count, 34)
        XCTAssertLessThan(grown, 200 << 20, "the second window took \(grown >> 20) MB")
    }

    /// The memory the system counts against this process: its footprint.
    private static func footprint() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint) : 0
    }

    func testBarsKeepSystemSymbolsAtTheirNativeProportions() throws {
        for picture in [HostPicture.icon(.more), .icon(.add)] {
            let symbol = try XCTUnwrap(UIKitRuntime.image(picture))
            XCTAssertTrue(symbol.isSymbolImage)
            for height in [UIKitToolbarAction.glyphHeight, UIKitToolbarAction.lowGlyphHeight, UITabBarItem.glyphHeight] {
                let glyph = try XCTUnwrap(UIKitRuntime.glyph(picture, height: height))
                XCTAssertTrue(glyph.isSymbolImage, "\(picture), \(height): \(symbol.size) became \(glyph.size)")
                XCTAssertEqual(glyph.size, symbol.size, "\(picture), \(height)")
                XCTAssertEqual(glyph.accessibilityIdentifier, picture.identity)
            }
        }
    }

    /// A picture is made once, and its glyph once at each height: a bar or a tab handed the same picture again
    /// reads no file and finds its button's picture unchanged.
    @MainActor
    func testEveryPictureIsMadeOnce() throws {
        UIKitRuntime.resourceDirectory = Bundle.main.resourceURL?.appendingPathComponent("Images", isDirectory: true)
        for picture in [HostPicture.icon(.add), .file("test_dot.png")] {
            let first = try XCTUnwrap(UIKitRuntime.image(picture))
            XCTAssertTrue(UIKitRuntime.image(picture) === first, "\(picture) made again")
            let glyph = try XCTUnwrap(UIKitRuntime.glyph(picture, height: 20))
            XCTAssertTrue(UIKitRuntime.glyph(picture, height: 20) === glyph, "its glyph made again")
        }
    }

    /// A picture something still shows is the same picture asked for again, even after the cache let go of what it
    /// kept, as it does when the system says memory runs short: a view handed it again finds nothing changed.
    @MainActor
    func testAPictureStillShownOutlastsTheCache() throws {
        let dot = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).pngData { context in
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        let picture = HostPicture.bytes(Array(dot))
        let shown = try XCTUnwrap(UIKitRuntime.image(picture))
        let glyph = try XCTUnwrap(UIKitRuntime.glyph(picture, height: 20))

        UIKitRuntime.pictures.letGoOfKept()

        XCTAssertTrue(UIKitRuntime.image(picture) === shown, "made again while shown")
        XCTAssertTrue(UIKitRuntime.glyph(picture, height: 20) === glyph, "its glyph made again while shown")
    }

    /// The runtime's pictures hear the system say memory runs short.
    @MainActor
    func testTheHostsPicturesHearMemoryRunShort() {
        XCTAssertTrue(UIKitRuntime.pictures.hearsMemoryPressure)
    }

    /// A PICTURE THAT ARRIVES IS PLACED AGAIN BY THE LAYOUT MEASURING IT, with no patch behind it: told to its view
    /// as a late file is, it stands the words after it right of its width.
    /// Design: docs/design/host/layout.md#a-view-its-toolkit-sized-anew
    @MainActor
    func testAPictureThatArrivesIsPlacedAgainByTheLayoutMeasuringIt() throws {
        let host = UIKitRuntime.running {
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
        let picture = try XCTUnwrap(host.views(UIKitImageView.self).first)
        let layout = try XCTUnwrap(host.runtime.tree.root?.first(type: .layout))
        // Where the layout's program puts the words: after the picture, as wide as it measured.
        let words = { layout.placements?.places.last?.bounds.x ?? -1 }
        host.settle {
            host.frame()
            return words() == 0
        }
        XCTAssertEqual(words(), 0, "no picture yet: the words stand where the row begins")

        picture.apply(source: "test_wide.png", aspect: .fit)
        host.settle {
            host.frame()
            return words() > 0
        }
        XCTAssertEqual(words(), 40, accuracy: 0.5, "placed by the size the picture arrived at")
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
