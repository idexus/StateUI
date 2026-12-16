// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Typed frame collection metadata, confined to the UI actor.
@_spi(Host) @MainActor public struct HostFrameRequest {
    /// A frame's key, independent of authored identity.
    public internal(set) var key: AnyHashable?
    /// The key's declared type.
    public internal(set) var kind: ObjectIdentifier?
    /// Type of keys this element collects.
    public internal(set) var collects: ObjectIdentifier?
    /// Receives a settled revision and its full and clipped rectangles.
    public internal(set) var deliver: (@MainActor (UInt64, [AnyHashable: Rect], [AnyHashable: Rect]) -> Void)?
}

/// An explicit removal clears the previous frame request.
@_spi(Host) public enum HostFrameUpdate: Sendable {
    /// Replaces the request, or clears it with nil.
    case replace(HostFrameRequest?)
}
