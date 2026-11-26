// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// The handbook's catalog of the keys a view is read by holds every key the public surface records, and no other.
final class SampleKeyCatalogTests: XCTestCase {
    /// EVERY KEY THE API RECORDS STANDS IN THE CATALOG, and the catalog names none it does not record.
    func testTheCatalogIsTheRecordedKeys() throws {
        let record = try String(
            contentsOf: SourceTree.repository.appendingPathComponent("lib/StateUI/exports/api/StateUI.txt"),
            encoding: .utf8)
        let recorded = Set(record.split(separator: "\n").compactMap { line -> String? in
            guard line.hasPrefix("swift.property PresentationKeys."), line.contains("SampleKey<") else { return nil }

            return String(line.dropFirst("swift.property PresentationKeys.".count).prefix { $0 != ":" })
        })
        let page = try String(
            contentsOf: SourceTree.repository.appendingPathComponent("docs/concepts/state-and-reactivity.md"),
            encoding: .utf8)
        guard let start = page.range(of: "### The keys a view is read by"),
              let end = page.range(of: "\n### ", range: start.upperBound..<page.endIndex)
                ?? page.range(of: "\n## ", range: start.upperBound..<page.endIndex)
        else { return XCTFail("the catalog of keys is not in the handbook") }

        let table = page[start.upperBound..<end.lowerBound].split(separator: "\n").filter { $0.hasPrefix("| ") }
        let named = Set(table.flatMap { row in
            row.components(separatedBy: "`\\.").dropFirst().map { String($0.prefix { $0.isLetter }) }
        })

        XCTAssertFalse(recorded.isEmpty, "no key was read from the record")
        XCTAssertEqual(recorded.subtracting(named).sorted(), [], "recorded keys the catalog leaves out")
        XCTAssertEqual(named.subtracting(recorded).sorted(), [], "keys the catalog names that the record has not")
    }
}
