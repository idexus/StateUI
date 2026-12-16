// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// The size and optional text baseline supplied by a test.
public struct TestMeasure: Sendable {
    /// Size in logical units.
    public let size: Size
    /// Distance from the top to the first baseline.
    public let firstBaseline: Double?

    /// Describes a measurement without asking a platform font engine.
    public init(size: Size, firstBaseline: Double? = nil) {
        self.size = size
        self.firstBaseline = firstBaseline
    }
}

/// A controlled viewport with explicit measurements keyed by accessibility identifier.
@MainActor public struct TestLayout {
    /// Room offered to the window content.
    public internal(set) var size: Size
    var measurements: [String: (LayoutProposal) -> TestMeasure] = [:]

    /// Uses the supplied size in logical units.
    public init(size: Size) { self.size = size }

    /// Supplies a control's intrinsic measurement for a proposal.
    public mutating func measure(_ identifier: String, _ body: @escaping (LayoutProposal) -> TestMeasure) {
        measurements[identifier] = body
    }
}
