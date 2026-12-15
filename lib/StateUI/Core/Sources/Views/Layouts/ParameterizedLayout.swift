// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A layout that places its views by parameters, in the type its author
/// declared for them: what gives it the key `\.parameters`.
///
///     board.samples(\.parameters) { (shown: Table) in zoom = shown.zoom }
public protocol ParameterizedLayout {
    /// The parameters the layout places its views by.
    associatedtype Parameters: LayoutParameters
}

extension PlacementLayout: ParameterizedLayout where Parameters: LayoutParameters {}
