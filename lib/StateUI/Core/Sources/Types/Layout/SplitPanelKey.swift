// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Who a panel is across launches: its `id(_:)`'s own text or number, else its place among the panels - never a
/// hash, which a process seeds anew.
/// Design: docs/design/host/layout.md#a-split-views-layout-kept
public enum SplitPanelKey: Hashable, Sendable, Codable {
    /// A string identity, including a string-backed enum case.
    case text(String)
    /// An integer identity, including an integer-backed enum case.
    case number(Int)
    /// The zero-based position of a panel with no text or integer identity of its own.
    case position(Int)

    /// The key of a panel identified by `identity`, standing `position`th among the panels.
    init(_ identity: AnyHashable?, position: Int) {
        func spelled(_ value: Any) -> SplitPanelKey? {
            if let text = value as? String { return .text(text) }
            if let integer = value as? any BinaryInteger, let number = Int(exactly: integer) { return .number(number) }
            return nil
        }
        guard let base = identity?.base else { self = .position(position); return }
        if let key = spelled(base) { self = key; return }
        let raw = (base as? any RawRepresentable)?.rawValue
        self = raw.flatMap(spelled) ?? .position(position)
    }
}
