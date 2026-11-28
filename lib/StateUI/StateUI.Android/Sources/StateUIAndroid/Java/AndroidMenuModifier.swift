// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The modifiers an item's shortcut holds (`StateUIMenus`).
enum AndroidMenuModifier: Int32 {
    case control = 256, shift = 512, alt = 1024
}
