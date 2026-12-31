// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

@_spi(Host) extension MountedElement {
    /// A pointer's tap at `point` in this window's own space, at `time` on the pointer's clock: its place in the
    /// window's run, counted as the platform counts a double click - by the window, whichever view the tap lands on,
    /// measured as `measured` measures it as the tap comes. The run lives and ends with the window.
    /// Design: docs/design/host/runtime.md#a-run-of-taps
    public func placeInRun(ofTapAt point: Point, time: Duration, measured: TapRun) -> Int {
        var run = TapRun(measured, after: windowTapRun)
        let place = run.tapped(at: point, time: time)
        windowTapRun = run
        return place
    }
}
