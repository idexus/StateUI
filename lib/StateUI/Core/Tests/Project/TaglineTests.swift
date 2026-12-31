// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// What StateUI is stands in one sentence: the root README opens with it, and so does each description the
/// Gallery's page gives a search engine and a link's preview.
@MainActor
final class TaglineTests: XCTestCase {
    func testEveryDescriptionOfTheGallerysPageOpensWithTheReadmesSentence() throws {
        let root = SourceTree.repository
        let readme = try String(contentsOf: root.appendingPathComponent("README.md"), encoding: .utf8)
        let sentence = try XCTUnwrap(
            readme.occurrences(between: "\n**", and: "**").first, "README.md opens with no sentence in bold")
        XCTAssertTrue(sentence.hasSuffix("."), "README.md's opening is no whole sentence: \(sentence)")

        let head = try String(
            contentsOf: root.appendingPathComponent("apps/Gallery/Platforms/Web/Page/head.html"), encoding: .utf8)
        let descriptions = head.occurrences(between: "name=\"description\" content=\"", and: "\"")
            + head.occurrences(between: "property=\"og:description\" content=\"", and: "\"")
            + head.occurrences(between: "\"description\": \"", and: "\"")
        XCTAssertEqual(descriptions.count, 3, "the page's head gives another number of descriptions")
        for description in descriptions {
            XCTAssertTrue(description.hasPrefix(sentence), "a description opens otherwise than README.md: \(description)")
        }
    }
}
