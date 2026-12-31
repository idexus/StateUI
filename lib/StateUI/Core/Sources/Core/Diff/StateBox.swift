// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What the differ needs of any state box without knowing its value's type.
@MainActor
protocol StateBox: AnyObject {
    /// Takes over `other`'s storage when it is a box of the same value type.
    func adopt(from other: AnyObject)

    /// The storage this box holds after adoption - what says two boxes are one state.
    var lender: AnyObject { get }

    /// Whether the storage the box holds has its name: a state the walk met before has.
    var isNamed: Bool { get }

    /// Tells the box the property the author declared it as, spelled as the walk reached it (AuthorNamed.swift).
    func named(_ path: String)
}

extension StateBox {
    /// A borrowed value and an author's own class answer to no name.
    var isNamed: Bool { true }

    /// A borrowed value and an author's own class answer to no name.
    func named(_ path: String) {}
}
