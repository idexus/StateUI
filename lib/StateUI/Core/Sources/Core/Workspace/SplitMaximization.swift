// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One maximized group or branch: what was asked for, a node or a tab's group, and the scope it fills - its nearest
/// marked ancestor, or the whole workspace. The order of a layout's maximizations is the order they were asked for.
/// Design: docs/design/core/workspace.md#maximizing
struct SplitMaximization: Equatable {
    enum Target: Equatable {
        case node(SplitNodeID)
        case tab(SplitTabID)
    }

    let target: Target
    let scope: SplitNodeID?
}
