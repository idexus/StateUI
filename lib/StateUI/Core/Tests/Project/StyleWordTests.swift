// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

/// "Style" is one thing in the public API: `Style<T>`, what a style sheet says of a control's type, and the parts it is
/// written with.
final class StyleWordTests: XCTestCase {
    /// NO TYPE AND NO MODIFIER IS SOMEONE'S "...Style": one of a few ready looks is a look, one of a control's native
    /// forms its kind.
    func testNothingButAStyleIsNamedOne() throws {
        let named = try APISurfaceTests.recorded().split(separator: "\n").flatMap { line in
            line.split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > "Style".count && $0.hasSuffix("Style") }
        }
        XCTAssertEqual(Set(named), ["AnyStyle"], "a look is `...Look`, a control's native form its `...Kind`")
    }
}
