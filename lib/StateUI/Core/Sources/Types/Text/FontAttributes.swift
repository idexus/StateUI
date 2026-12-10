// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A flag set, its bits numbered by StateUI: append a flag, never insert one.
// Design: docs/design/types/vocabularies.md#flag-sets-carry-bits

/// How text is drawn within its font: italic, and with digits of one width.
///
///     Text("Total").font(.attributes(.italic))
///     Text("\(seconds) s").font(.attributes(.monospacedDigits))
///
/// `[]` is upright, with digits as the font draws them. The weight, the
/// family and the size are a font's other parts (`Font`).
public struct FontAttributes: OptionSet, Hashable, Sendable {
    /// The flag bits.
    public let rawValue: Int32

    /// From the raw bits. `.italic` is the ordinary way in.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// Drawn italic.
    public static let italic = FontAttributes(rawValue: 1 << 1)

    /// Every digit as wide as the others, so a number that changes keeps its
    /// width - a countdown, a column of sums.
    public static let monospacedDigits = FontAttributes(rawValue: 1 << 2)
}

extension FontAttributes: HostRepresentable {}
extension FontAttributes: StateChoice {}
