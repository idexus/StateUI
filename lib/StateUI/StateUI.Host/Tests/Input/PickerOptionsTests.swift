// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A picker is made as a menu unless the patch it is made from says segments or radio buttons.
@MainActor
final class PickerOptionsTests: XCTestCase {
    func testAPickerIsAMenuUnlessItSaysOtherwise() {
        var patch = HostPatch(id: .named("p"), type: .picker)
        XCTAssertEqual(PickerOptions.kind(made: patch), .menu, "nothing said")
        XCTAssertEqual(PickerOptions.kind(made: nil), .menu, "no patch")

        patch.properties = [PickerContract.kind.token: PickerKind.segmented.memberValue]
        XCTAssertEqual(PickerOptions.kind(made: patch), .segmented)
        patch.properties = [PickerContract.kind.token: PickerKind.radio.memberValue]
        XCTAssertEqual(PickerOptions.kind(made: patch), .radio)
        patch.properties = [PickerContract.kind.token: PickerKind.tabBar.memberValue]
        XCTAssertEqual(PickerOptions.kind(made: patch), .tabBar)
    }

    /// AN OPTION SHOWS ITS WORDS AND ITS PICTURE, or the one asked for; an option of no picture its words whatever is asked for,
    /// and its words are known though out of sight.
    func testAnOptionShowsWhatIsAskedOfItsWordsAndPicture() {
        func shown(_ shows: TextAndIconShown?, oneOfTwo: Bool = false) -> [String] {
            PickerOptions.offered(["Home", "Other"], icons: [.home], shows: shows, oneOfTwo: oneOfTwo).map {
                "\($0.shownWords)|\($0.picture == nil ? "" : "picture")"
            }
        }
        XCTAssertEqual(shown(nil), ["Home|picture", "Other|"])
        XCTAssertEqual(shown(.automatic), ["Home|picture", "Other|"])
        XCTAssertEqual(shown(.textAndIcon), ["Home|picture", "Other|"])
        XCTAssertEqual(shown(.textOnly), ["Home|", "Other|"])
        XCTAssertEqual(shown(.iconOnly), ["|picture", "Other|"])
        XCTAssertEqual(shown(nil, oneOfTwo: true), ["Home|", "Other|"], "a control drawing one of the two shows the words")
        XCTAssertEqual(shown(.iconOnly, oneOfTwo: true), ["|picture", "Other|"])
        XCTAssertEqual(PickerOptions.offered(["Home"], icons: [.home], shows: .iconOnly).map(\.words), ["Home"], "known all the same")
    }

    /// An option's picture stands on the side its label asks for, and where its control puts one unless it does: over a tab's
    /// words, before any other's. Another side is another option written.
    func testAnOptionsPictureStandsWhereItsLabelAsksOrItsControlDoes() {
        let asked: [IconSide] = [.automatic, .start, .top, .end, .bottom]
        let options = PickerOptions.offered(asked.map { "\($0)" }, icons: asked.map { _ in .home }, sides: asked, shows: nil)
        XCTAssertEqual(options.map { $0.side() }, [.start, .start, .top, .end, .bottom])
        XCTAssertEqual(options.map { $0.side(natural: .top) }, [.top, .start, .top, .end, .bottom])
        XCTAssertEqual(PickerOptions.offered(["a", "b"], icons: [.home, .home], sides: [.end], shows: nil).map { $0.side() },
                       [.end, .start], "a value whose label says none")

        let one = { (side: IconSide) in PickerOptions.offered(["a"], icons: [.home], sides: [side], shows: nil) }
        XCTAssertNotEqual(one(.start), one(.end))
        XCTAssertEqual(one(.end), one(.end))
    }

    /// Another picture, or another way of showing it, is another option written; the same is none.
    func testAnOptionsPictureIsWrittenAsItsWordsAre() {
        var written = PickerOptions()
        let home = { (shows: TextAndIconShown?) in PickerOptions.offered(["Home"], icons: [.home], shows: shows) }
        XCTAssertNotNil(written.write(home(nil), selectedIndex: 0, selectedIndexChanged: true).options)
        XCTAssertNil(written.write(home(nil), selectedIndex: 0, selectedIndexChanged: false).options)
        XCTAssertNotNil(written.write(home(.iconOnly), selectedIndex: 0, selectedIndexChanged: false).options)
        XCTAssertNotNil(
            written.write(PickerOptions.offered(["Home"], icons: [.search], shows: .iconOnly), selectedIndex: 0, selectedIndexChanged: false)
                .options)
        XCTAssertEqual(written.options.map(\.words), ["Home"])
    }

    /// A file's name crosses for the theme in force, the plain one in the light theme and its dark file's in the dark: each is
    /// the file it names, and never the pair it was written as.
    func testAFilesPictureIsTheOneItsThemeNames() {
        for name in ["photo.png", "photo_dark.png"] {
            XCTAssertEqual(PickerOptions.picture(at: 0, of: [ImageSource(stringLiteral: name)]), .file(name))
        }
        XCTAssertNil(PickerOptions.picture(at: 0, of: [nil]))
    }
}
