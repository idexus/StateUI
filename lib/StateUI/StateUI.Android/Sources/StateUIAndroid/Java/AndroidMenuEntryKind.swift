// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A menu's entry, in its lowest bits (`StateUIMenus`).
enum AndroidMenuEntryKind: Int32 {
    case item = 0, menu = 1, end = 2, separator = 3
}
