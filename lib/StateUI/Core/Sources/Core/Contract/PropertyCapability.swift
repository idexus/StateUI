// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What may be done to a property beyond describing it, said by the type of
/// its declaration.
public protocol PropertyCapability: Sendable {}

/// The capabilities a property is declared with.
public enum PropertyCapabilities {
    /// Said by its description alone.
    public enum Described: PropertyCapability {}

    /// A movement may be sent to it.
    public enum Moving: PropertyCapability {}
}
