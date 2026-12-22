// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Which coordinates a measurement is answered in.
public enum CoordinateSpace: Sendable {
    /// The frame as the parent placed it: `x` and `y` are offsets inside the
    /// parent. The default.
    case parent

    /// The same rectangle with its origin converted to the window, ancestor
    /// offsets and scroll positions accounted for - and no transform, the
    /// view's or a layout's above it.
    case global

    /// Measured from where content can safely sit - past the status bar, the
    /// notch and any bar drawn above the page - so a view at the very top of
    /// its page's content reads zero on every platform. With no platform, in a
    /// test, it agrees with `.global`.
    case safeArea
}
