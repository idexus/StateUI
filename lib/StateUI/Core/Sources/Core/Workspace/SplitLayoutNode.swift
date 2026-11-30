// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

enum SplitLayoutNode: Equatable {
    case group([SplitTabID], selected: SplitTabID?)
    case branch(Orientation, [SplitNodeID])
}
