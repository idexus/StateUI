// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension TextRole {
    /// UIKit's step of its type ramp for the style.
    var uiKit: UIFont.TextStyle {
        switch self {
        case .display: .largeTitle
        case .title: .title1
        case .subtitle: .title2
        case .headline: .headline
        case .body: .body
        case .caption: .caption1
        }
    }
}
#endif
