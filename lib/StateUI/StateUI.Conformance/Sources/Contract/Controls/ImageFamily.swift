// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ImageContract` on a host: a picture found by its name stands at its own size - a bitmap's pixels, a drawing's
/// declared size - the picture the tree changes it to replaces it, one the application does not have shows nothing
/// and takes no room, a picture with a dark file beside it shows that file in the dark theme, and a moving picture
/// plays as the tree says - and where it says nothing.
///
/// Every host's suite holds the pictures the cases name: test_dot.png, 6 by 4, test_wide.svg, 40 by 20, and
/// test_theme.png, 8 by 2, with its dark file test_theme_dark.png, 2 by 8.
@_spi(Host) public enum ImageFamily: ConformanceFamily {
    public static let name = "Image"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Image"),
            ConformanceCase("anUnsizedIconIsDrawnAtASizeOfItsOwn", proves: [
                VerdictSubject(ImageContract.source),
            ]) { s in
                let frames = Received<[Double]>()
                s.start {
                    VStack {
                        Image(.home).onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                            .id("image")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                // A host may read the icon's size a frame after it first lays the image out.
                let size = { frames.values.last.map(ViewFrameReport.place).map { ($0[2], $0[3]) } }
                s.settle { (size()?.0 ?? 0) > 0 && (size()?.1 ?? 0) > 0 }
                s.expect((size()?.0 ?? 0) > 0 && (size()?.1 ?? 0) > 0, true, "a size of its own: \(size().map { "\($0)" } ?? "none")")
                let image = try s.element("image")
                let side = Int(min(size()?.0 ?? 0, size()?.1 ?? 0))
                let grid = (0..<max(side, 1)).flatMap { x in (0..<max(side, 1)).map { Point(x: Double(x), y: Double($0)) } }
                try s.settle { try s.colors(of: image, at: grid).contains { $0 != nil } }
                s.expect(try s.colors(of: image, at: grid).contains { $0 != nil }, true, "drawn")
            },
            ConformanceCase("aPictureFromBytesStandsAtItsOwnSize", proves: [
                VerdictSubject(ImageContract.source),
            ]) { s in
                let frames = Received<[Double]>()
                s.start {
                    VStack {
                        Image(.bytes(Self.redPixels))
                            .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }.id("image")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }

                s.settle { frames.values.last.map(ViewFrameReport.place) == [0, 0, 4, 2] }
                s.expect(frames.values.last.map(ViewFrameReport.place), [0, 0, 4, 2], "the bytes' pixels")
                // A host may draw the pixels a frame after it has read their size.
                let image = try s.element("image")
                try s.settle { try s.color(of: image, at: Point(x: 2, y: 1)) != nil }
                s.expect(try s.color(of: image, at: Point(x: 2, y: 1)), shows: Color(red: 255, green: 0, blue: 0), "the bytes' color")
            },
            ConformanceCase("anIconOfThePlatformsIsDrawn", proves: [
                VerdictSubject(ImageContract.source),
            ]) { s in
                s.start {
                    VStack { Image(.add).contentMode(.fit).width(32).height(32).id("image") }
                        .horizontalAlignment(.start)
                        .verticalAlignment(.start)
                }
                let image = try s.element("image")
                let grid = stride(from: 1.0, to: 32, by: 2).flatMap { x in stride(from: 1.0, to: 32, by: 2).map { Point(x: x, y: $0) } }
                try s.settle { try s.colors(of: image, at: grid).contains { $0 != nil } }
                s.expect(try s.colors(of: image, at: grid).contains { $0 != nil }, true, "the platform's plus drawn")
            },
            ConformanceCase("anImageIsMetAsAnImage", proves: [
                VerdictSubject(ImageContract.self),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                // A platform's icon and a file's picture alike, and a picture the tree turns from one to the other.
                let platform = State(wrappedValue: true)
                s.start {
                    VStack {
                        Image(.share).accessibilityLabel("Share").id("icon")
                        Image("test_dot.png").accessibilityLabel("Dot").id("file")
                        Image(platform.wrappedValue ? .home : "test_dot.png").accessibilityLabel("Home").id("turned")
                        Button("Change") { platform.wrappedValue.toggle() }.id("change")
                    }
                }
                try s.settle { try s.metRole(s.element("icon")) == .image }
                s.expect(try s.metRole(s.element("icon")), .image, "a platform's icon")
                s.expect(try s.metRole(s.element("file")), .image, "a file's picture")
                s.expect(try s.metRole(s.element("turned")), .image, "an icon the tree turns")

                try s.perform(.activate, on: s.element("change"))
                try s.settle { try s.metRole(s.element("turned")) == .image }
                s.expect(try s.metRole(s.element("turned")), .image, "turned to a file's picture")
            },
            ConformanceCase("aPictureStandsAtItsOwnSize", proves: [
                VerdictSubject(ImageContract.source),
            ]) { s in
                let frames = Received<[Double]>()
                s.start {
                    VStack { Image("test_dot.png").onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }.id("image") }
                        .horizontalAlignment(.start)
                        .verticalAlignment(.start)
                }

                s.settle { frames.values.last.map(ViewFrameReport.place) == [0, 0, 6, 4] }
                s.expect(frames.values.last.map(ViewFrameReport.place), [0, 0, 6, 4])
                s.expect(try s.held(ImageContract.source, on: s.element("image")), "test_dot.png")
            },
            ConformanceCase("aDrawingAskedForByABitmapsNameStandsAtItsDeclaredSize", proves: [
                VerdictSubject(ImageContract.source),
            ]) { s in
                let frames = Received<[Double]>()
                s.start {
                    VStack { Image("test_wide.png").onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }.id("image") }
                        .horizontalAlignment(.start)
                        .verticalAlignment(.start)
                }

                s.settle { frames.values.last.map(ViewFrameReport.place) == [0, 0, 40, 20] }
                s.expect(frames.values.last.map(ViewFrameReport.place), [0, 0, 40, 20], "the drawing test_wide.svg")
            },
            ConformanceCase("thePictureTheTreeChangesItToReplacesIt", proves: [
                VerdictSubject(ImageContract.source),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let wide = State(wrappedValue: false)
                let frames = Received<[Double]>()
                s.start {
                    VStack {
                        Image(wide.wrappedValue ? "test_wide.svg" : "test_dot.png")
                            .horizontalAlignment(.start)
                            .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }.id("image")
                        Button("Wide") { wide.wrappedValue = true }.id("change")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                s.settle { frames.values.last.map(ViewFrameReport.size) == [6, 4] }

                try s.perform(.activate, on: s.element("change"))
                s.settle { frames.values.last.map(ViewFrameReport.size) == [40, 20] }
                s.expect(frames.values.last.map(ViewFrameReport.size), [40, 20])
                s.expect(try s.held(ImageContract.source, on: s.element("image")), "test_wide.svg")
            },
            ConformanceCase("aPictureTheApplicationDoesNotHaveShowsNothing", proves: [
                VerdictSubject(ImageContract.source),
            ]) { s in
                let frames = Received<[Double]>()
                s.start {
                    VStack { Image("nowhere.png").onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }.id("image") }
                        .horizontalAlignment(.start)
                        .verticalAlignment(.start)
                }
                let image = try s.element("image")
                s.settle { !frames.values.isEmpty }

                s.expect(try s.color(of: image, at: Point(x: 0, y: 0)), nil, "nothing drawn")
            },
            ConformanceCase("aPictureTheTreeChangesToOneTheApplicationDoesNotHaveTakesNoRoom", proves: [
                VerdictSubject(ImageContract.source),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let gone = State(wrappedValue: false)
                let frames = Received<[Double]>()
                s.start {
                    VStack {
                        Image(gone.wrappedValue ? "nowhere.png" : "test_dot.png")
                            .horizontalAlignment(.start)
                            .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }.id("image")
                        Button("Gone") { gone.wrappedValue = true }.id("change")
                    }
                    .horizontalAlignment(.start)
                    .verticalAlignment(.start)
                }
                s.settle { frames.values.last.map(ViewFrameReport.size) == [6, 4] }

                try s.perform(.activate, on: s.element("change"))
                s.settle { frames.values.last.map(ViewFrameReport.size) == [0, 0] }
                s.expect(frames.values.last.map(ViewFrameReport.size), [0, 0], "no picture's size")
            },
            ConformanceCase("aPictureWithADarkFileShowsItInTheDarkTheme", proves: [
                VerdictSubject(ImageContract.source),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(ApplicationContract.useTheme),
            ]) { s in
                let (themed, plain) = (Received<[Double]>(), Received<[Double]>())
                s.start { ThemedPictures(themed: themed, plain: plain) }
                // The theme goes back to the system's whatever the case finds: the cases after it share the application.
                defer { try? s.perform(.activate, on: s.element("system")) }
                let sizes = { [themed.values.last.map(ViewFrameReport.size), plain.values.last.map(ViewFrameReport.size)] }

                try s.perform(.activate, on: s.element("light"))
                try s.settle { try s.theme() == .light && sizes() == [[8, 2], [6, 4]] }
                s.expect(sizes(), [[8, 2], [6, 4]], "in the light theme, each its own file")

                try s.perform(.activate, on: s.element("dark"))
                try s.settle { try s.theme() == .dark && sizes() == [[2, 8], [6, 4]] }
                s.expect(sizes(), [[2, 8], [6, 4]], "in the dark theme, the dark file beside it - and a picture with none as it is")

                try s.perform(.activate, on: s.element("light"))
                try s.settle { try s.theme() == .light && sizes() == [[8, 2], [6, 4]] }
                s.expect(sizes(), [[8, 2], [6, 4]], "and its own again in the light")
            },
            // A picture with frames: a still one has none to run or to stop.
            MemberCases.holds(ImageContract.isAnimating, on: "Image", false, then: true,
                          with: [Write(ImageContract.source, "test_turning.gif")]),
            ConformanceCase("Image.isAnimating.runsWhereItsViewSaysNothing", proves: [
                VerdictSubject(ImageContract.isAnimating, on: "Image"),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let says = State<Bool?>(wrappedValue: nil)
                s.start { SaidFrames(says: says) }
                let specimen = try s.specimen("Image")
                try s.settle { try s.held(ImageContract.isAnimating, on: specimen) == true }
                s.expect(try s.held(ImageContract.isAnimating, on: specimen), true, "nothing said: its frames run")

                try s.perform(.activate, on: s.element("stop"))
                try s.settle { try s.held(ImageContract.isAnimating, on: specimen) == false }
                s.expect(try s.held(ImageContract.isAnimating, on: specimen), false, "said false: they stand")

                try s.perform(.activate, on: s.element("unsay"))
                try s.settle { try s.held(ImageContract.isAnimating, on: specimen) == true }
                s.expect(try s.specimen("Image") === specimen, true, "the same picture, its value taken away")
                s.expect(try s.held(ImageContract.isAnimating, on: specimen), true, "nothing said again: they run again")
            },
        ]
    }

    /// A picture with frames whose view says `isAnimating` as `says` holds, or nothing where it holds nil, under
    /// buttons saying false and taking the value away.
    private struct SaidFrames: View {
        let says: State<Bool?>

        var body: some View {
            VStack {
                if let running = says.wrappedValue {
                    Image("test_turning.gif").isAnimating(running).id("specimen")
                } else {
                    Image("test_turning.gif").id("specimen")
                }
                Button("Stop") { says.wrappedValue = false }.id("stop")
                Button("Unsay") { says.wrappedValue = nil }.id("unsay")
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
    }

    /// A picture with a dark file beside it over one with none, each telling its frame, under buttons holding the
    /// application's theme.
    private struct ThemedPictures: View {
        let themed: Received<[Double]>
        let plain: Received<[Double]>
        @Environment(\.application) private var application

        var body: some View {
            let application = self.application
            return VStack {
                Image("test_theme.png").onEvent(ViewContract.layoutFrameChanged) { themed.values.append($0) }
                    .horizontalAlignment(.start)
                Image("test_dot.png").onEvent(ViewContract.layoutFrameChanged) { plain.values.append($0) }
                    .horizontalAlignment(.start)
                Button("Dark") { application.theme = .dark }.id("dark")
                Button("Light") { application.theme = .light }.id("light")
                Button("System") { application.theme = nil }.id("system")
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
    }

    /// A PNG of red pixels, 4 across and 2 down.
    static let redPixels: [UInt8] = [
        137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 4, 0, 0, 0, 2, 8, 2, 0, 0, 0, 240, 202,
        234, 52, 0, 0, 0, 16, 73, 68, 65, 84, 120, 218, 99, 248, 207, 192, 0, 71, 12, 200, 28, 0, 111, 170, 7, 249,
        104, 221, 175, 167, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
    ]
}
