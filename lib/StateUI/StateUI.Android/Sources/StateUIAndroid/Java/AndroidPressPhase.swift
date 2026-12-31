// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A press's step the listener tells (`StateUIGestures`).
enum AndroidPressPhase: Int32 {
    case down = 0, move = 1, letGo = 2, taken = 3
}
