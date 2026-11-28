// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A bar's own button apart from its navigation button, by the place it tells the host (`StateUIBar`).
enum AndroidBarButtonPlace: Int32 {
    case afterNavigation = 0, atEnd = 1
}
