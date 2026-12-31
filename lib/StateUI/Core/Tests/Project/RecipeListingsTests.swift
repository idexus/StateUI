// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// A recipe's page shows the code that runs: each file it names from the recipes' folder stands on the page
/// whole, under its link.
@MainActor
final class RecipeListingsTests: XCTestCase {
    private static let recipes = "lib/StateUI/StateUI.Testing/Tests/Recipes/"

    func testEveryRecipePageShowsTheFilesItNames() throws {
        let control = "[A.swift](../../\(Self.recipes)A.swift):\n\n```swift quote\nlet a = 1\n```\n"
        XCTAssertEqual(Self.listings(in: control).map(\.file), ["A.swift"])
        XCTAssertEqual(Self.listings(in: control).map(\.code), ["let a = 1"])

        let root = SourceTree.repository
        let pages = root.appendingPathComponent("docs/authoring")
        var compared = 0
        var differing: [String] = []
        for page in try FileManager.default.contentsOfDirectory(atPath: pages.path).sorted() where page.hasSuffix(".md") {
            for listing in Self.listings(in: try Self.text(of: pages.appendingPathComponent(page))) {
                let source = try Self.text(of: root.appendingPathComponent(Self.recipes + listing.file))
                compared += 1
                if Self.code(of: source) != listing.code { differing.append("\(page): \(listing.file)") }
            }
        }
        XCTAssertGreaterThan(compared, 10, "the walk read almost no listing")
        XCTAssertEqual(differing, [], "a page shows other code than the file it names holds")
    }

    /// The fenced Swift blocks of `page` that follow a link to a file of the recipes' folder.
    static func listings(in page: String) -> [(file: String, code: String)] {
        var listings: [(file: String, code: String)] = []
        let lines = page.components(separatedBy: "\n")
        for (index, line) in lines.enumerated() {
            guard line.hasPrefix("["), line.hasSuffix(".swift):"), line.contains("](../../\(recipes)"),
                  let name = line.dropFirst().split(separator: "]").first,
                  let fence = lines[index...].firstIndex(where: { $0.hasPrefix("```swift") }),
                  let end = lines[(fence + 1)...].firstIndex(of: "```") else { continue }
            listings.append((String(name), lines[(fence + 1)..<end].joined(separator: "\n")))
        }
        return listings
    }

    /// A source file as a page shows it: without its license header.
    private static func code(of source: String) -> String {
        let lines = source.components(separatedBy: "\n").drop { $0.hasPrefix("// SPDX") || $0.isEmpty }
        return lines.joined(separator: "\n").trimmingCharacters(in: .newlines)
    }

    private static func text(of file: URL) throws -> String {
        try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n")
    }
}
