// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

@_spi(Host) extension FormFactor {
    /// A touch screen by its smallest width in points: a tablet from 600, a phone below.
    public static func touchScreen(smallestWidth: Double) -> FormFactor {
        smallestWidth >= 600 ? .tablet : .phone
    }
}
