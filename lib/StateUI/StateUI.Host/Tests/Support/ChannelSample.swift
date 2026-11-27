// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension Binding where Value: ChannelValue {
    /// Where the host shows the state on its last frame, as an engine sampling it is handed it - nil where nothing
    /// shows it: a test's read of the channel.
    @MainActor
    var channelSample: MotionSample<Value>? {
        storage.shownChannel?.sample?.motion(Value.self, at: Renderer.shared.board.frameTime)
    }
}
