// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import StateUI

/// An element of an extension's own whose host writes what it measures into a state - a feed: what the trials
/// of a feed's own rules are made of.
enum CaliperContract: ElementContract {
    static let nodeType: NodeType = "Test.Caliper"
    static let tiers: [any Tier.Type] = [ViewContract.self]

    static let measured = ElementProperty<Self, Rect>("measured")

    static let members: [any ContractMember] = [measured]
}

/// The caliper's view.
struct Caliper: ElementView {
    var node = Node(contract: CaliperContract.self)

    /// The caliper, its host writing what it measures into `state`.
    func measured(into state: Binding<Rect>) -> Modified {
        setValue(CaliperContract.measured, on: state, as: .feed)
    }
}
