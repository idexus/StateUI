import Foundation
@testable import GalleryUI
import XCTest

/// A link's base64 says what Foundation's says, in the letters a link carries, and reads back only what text it wrote.
final class Base64URLTests: XCTestCase {
    func testItWritesWhatFoundationWritesInALinksLetters() {
        for text in ["", "a", "ab", "abc", "abcd", "abcde", "żółw ✓", #"{"root":{"selected":1,"tabs":["s-17","p-17"]}}"#, "\u{3}\u{FB}\u{FF}"] {
            let foundation = Data(text.utf8).base64EncodedString()
                .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
            XCTAssertEqual(Base64URL.encode(text), foundation, text)
            XCTAssertEqual(Base64URL.decode(Substring(foundation)), text, text)
        }
    }

    func testWhatNoTextGivesReadsAsNothing() {
        XCTAssertNil(Base64URL.decode("QUJDR"), "a length no text gives")
        XCTAssertNil(Base64URL.decode("QU+D"), "a letter of the other alphabet")
        XCTAssertNil(Base64URL.decode("QU=="), "padding")
        XCTAssertNil(Base64URL.decode("_w"), "a byte that is no UTF-8")
        XCTAssertEqual(Base64URL.decode(""), "")
    }
}
