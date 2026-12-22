// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The pull to refresh as every host offers and reports it.
@MainActor
final class RefreshPullTests: XCTestCase {
    /// The pull is offered where the element hears it - a handler, or a state the pull writes into - unless it says
    /// otherwise, and not where it hears nothing.
    func testThePullIsOfferedWhereItIsHeard() throws {
        var handled = HostPatch(id: .named("handled"), type: .scrollView)
        handled.events = .replace([.refreshRequested: 3])
        var withheld = HostPatch(id: .named("withheld"), type: .scrollView)
        withheld.events = .replace([.refreshRequested: 4])
        withheld.properties = [.isRefreshEnabled: .bool(false)]
        var carried = HostPatch(id: .named("carried"), type: .itemsView)
        carried.driven = .replace([.isRefreshing: Self.attachment])
        let root = try mounted([handled, withheld, carried, HostPatch(id: .named("bare"), type: .scrollView)])

        XCTAssertEqual(try offer(of: "handled", in: root), .bool(true))
        XCTAssertEqual(try offer(of: "withheld", in: root), .bool(false), "the element says otherwise")
        XCTAssertEqual(try offer(of: "carried", in: root), .bool(true))
        XCTAssertNil(try offer(of: "bare", in: root), "nothing hears it")
    }

    /// A handler of the pull coming or going changes the offer the view is given, with nothing described of it.
    func testTheOfferFollowsWhatHearsThePull() throws {
        let views = Views()
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false }, makeNative: { _ in views.made() }, log: { _ in })
        runtime.tree.apply(HostPatch(id: .named("list"), type: .scrollView), complete: true)
        var heard = HostPatch(id: .named("list"), type: .scrollView)
        heard.events = .replace([.refreshRequested: 5])

        runtime.tree.apply(heard, complete: false)
        XCTAssertTrue(try XCTUnwrap(views.last).changed.contains(.isRefreshEnabled), "a handler came")
        var unheard = HostPatch(id: .named("list"), type: .scrollView)
        unheard.events = .replace([:])
        runtime.tree.apply(unheard, complete: false)
        XCTAssertTrue(try XCTUnwrap(views.last).changed.contains(.isRefreshEnabled), "and went")
    }

    /// A view the tree disables takes no pull, nor one in a branch it disables: the offer is withdrawn, and given
    /// again to the view as it is enabled.
    func testADisabledViewIsOfferedNoPull() throws {
        var disabled = HostPatch(id: .named("disabled"), type: .scrollView)
        disabled.events = .replace([.refreshRequested: 3])
        disabled.properties = [.isEnabled: .bool(false)]
        var inside = HostPatch(id: .named("inside"), type: .itemsView)
        inside.events = .replace([.refreshRequested: 4])
        var branch = HostPatch(id: .named("branch"), type: .stack)
        branch.properties = [.isEnabled: .bool(false)]
        branch.children = .arranged([inside])
        let root = try mounted([disabled, branch, HostPatch(id: .named("bare"), type: .scrollView)])

        XCTAssertEqual(try offer(of: "disabled", in: root), .bool(false), "disabled")
        XCTAssertEqual(try offer(of: "inside", in: root), .bool(false), "in a disabled branch")
        XCTAssertNil(try offer(of: "bare", in: root), "nothing hears it, disabled or not")

        let views = Views()
        let runtime = HostRuntime(
            clock: StillClock(), reducesMotion: { false }, makeNative: { _ in views.made() }, log: { _ in })
        var list = HostPatch(id: .named("list"), type: .scrollView)
        list.events = .replace([.refreshRequested: 5])
        list.properties = [.isEnabled: .bool(false)]
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.properties = [.isEnabled: .bool(false)]
        stack.children = .arranged([list])
        runtime.tree.apply(stack, complete: true)
        var enabled = list
        enabled.properties = [.isEnabled: .bool(true)]
        stack.properties = [.isEnabled: .bool(true)]
        stack.children = .arranged([enabled])
        runtime.tree.apply(stack, complete: true)
        let shown = try XCTUnwrap(views.all.last)
        XCTAssertTrue(shown.changed.contains(.isRefreshEnabled), "the view is given the offer again as it is enabled")
        XCTAssertEqual(try offer(of: "list", in: XCTUnwrap(runtime.tree.root)), .bool(true))
    }

    /// The spinner a pull shows stays where a state carries `isRefreshing` or the element describes it, and goes at
    /// once where nothing would end it.
    func testThePullsSpinnerStaysOnlyWhereSomethingEndsIt() throws {
        let runtime = HostRuntime.still()
        var carried = HostPatch(id: .named("carried"), type: .scrollView)
        carried.driven = .replace([.isRefreshing: Self.attachment])
        var described = HostPatch(id: .named("described"), type: .scrollView)
        described.properties = [.isRefreshing: .bool(false)]
        let root = try mounted([carried, described, HostPatch(id: .named("bare"), type: .scrollView)], in: runtime)

        XCTAssertTrue(try XCTUnwrap(root.first(id: .named("carried"))).reportRefreshRequested(in: runtime))
        XCTAssertTrue(try XCTUnwrap(root.first(id: .named("described"))).reportRefreshRequested(in: runtime))
        XCTAssertFalse(try XCTUnwrap(root.first(id: .named("bare"))).reportRefreshRequested(in: runtime))
    }

    /// A state of `isRefreshing` the pull writes into.
    private static let attachment = HostStateAttachment(state: 901, direction: .inOut, door: .plain, laneKind: .bool)

    /// `children` mounted in a stack.
    private func mounted(_ children: [HostPatch], in runtime: HostRuntime = .still()) throws -> MountedElement {
        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged(children)
        runtime.tree.apply(stack, complete: true)
        return try XCTUnwrap(runtime.tree.root)
    }

    /// The offer the view of the element `id` is given.
    private func offer(of id: String, in root: MountedElement) throws -> MemberValue? {
        try XCTUnwrap(root.first(id: .named(id))).presented(.isRefreshEnabled)
    }
}

/// The views a runtime made, each saying what it was last told changed.
@MainActor
private final class Views {
    private(set) var all: [ChangedView] = []
    var last: ChangedView? { all.last }

    func made() -> ChangedView {
        let view = ChangedView()
        all.append(view)
        return view
    }
}

/// A native half saying what it was last told changed.
@MainActor
private final class ChangedView: NativeElement {
    func measured(width: Double?, height: Double?) -> HostChildSize {
        HostChildSize(size: .zero, firstBaseline: nil)
    }
    let presentsView = true
    private(set) var changed: Set<PropertyKey> = []
    func standingValue(_ property: PropertyKey) -> MemberValue? { nil }
    func animates(_ property: PropertyKey) -> Bool { false }
    func applied(changed: Set<PropertyKey>, wasDescribed: Bool) { self.changed = changed }
    func presentFrame(_ changed: Set<PropertyKey>) {}
    func deactivate() {}
    func arrangeChildren() {}
    func layOutAgain() {}
    func orderChildren() {}
    func invalidateMeasurements() {}
    func configureLayoutMotion() {}
}
