// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A picture's value read as a file, an icon or bytes - and none for nothing to show.
@MainActor
final class HostPictureTests: XCTestCase {
    func testAPictureIsAFileAnIconOrBytes() {
        // A file's name reaches a host with its theme chosen: the differ picked the half in force.
        XCTAssertEqual(HostPicture(.string("dot.png")), .file("dot.png"))
        XCTAssertEqual(HostPicture(ImageSource.share.memberValue), .icon(.share))
        XCTAssertEqual(HostPicture(ImageSource.bytes([137, 80, 78, 71]).memberValue), .bytes([137, 80, 78, 71]))
        for value in [MemberValue.string("dot.png"), ImageSource.share.memberValue, ImageSource.bytes([1, 2]).memberValue] {
            XCTAssertEqual(HostPicture(value)?.value, value, "a picture names itself again")
        }
        XCTAssertNil(HostPicture(("dot.png" as ImageSource).memberValue), "a pair with no theme chosen is no picture a host draws")
    }

    /// A picture's frames run as its view says, and run where it says nothing.
    func testFramesRunWhereTheViewSaysNothing() {
        XCTAssertTrue(HostPicture.runsFrames(nil), "nothing said: they run")
        XCTAssertTrue(HostPicture.runsFrames(true), "said true: they run")
        XCTAssertFalse(HostPicture.runsFrames(false), "said false: they stand")
    }

    func testNothingToShowIsNoPicture() {
        XCTAssertNil(HostPicture(nil))
        XCTAssertNil(HostPicture(("" as ImageSource).memberValue))
        XCTAssertNil(HostPicture(ImageSource.bytes([]).memberValue))
        XCTAssertNil(HostPicture(.enumeration(999)), "no icon of that number")
    }

    /// A file stands for its theme's; a picture's identity tells it from another, the same bytes alike.
    func testAFileStandsForItsThemeAndAPictureForItself() {
        let themed: ImageSource = "sun.png"
        XCTAssertEqual(HostPicture(themed, dark: false), .file("sun.png"))
        XCTAssertEqual(HostPicture(themed, dark: true), .file("sun_dark.png"))
        XCTAssertEqual(HostPicture("sun_dark.png", dark: true), .file("sun_dark.png"), "a dark file's own name stays")
        XCTAssertEqual(HostPicture(.star, dark: true), .icon(.star))

        XCTAssertEqual(HostPicture.bytes([1, 2]).identity, HostPicture.bytes([1, 2]).identity)
        XCTAssertNotEqual(HostPicture.bytes([1, 2]).identity, HostPicture.bytes([2, 1]).identity)
        XCTAssertEqual(HostPicture.icon(.star).identity, "icon:star")
    }

    /// Bytes in base64: three bytes in four characters, the last padded with `=`.
    func testBytesAreWrittenInBase64() {
        XCTAssertEqual(Base64.encoded([]), "")
        XCTAssertEqual(Base64.encoded(Array("Man".utf8)), "TWFu")
        XCTAssertEqual(Base64.encoded(Array("Ma".utf8)), "TWE=")
        XCTAssertEqual(Base64.encoded(Array("M".utf8)), "TQ==")
        XCTAssertEqual(Base64.encoded([0xFF, 0xFE, 0xFD, 0x00]), "//79AA==")
    }
}
