// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Each icon's Material Symbols drawable, by its name among the application's resources: lowercase words joined by
/// `_`, as Android names a resource - `stateui_icon_split_right`.
extension PlatformIcon {
    var androidDrawable: String {
        "stateui_icon_" + "\(self)".map { $0.isUppercase ? "_" + $0.lowercased() : String($0) }.joined()
    }
}
