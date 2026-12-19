// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) @testable import StateUIConformance
import XCTest

/// A driver that holds no keyboard and performs nothing passes no case needing the keyboard: a case proves its key
/// reached a view that holds it, not merely that nothing happened.
@MainActor final class IdleDriverTests: XCTestCase {
    func testReturnInAListSelectingManyNeedsTheListToHoldTheKeyboard() throws {
        let example = try XCTUnwrap(ItemsViewFamily.cases.first { $0.name == "returnOpensNothingInAListSelectingMany" })
        let harness = CaseHarness(driver: IdleDriver(), case: example.name, report: { _ in })
        do {
            try example.body(harness)
        } catch is DriverCannot {
            return
        }
        XCTAssertGreaterThan(harness.failures, 0, "a list that never held the keyboard proves nothing of Return")
    }

    /// A list of four, the last selected, mounted with no toolkit: it is never focused and performs nothing.
    @MainActor private final class IdleDriver: HostDriver {
        let host = "Idle"
        let register = HostRegister(records: [])
        let cannot: [String: String] = [:]
        let runtime = HostRuntime(clock: Clock(), reducesMotion: { true }, makeNative: { _ in Row() }, log: { _ in })

        func start(clock: DriverClock?, reducesMotion: Bool,
                   @ViewBuilder _ page: @escaping @MainActor () -> any View) -> MountedTree {
            let ids = ["zero", "one", "two", "three"]
            var patch = HostPatch(id: .named("list"), type: ItemsViewContract.nodeType)
            patch.properties[ItemsViewContract.items.token] = ItemsEntries(sections: [.init("s", items: ids)]).memberValue
            patch.properties[ItemsViewContract.selectedItems.token] = .strings(["three"])
            patch.children = .arranged(ids.map { HostPatch(id: .named($0), type: TextContract.nodeType) })
            runtime.tree.apply(patch, complete: true)
            return runtime.tree
        }
        func focused(_ element: MountedElement) throws -> Bool { false }
        func perform(_ act: DriverAction, on element: MountedElement) throws {}
        func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? { element.value(property) }
        func step() {}
        func turn() {}
        func frame() {}
        func close() {}
    }

    @MainActor private final class Clock: FrameClock {
        let now: () -> Double = { 0 }
        var held = false
        var onFrame: ((Double) -> Void)?
    }

    @MainActor private final class Row: NativeElement {
        let presentsView = true
        func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
        func animates(_ property: PropertyKey) -> Bool { false }
        func applied(changed: Set<PropertyKey>, wasDescribed: Bool) {}
        func presentFrame(_ changed: Set<PropertyKey>) {}
        func measured(width: Double?, height: Double?) -> HostChildSize {
            HostChildSize(size: .zero, firstBaseline: nil)
        }
        func arrangeChildren() {}
        func orderChildren() {}
        func invalidateMeasurements() {}
        func configureLayoutMotion() {}
        func deactivate() {}
    }
}
