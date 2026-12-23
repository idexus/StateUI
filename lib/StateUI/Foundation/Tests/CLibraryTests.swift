// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUIFoundation
import XCTest

/// The platform's C library, reached by one import on every platform.
final class CLibraryTests: XCTestCase {
    /// ITS ARITHMETIC IS AT HAND with `StateUIFoundation` alone, the same functions whichever platform builds it.
    func testItsArithmeticIsAtHand() {
        let worked: [(name: String, value: Double, is: Double)] = [
            ("atan2", atan2(1.0, 1.0), Double.pi / 4), ("cos", cos(0.0), 1), ("exp", exp(0.0), 1), ("exp2", exp2(3.0), 8),
            ("hypot", hypot(3.0, 4.0), 5), ("log", log(1.0), 0), ("log2", log2(8.0), 3), ("sin", sin(Double.pi / 2), 1),
            ("sqrt", sqrt(9.0), 3), ("tan", tan(Double.pi / 4), 1), ("pow", pow(2.0, 10.0), 1_024),
        ]
        for one in worked { XCTAssertEqual(one.value, one.is, accuracy: 1e-12, one.name) }
    }
}
