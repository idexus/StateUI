// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension HostDisplayInfo {
    /// A screen `width` by `height` pixels as it stands now, turned `quarterTurns` quarters from its natural
    /// orientation: landscape where it is at least as wide as it is tall. A `refreshRate` of nought - the
    /// platform not saying - is none.
    public init(width: Double, height: Double, density: Double, quarterTurns: Int, refreshRate: Double) {
        let rotations: [DisplayRotation] = [.none, .quarter, .half, .threeQuarters]
        self.init(
            width: width, height: height, density: density, orientation: width >= height ? .landscape : .portrait,
            rotation: rotations[(quarterTurns % 4 + 4) % 4], refreshRate: refreshRate > 0 ? refreshRate : nil)
    }

    /// A screen `width` by `height` pixels that turns with nothing.
    public init(width: Double, height: Double, density: Double, refreshRate: Double) {
        self.init(width: width, height: height, density: density, quarterTurns: 0, refreshRate: refreshRate)
    }
}
