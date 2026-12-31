// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A child the single-child arithmetic sizes and places by its values and its holder's measure - which, as every
/// layout child's, takes its stated size and leaves its margins to the arithmetic.
@MainActor
struct MeasuredChild: LayoutChild {
    let values: LayoutValues
    let isShown: Bool
    let measure: (_ width: Double?, _ height: Double?) -> Size

    func size(offered width: Double?) -> Size { size(offered: width, height: nil) }
    func size(offered width: Double?, height: Double?) -> Size { measure(width, height) }
    func firstBaseline(offered width: Double?) -> Double? { nil }
}
