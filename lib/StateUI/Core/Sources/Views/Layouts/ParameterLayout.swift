// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A layout that places its views by parameters, in the type its author
/// declared for them: what gives an aim on it the key `\.parameters`.
///
///     try board.move(\.parameters, to: Table(x: 2, zoom: 1))
public protocol ParameterLayout {
    /// The parameters the layout places its views by.
    associatedtype Parameters: LayoutParameters
}

extension MotionLayout: ParameterLayout {}
