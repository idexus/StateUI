// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A panel's length after resizing, paired with the declaration it adjusts.
public struct SplitPanelAdjustment: Equatable, Sendable {
    /// The panel's declared split length when it was resized.
    public let declared: GridLength
    /// The resulting point preference or proportional share. A share of zero is a collapsed panel.
    public let value: GridLength

    /// Creates a valid adjustment. An automatic panel accepts points or a share, a proportional panel accepts
    /// a share, and a fixed panel keeps its declared length. Every adjusted amount must be finite and nonnegative.
    public init?(declared: GridLength, value: GridLength) {
        guard value.adjusts(declared) else { return nil }
        self.declared = declared
        self.value = value
    }
}
