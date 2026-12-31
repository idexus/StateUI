// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A menu entry's marks (`StateUIMenus`).
enum AndroidMenuMark: Int32 {
    case disabled = 4, destructive = 8, onBar = 16, withText = 32, checkable = 64, checked = 128, counted = 2048
    case label = 4096, exclusive = 8192
}
