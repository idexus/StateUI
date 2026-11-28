// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension FontWeight {
    /// UIKit's weight for it.
    var uiKit: UIFont.Weight {
        switch self {
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        }
    }

    /// The weight nearest UIKit's `weight`.
    init(uiKit weight: UIFont.Weight) {
        let steps = FontWeight.allCases.map { abs($0.uiKit.rawValue - weight.rawValue) }
        self = FontWeight.allCases[steps.firstIndex(of: steps.min() ?? 0) ?? 0]
    }
}
#endif
