// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native half with no toolkit behind it, doing what every host's does with the host layer: it counts each call,
/// places a run's children in drawing order, keeps an ItemsView's cells, and says where it stands - in the bench's
/// room - where the tree reads it.
/// Design: docs/design/host/benchmarks.md#a-native-half-with-no-toolkit
@MainActor
final class CountedView: NativeElement, ViewFrameReporter {
    func measured(width: Double?, height: Double?) -> HostChildSize {
        HostChildSize(size: .zero, firstBaseline: nil)
    }
    let element: MountedElement
    private unowned let bench: Bench
    private(set) var holders: ItemHolders?

    let presentsView = true

    init(_ element: MountedElement, in bench: Bench) {
        self.element = element
        self.bench = bench
        bench.calls.made += 1
    }

    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }

    func animates(_ property: PropertyKey) -> Bool { false }

    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {
        bench.calls.applied += 1
        if element.type == .itemsView {
            if holders == nil { holders = ItemHolders(element, in: bench.runtime) }
            if !wasDescribed || changed.contains(.items) { holders?.takeEntries() }
            holders?.childrenChanged()
        }
        viewFrameReadersChanged()
        if !changed.isDisjoint(with: element.ownPlacementProperties) { place() }
    }

    func viewFrameReadersChanged() {
        if element.readsOwnFrame { bench.runtime.frames.follow(self, of: element, reads: true) }
    }

    func presentFrame(_ changed: Set<PropertyKey>) {
        bench.calls.presented += 1
        if !changed.isDisjoint(with: element.ownPlacementProperties) { place() }
    }

    func orderChildren() {}

    func arrangeChildren() {
        bench.calls.arranged += 1
        holders?.childrenChanged()
    }

    func layOutAgain() {}

    func invalidateMeasurements() {}

    func configureLayoutMotion() {}

    func directionChanged() {}

    func deactivate() {
        bench.calls.left += 1
    }

    func reportFrame() {
        element.reportFrame(
            MountedElement.frameNumbers(place: bench.room, corner: Point(x: 0, y: 0), content: Point(x: 0, y: 0)),
            in: bench.runtime)
    }

    /// The run's places, put as a host's layout puts them: in drawing order, each child at its place.
    private func place() {
        guard let run = element.placements else { return }
        for index in DrawingOrderArithmetic.of(run.places.count, placedBy: run.places, inFront: { _ in false }) {
            bench.placedAt = run.place(of: index, in: bench.room)
            bench.calls.placed += 1
        }
    }
}
