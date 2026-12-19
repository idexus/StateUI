// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The runs of taps a pointer makes in each window, counted as the platform counts a double click: by the window,
/// whichever view a tap lands on - a run begun on one view goes on where its next tap lands on another, so a view
/// taking one tap a run opens nothing a layout moved under the run's second click.
/// Design: docs/design/host/runtime.md#a-run-of-taps
@_spi(Host) @MainActor public final class WindowTapRuns {
    private var runs: [UInt64: TapRun] = [:]

    /// No window's run counted yet.
    public init() {}

    /// A tap at `point` in `window`'s own space, at `time` on the pointer's clock: its place in the window's run,
    /// measured as `measured` measures a double click.
    public func tapped(in window: MountedElement, at point: Point, time: Duration, measured: TapRun) -> Int {
        var run = runs[window.mount] ?? measured
        let place = run.tapped(at: point, time: time)
        runs[window.mount] = run
        return place
    }
}
