// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A row of `items`, `gap` apart, moved a gap a unit of `phase`: every view the body `bodies`, the first of
/// them `own` where one is given.
struct RowLayout: View {
    let items: Binding<[Int]>
    let gap: Binding<Double>
    let phase: Binding<Double>
    var bodies: LayoutBody
    var own: LayoutBody?
    var settled: RestCount?

    var body: some View {
        let (shown, apart, own, settled) = (items.wrappedValue, gap.wrappedValue, own, settled)
        let first = shown.first

        return Layout(shown, parameters: phase) { item in
            if let own, item == first {
                Text("\(item)").layoutBody(own)
            } else {
                Text("\(item)")
            }
        } placements: { _, at in
            shown.indices.map { Placement(Rect(x: (Double($0) - at) * apart, y: 0, width: 10, height: 10)) }
        }
        .layoutBodies(bodies)
        .onSettled { _ in settled?.count += 1 }
        // The parameters land where they are written.
        .motionLaw(.none, for: phase)
    }
}

/// How many times a layout said it came to rest.
final class RestCount {
    var count = 0
}

/// The states a test moves, and the row built on them.
@MainActor
struct RowScene {
    let items = State(wrappedValue: [0, 1, 2])
    let gap = State(wrappedValue: 100.0)
    let phase = State(wrappedValue: 0.0)

    func bench(
        bodies: LayoutBody, own: LayoutBody? = nil, settled: RestCount? = nil, reducesMotion: Bool = false
    ) throws -> RowBench {
        let row = RowLayout(
            items: items.projectedValue, gap: gap.projectedValue, phase: phase.projectedValue, bodies: bodies,
            own: own, settled: settled)
        return try RowBench(reducesMotion: reducesMotion) { row }
    }
}

/// A page on a real runtime whose native halves keep nothing: mounted, its layout told a room, and turned frame
/// by frame on a clock wound by hand.
@MainActor
final class RowBench {
    let runtime: HostRuntime
    let layout: MountedElement
    let clock = WoundClock()

    init(reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View) throws {
        Renderer.shared.setApplication(OneWindowApplication(page: page))
        runtime = HostRuntime(clock: clock, reducesMotion: { reducesMotion }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        layout = try XCTUnwrap(runtime.tree.root?.first(type: .layout))
        layout.reportFrame([0, 0, 300, 200, 0, 0, 0, 0], in: runtime)
        frames(2)
    }

    /// `count` frames of the display, a turn before each.
    func frames(_ count: Int) {
        for _ in 0..<count {
            runtime.pump.turn()
            clock.time += 16
            runtime.displayCycle.frame(now: clock.time)
        }
    }

    /// Where the layout's views are shown now, across.
    var shown: [Double] { layout.placements?.places.map(\.bounds.x) ?? [] }

    var placements: [HostPlacement] { layout.placements?.places ?? [] }
}
