// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The states read at and below an element, which a walk asks before it enters the element: exactly, while they
/// are few, so the same write enters the same elements on every run.
/// Design: docs/design/core/identity-and-diffing.md#a-subtree-nobody-reads
enum SubtreeReads: Equatable {
    /// Every state read at or below the element.
    case states(Set<ObjectIdentifier>)

    /// More states than `limit`: every walk enters the element and asks its children one by one.
    case many

    /// The most states a subtree's set holds.
    static let limit = 8

    /// What an element reading `own` over `children` comes to.
    @MainActor
    init(own: Set<ObjectIdentifier>, children: [RenderedNode]) {
        var states = own
        for child in children where states.count <= Self.limit {
            guard case .states(let below) = child.readBelow else {
                self = .many
                return
            }
            // A child's set holding all of it is shared rather than copied.
            if below.count > states.count, states.isSubset(of: below) {
                states = below
            } else if !below.isSubset(of: states) {
                states.formUnion(below)
            }
        }
        self = states.count <= Self.limit ? .states(states) : .many
    }

    /// Whether nothing at or below the element reads one of `changed`.
    func isDisjoint(with changed: Set<ObjectIdentifier>) -> Bool {
        switch self {
        case .states(let states): states.isDisjoint(with: changed)
        case .many: false
        }
    }
}
