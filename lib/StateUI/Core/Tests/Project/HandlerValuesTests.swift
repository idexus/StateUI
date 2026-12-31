// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// A handler an application writes takes one value - what its event hands it, each part under its name - so a part
/// the library comes to add breaks no closure. The one pair is a change's: what stood, and what stands.
final class HandlerValuesTests: XCTestCase {
    func testAHandlerTakesOneValue() throws {
        let record = try String(
            contentsOf: SourceTree.repository.appendingPathComponent("lib/StateUI/exports/api/StateUI.txt"),
            encoding: .utf8)
        let severalWritten = /@escaping [^:]*\([^()]*,[^()]*\) (async )?(throws )?-> Void/
        let severalByAlias = /ValueEventHandler<[^<>]*,/
        var taking: Set<String> = []

        for line in record.split(separator: "\n") {
            guard line.contains(severalWritten) || line.contains(severalByAlias) else { continue }
            let declared = line.prefix { $0 != "(" }
            taking.insert(String(declared[(declared.lastIndex(of: ".").map(declared.index(after:)) ?? declared.startIndex)...]))
        }

        XCTAssertEqual(taking, ["onChanged"], "a handler taking several values: hand it one, its parts named")
    }
}
