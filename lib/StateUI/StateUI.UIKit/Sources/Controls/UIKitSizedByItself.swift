// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit

/// A view whose own size changes with no property written: a picture come, a value a picker wrote. It says so, and the
/// layouts around it measure it again.
/// Design: docs/design/platforms/uikit/layout.md#a-compact-picker-sized-by-its-value
@MainActor
protocol UIKitSizedByItself: UIView {
    /// Told its own size is another.
    var onSized: (@MainActor () -> Void)? { get set }
}
#endif
