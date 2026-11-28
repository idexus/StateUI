// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a drag listener heard (`StateUIDrags`).
enum AndroidDragEvent: Int32 {
    case started = 0, ended = 1, over = 2, left = 3, dropped = 4
}
