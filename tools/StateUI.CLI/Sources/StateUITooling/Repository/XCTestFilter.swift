// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// SwiftPM selects XCTest names by scalar. Swift Testing rejects this regex mode.
/// Design: docs/design/tooling/tests.md#every-name-matches
struct XCTestFilter {
    let expression: String

    init(_ pattern: String) {
        expression = "(?u)" + pattern
    }

    var arguments: [String] { ["--disable-swift-testing", "--filter", expression] }
}
