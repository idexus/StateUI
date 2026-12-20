// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
@_spi(Host) import StateUIApple
@_spi(Host) import StateUIConformance
import XCTest

/// A drawing that takes as long as a test says: it says when it has begun, and ends when it is told to.
private final class SlowDrawing: NSImageRep, @unchecked Sendable {
    let begun = DispatchSemaphore(value: 0)
    let done = DispatchSemaphore(value: 0)

    override init() {
        super.init()
        size = NSSize(width: 40, height: 20)
    }

    required init?(coder: NSCoder) { nil }

    override func draw(in rect: NSRect) -> Bool {
        begun.signal()
        _ = done.wait(timeout: .now() + 5)
        return true
    }
}

@MainActor
final class AppKitImageViewTests: XCTestCase {
    /// The missing file has a drawable area for the pixel verdict even though it has no intrinsic size.
    func testAnIntentionallyMissingFileStillProvesTheImageCase() throws {
        let app = NSApplication.shared
        let saved = app.appearance
        defer { app.appearance = saved }
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            app.appearance = try XCTUnwrap(NSAppearance(named: name))
            XCTAssertEqual(app.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]), name)
            try checkMissingImage(file: name == .darkAqua ? "nowhere_dark.png" : "nowhere.png")
        }
    }

    private func checkMissingImage(file: String) throws {
        let subject = "aPictureTheApplicationDoesNotHaveShowsNothing"
        let index = try XCTUnwrap(ImageFamily.cases.firstIndex { $0.name == subject })
        let driver = AppKitDriver()
        defer { driver.close() }
        var messages: [String] = []
        Conformance.run(ImageFamily.self, part: .init(index + 1, of: ImageFamily.cases.count), on: driver,
                        report: { XCTFail($0.message) }, log: { messages.append($0) })
        let image = try XCTUnwrap(driver.runtime?.runtime.tree.root?.first(id: .named("image")))
        let view = try XCTUnwrap((image.native as? AppKitElement)?.view)
        XCTAssertEqual(HostPicture(image.value(ImageContract.source.token)), .file(file))
        XCTAssertFalse(view.bounds.isEmpty, "no drawing can complete at zero size")
        XCTAssertTrue(messages.first?.hasSuffix(": passed") == true, "missing file lost its verdict")
    }

    /// Every icon names an SF Symbol the platform draws.
    func testEveryIconIsAnSFSymbol() {
        for icon in PlatformIcon.allCases {
            XCTAssertNotNil(NSImage(systemSymbolName: icon.sfSymbol, accessibilityDescription: nil), icon.sfSymbol)
        }
    }

    @MainActor
    func testFillCoversAndCentersWithoutDistortingTheImage() {
        let view = AppKitImageView()
        view.frame = NSRect(x: 0, y: 0, width: 120, height: 60)
        view.apply(
            image: NSImage(size: NSSize(width: 100, height: 100)),
            aspect: .fill,
            animationPlaying: false)

        view.layoutSubtreeIfNeeded()

        XCTAssertEqual(view.renderedImageFrame.origin.x, 0, accuracy: 0.001)
        XCTAssertEqual(view.renderedImageFrame.origin.y, -30, accuracy: 0.001)
        XCTAssertEqual(view.renderedImageFrame.width, 120, accuracy: 0.001)
        XCTAssertEqual(view.renderedImageFrame.height, 120, accuracy: 0.001)
        XCTAssertEqual(view.nativeImageScaling, .scaleAxesIndependently, "over the place it covers")
    }

    @MainActor
    func testEveryAspectHasDeterministicNativeGeometry() {
        let image = NSImage(size: NSSize(width: 100, height: 50))
        let view = AppKitImageView()
        view.frame = NSRect(x: 0, y: 0, width: 60, height: 60)

        view.apply(image: image, aspect: .fit, animationPlaying: false)
        view.layoutSubtreeIfNeeded()
        XCTAssertEqual(view.renderedImageFrame, view.bounds)
        XCTAssertEqual(view.nativeImageScaling, .scaleProportionallyUpOrDown)

        view.apply(image: image, aspect: .stretch, animationPlaying: false)
        view.layoutSubtreeIfNeeded()
        XCTAssertEqual(view.renderedImageFrame, view.bounds)
        XCTAssertEqual(view.nativeImageScaling, .scaleAxesIndependently)

        view.apply(image: image, aspect: .center, animationPlaying: false)
        view.layoutSubtreeIfNeeded()
        XCTAssertEqual(view.renderedImageFrame, view.bounds)
        XCTAssertEqual(view.nativeImageScaling, .scaleNone)
    }

    /// A DRAWN PICTURE STANDS AS PIXELS OF THE SIZE IT IS SHOWN AT: AppKit draws an image view again whenever a
    /// transform above it moves, and an SVG drawn anew each time cost a turning light table 300 ms of every 500. As
    /// pixels a draw costs nothing; made away from the main thread, they are made again only as they cross a step of
    /// their pixels, by the host layer's rules - covering the size shown, a step over it at most.
    func testADrawnPictureStandsAsPixelsOfTheSizeItIsShownAt() throws {
        let svg = #"<svg xmlns="http://www.w3.org/2000/svg" width="100" height="50"><rect width="100" height="50" fill="red"/></svg>"#
        let drawing = try XCTUnwrap(NSImage(data: Data(svg.utf8)))
        let view = AppKitImageView()
        view.frame = NSRect(x: 0, y: 0, width: 60, height: 60)
        view.apply(image: drawing, aspect: .fill, animationPlaying: false)
        view.layoutSubtreeIfNeeded()
        XCTAssertTrue(view.shownImage === drawing, "the drawing as it is, until its pixels come")

        let shown = try pixels(of: view)
        let bitmap = try XCTUnwrap(shown.representations.first as? NSBitmapImageRep)
        XCTAssertGreaterThanOrEqual(shown.size.width, view.renderedImageFrame.width, "pixels covering what it shows")
        XCTAssertLessThanOrEqual(shown.size.width, view.renderedImageFrame.width * 1.19 + 1, "a step over it at most")
        XCTAssertGreaterThanOrEqual(bitmap.pixelsWide, 120, "a pixel a point at the least")
        XCTAssertTrue(view.image === drawing, "the picture as given")
        XCTAssertEqual(view.intrinsicContentSize, drawing.size)

        view.frame = NSRect(x: 0, y: 0, width: 50, height: 50)
        view.layoutSubtreeIfNeeded()
        pump()
        XCTAssertTrue(view.shownImage === shown, "fewer pixels draw nothing again")

        view.frame = NSRect(x: 0, y: 0, width: 200, height: 200)
        view.layoutSubtreeIfNeeded()
        let grown = try pixels(of: view, other: shown)
        XCTAssertEqual(grown.size, NSSize(width: 400, height: 200), "more pixels, drawn again")
    }

    /// A drawing's pixels being made keep no view that left the tree meanwhile: the work holds the drawing, and the
    /// view is let go as its owner lets it go, however long the drawing takes; the pixels come to nobody.
    func testADrawingsPixelsBeingMadeKeepNoViewThatLeft() async throws {
        let drawing = NSImage(size: NSSize(width: 40, height: 20))
        let slow = SlowDrawing()
        drawing.addRepresentation(slow)
        XCTAssertTrue(drawing.isDrawing)
        weak var gone: AppKitImageView?
        autoreleasepool {
            let view = AppKitImageView()
            gone = view
            view.frame = NSRect(x: 0, y: 0, width: 40, height: 20)
            view.apply(image: drawing, aspect: .fit, animationPlaying: false)
            view.layoutSubtreeIfNeeded()
        }
        defer { slow.done.signal() }
        XCTAssertTrue(begun(slow), "the drawing is being made")
        XCTAssertNil(gone, "the view, let go by its owner, is gone while its drawing is still being made")
    }

    /// Whether `drawing` has begun within two seconds - waited for apart from any task, as a semaphore is.
    nonisolated private func begun(_ drawing: SlowDrawing) -> Bool {
        drawing.begun.wait(timeout: .now() + 2) == .success
    }

    /// The pixels the view shows once they come, other than `other`.
    private func pixels(of view: AppKitImageView, other: NSImage? = nil) throws -> NSImage {
        let deadline = Date(timeIntervalSinceNow: 2)
        while Date() < deadline {
            if let shown = view.shownImage, shown !== other, shown.representations.first is NSBitmapImageRep { return shown }
            pump()
        }
        return try XCTUnwrap(nil as NSImage?, "no pixels came")
    }

    /// A turn of the main run loop, where what the background made is taken.
    private func pump() {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
    }

    @MainActor
    func testAnimationStateAndIntrinsicSizeFollowTheImage() {
        let image = NSImage(size: NSSize(width: 42, height: 24))
        let view = AppKitImageView()

        view.apply(image: image, aspect: .fit, animationPlaying: true)

        XCTAssertTrue(view.image === image)
        XCTAssertTrue(view.animationPlaying)
        XCTAssertEqual(view.intrinsicContentSize, image.size)

        view.apply(image: nil, aspect: .fit, animationPlaying: false)

        XCTAssertNil(view.image)
        XCTAssertFalse(view.animationPlaying)
        XCTAssertEqual(view.intrinsicContentSize, .zero)
    }

    /// A picture is made once for the runtime, whatever it is: an icon or bytes handed again is the image already
    /// shown, so a bar, a tab row or a card handed the same picture finds nothing changed.
    @MainActor
    func testEveryPictureIsMadeOnce() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        let dot = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 1, pixelsHigh: 1, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let bytes = try XCTUnwrap(dot.representation(using: .png, properties: [:]))

        for picture in [HostPicture.icon(.add), .bytes(Array(bytes))] {
            let first = try XCTUnwrap(host.image(picture))
            XCTAssertTrue(host.image(picture) === first, "\(picture) made again")
        }
        XCTAssertFalse(host.image(.icon(.add)) === host.image(.icon(.remove)), "each icon its own")
    }

    /// A picture something still shows is the same picture asked for again, even after the runtime's cache let go
    /// of what it kept, as it does when the system says memory runs short: a view handed it again finds nothing
    /// changed.
    @MainActor
    func testAPictureStillShownOutlastsTheCache() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        let shown = try XCTUnwrap(host.image(.icon(.add)))

        host.pictures.letGoOfKept()

        XCTAssertTrue(host.image(.icon(.add)) === shown, "made again while shown")
    }

    /// Of the pictures nothing shows, the latest asked for are kept while their pixels stay within the budget; the
    /// one asked for longest ago goes first, and is made again when asked for.
    @MainActor
    func testPicturesNothingShowsAreKeptWithinTheBudget() throws {
        let cache = PictureCache<NSImage>(budget: 4, pixels: { $0.pixels })
        var made: [String] = []
        func ask(_ name: String) {
            _ = cache.image(.file(name)) {
                made.append(name)
                let pixels = NSBitmapImageRep(
                    bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 1, bitsPerSample: 8, samplesPerPixel: 4,
                    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
                let image = NSImage(size: NSSize(width: 2, height: 1))
                pixels.map(image.addRepresentation)
                return image
            }
        }

        autoreleasepool { for name in ["a", "b", "c"] { ask(name) } }
        autoreleasepool { for name in ["c", "b", "a"] { ask(name) } }

        XCTAssertEqual(made, ["a", "b", "c", "a"], "six pixels asked for, four kept: a went first")
    }

    /// A picture holding more pixels than the whole budget is not kept, and lets go of none of those that are.
    @MainActor
    func testAPicturePastTheBudgetIsNotKept() throws {
        let cache = PictureCache<NSImage>(budget: 4, pixels: { $0.pixels })
        var made: [String] = []
        func ask(_ name: String, width: Int) {
            _ = cache.image(.file(name)) {
                made.append(name)
                let pixels = NSBitmapImageRep(
                    bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: 1, bitsPerSample: 8, samplesPerPixel: 4,
                    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
                let image = NSImage(size: NSSize(width: width, height: 1))
                pixels.map(image.addRepresentation)
                return image
            }
        }

        autoreleasepool { ask("small", width: 2); ask("large", width: 5) }
        autoreleasepool { ask("small", width: 2); ask("large", width: 5) }

        XCTAssertEqual(made, ["small", "large", "large"], "the large one kept nothing, the small one stayed")
    }

    /// The runtime's cache hears the system say memory runs short; a cache made alone keeps by its budget alone.
    @MainActor
    func testTheHostsPicturesHearMemoryRunShort() {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        XCTAssertTrue(host.pictures.hearsMemoryPressure)
        XCTAssertFalse(PictureCache<NSImage>(pixels: { $0.pixels }).hearsMemoryPressure)
    }

    @MainActor
    /// A name the application has no file for resolves to nothing, as on every host: no picture stands in.
    func testANameWithNoFileResolvesToNothing() {
        let host = testRuntime(resourceDirectory: FileManager.default.temporaryDirectory, presentsWindows: false)
        defer { host.finish() }

        XCTAssertNil(host.image(named: "no-such-picture-\(UUID().uuidString)"))
    }

    func testHostPatchMapsSourceAspectAndAnimation() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 2,
            pixelsHigh: 1,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0))
        let blue = NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
        bitmap.setColor(blue, atX: 0, y: 0)
        bitmap.setColor(blue, atX: 1, y: 0)
        let representation = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try representation.write(to: directory.appendingPathComponent("picture.png"))

        let host = testRuntime(resourceDirectory: directory, presentsWindows: false)
        defer { host.finish() }
        var picture = HostPatch(id: .named("picture"), type: .image)
        picture.properties = [
            ImageContract.source.token: .string("picture.png"),
            .contentMode: .enumeration(ContentMode.fill.rawValue),
            ImageContract.isAnimating.token: .bool(true),
        ]

        host.applyForTesting(tree(picture))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("picture")) as? AppKitImageView)
        XCTAssertNotNil(native.image)
        XCTAssertEqual(native.aspect, .fill)
        XCTAssertTrue(native.animationPlaying)
    }

    /// SVGs a second window shows cost it little: the pictures of the first window, drawn again in another, add
    /// megabytes.
    @MainActor
    func testASecondWindowShowingSVGsCostsLittle() async throws {
        PicturesApplication.register()
        let host = testRuntime(resourceDirectory: AppKitDriver.pictures, presentsWindows: false)
        defer { host.finish() }
        host.startForTesting()
        Self.draw(host)
        let before = Self.footprint()

        try await StandardEnvironment.application.openWindow(WindowKind("pictures.again"))
        host.runtime.pump.turn()
        Self.draw(host)
        let grown = Self.footprint() - before

        let pictures = host.windowsForTesting.compactMap(\.window?.contentView).flatMap {
            AppKitRuntime.views(AppKitImageView.self, in: $0)
        }
        XCTAssertEqual(pictures.count, 34)
        XCTAssertTrue(pictures.allSatisfy { $0.image?.size == NSSize(width: 40, height: 20) }, "the SVG, not a stand-in")
        XCTAssertLessThan(grown, 200 << 20, "the second window took \(grown >> 20) MB")
    }

    /// A drawing keeps no pixels of the sizes it was drawn at: the picture stays found while anything shows it, and
    /// each image view holds its own pixels of the size it shows.
    @MainActor
    func testADrawingKeepsNoPixelsOfTheSizesItWasDrawnAt() throws {
        let host = testRuntime(resourceDirectory: AppKitDriver.pictures, presentsWindows: false)
        defer { host.finish() }
        let drawing = try XCTUnwrap(host.image(named: "test_wide.svg"))
        let before = Self.footprint()

        autoreleasepool {
            for side in stride(from: 1000, through: 1700, by: 100) {
                var room = NSRect(x: 0, y: 0, width: side, height: side)
                _ = drawing.cgImage(forProposedRect: &room, context: nil, hints: nil)
            }
        }

        let kept = Self.footprint() - before
        XCTAssertLessThan(kept, 64 << 20, "the drawing kept \(kept >> 20) MB")
    }

    /// Every window laid out and drawn, as the display draws it.
    @MainActor
    private static func draw(_ host: AppKitRuntime) {
        for window in host.windowsForTesting.compactMap(\.window) {
            window.contentView?.layoutSubtreeIfNeeded()
            window.display()
        }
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

    /// An icon standing alone is drawn in the words' color, as the label beside it is.
    func testAnIconIsDrawnInTheWordsColor() throws {
        let host = AppKitRuntime.running {
            HStack {
                Image(.share).width(24).height(24)
                Text("Share")
            }
            .alignment(horizontal: .start, vertical: .top)
        }
        defer { host.finish() }
        host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()
        let icon = try inkColor(of: XCTUnwrap(host.nativeViews(AppKitImageView.self).first))
        let words = try inkColor(of: XCTUnwrap(host.nativeViews(AppKitTextView.self).first))

        XCTAssertTrue(sameInk(icon, words), "the icon's \(String(describing: icon)), the words' \(String(describing: words))")
    }

    /// A picture hidden from a screen reader is met by none - not the view, nor the image it holds, which an icon's
    /// own description would name; one left to the platform is met once, by the author's words or else the icon's.
    func testAPictureHiddenFromAScreenReaderIsMetByNone() throws {
        let host = AppKitRuntime.running {
            VStack {
                Image(.home).accessibilityPresence(.hidden)
                Image(.share).accessibilityLabel("Share")
                Image(.home)
            }
        }
        defer { host.finish() }
        let images = host.nativeViews(AppKitImageView.self)
        // A control is met as itself or through its cell, as AppKit presents it.
        func met(_ view: NSView) -> [String] {
            let cell = (view as? NSControl)?.cell
            let own: [String] = [view.isAccessibilityElement() ? view.accessibilityLabel() ?? "" : nil,
                                 cell?.isAccessibilityElement() == true ? cell?.accessibilityLabel() ?? "" : nil]
                .compactMap { $0 }
            return own + view.subviews.flatMap(met)
        }

        XCTAssertEqual(met(images[0]), [], "hidden, the image it holds too")
        XCTAssertEqual(met(images[1]), ["Share"], "met once, by the author's words")
        XCTAssertEqual(met(images[2]).count, 1, "met once, by the icon's own words")
        XCTAssertFalse(met(images[2]).first?.isEmpty ?? true, "named: \(met(images[2]))")
    }
}

/// An application whose first window shows a run of SVGs and opens a second window showing them again.
private struct PicturesApplication: Application {
    var body: some Scene { PicturesScene() }
}

private struct PicturesScene: Scene {
    var body: some Scene {
        WindowGroup { PicturesPage() }
        Window(WindowKind("pictures.again")) { PicturesPage() }
    }
}

private struct PicturesPage: View {
    var body: some View {
        VStack {
            ForEach(0..<17) { _ in
                Image("test_wide.svg").width(177).height(248)
            }
        }
    }
}

#endif
