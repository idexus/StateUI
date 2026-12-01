// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a panel's own controls ask of the layout: each the edit a program would make.
enum SplitWorkspaceAction: Sendable {
    case select(SplitTabID)
    case activate(SplitNodeID)
    case split(SplitNodeID, toward: SplitEdge)
    case move(SplitSource, to: SplitTarget)
    case close(SplitSource)
    case openSeparately(String)

    func apply<Item: SplitItem>(to layout: inout SplitLayout<Item>) throws {
        switch self {
        case .select(let tab): try layout.select(tab)
        case .activate(let group): try layout.activate(group)
        case let .split(group, edge): _ = try layout.split(group, toward: edge)
        case let .move(source, target): try layout.move(source, to: target)
        case .close(let source): try layout.close(source)
        case .openSeparately: break
        }
    }
}
