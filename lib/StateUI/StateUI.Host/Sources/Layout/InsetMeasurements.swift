// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The measurements one layout pass of an inset chain takes, the same on every host: a view measured once for each
/// proposal it is given - its width and its height, either unbounded - whether its size or its place asks it.
/// Design: docs/design/host/layout.md#an-inset-chain
@_spi(Host) @MainActor public final class InsetMeasurements {
    private struct Asked: Hashable {
        let view: ObjectIdentifier
        let width: Double?
        let height: Double?
    }

    private var sizes: [Asked: Size] = [:]

    /// None yet: a pass begins.
    public init() {}

    /// `view`'s size in a proposal of `width` and `height`: as `measuring` measured it the first time it was asked.
    public func size(of view: MountedElement, width: Double?, height: Double?, measuring: () -> Size) -> Size {
        let asked = Asked(view: ObjectIdentifier(view), width: width, height: height)
        if let size = sizes[asked] { return size }
        let size = measuring()
        sizes[asked] = size
        return size
    }
}
