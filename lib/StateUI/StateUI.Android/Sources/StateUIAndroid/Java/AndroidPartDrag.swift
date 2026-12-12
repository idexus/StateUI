// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How far a part's drag has come (`StateUIDrags.Part`): begun, moved, let go where its local surface took it, cancelled.
enum AndroidPartDrag: Int32 {
    case began = 0, moved = 1, ended = 2, cancelled = 3
}
