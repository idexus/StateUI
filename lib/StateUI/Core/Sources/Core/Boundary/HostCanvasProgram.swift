// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A drawing function bound to the channels of one mounted canvas.
@_spi(Host) public struct HostCanvasProgram: Sendable {
    /// The channels in argument order, including repeated arguments and their selected lanes.
    public let inputs: [HostStateAttachment]

    /// Reads the complete frame in argument order, using the same samples as an engine.
    public let samples: @MainActor () -> [ChannelSample]?

    /// Draws at the settled size and time with all channel samples and the optional animated value.
    public let draw: @MainActor (Size, Double, [ChannelSample], [Double]?) -> MemberValue?
}

/// The change to a canvas's drawing function in a patch.
@_spi(Host) public enum HostCanvasUpdate: Sendable {
    /// Draw with the new function.
    case replace(HostCanvasProgram)
    /// Return to a drawing described by the tree.
    case clear
}
