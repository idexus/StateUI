// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// The stack's path, fresh each test.
@MainActor
private enum Declaring {
    static var path = State<[Int]>(wrappedValue: [1])
}

/// A stack declaring an action around its pages.
private struct DeclaringStack: View {
    var body: some View {
        NavigationStack(Declaring.path.projectedValue) {
            Text("Root")
        } destination: { number in
            Text("Page \(number)")
        }
        .toolbar { Button("Add") {} }
    }
}

private struct DeclaringApplication: Application {
    var body: some Scene { WindowGroup { DeclaringStack() } }
}

/// What a stack declares around its pages stays the element it is as its pages change.
@MainActor
final class StackDeclarationTests: XCTestCase {
    override func setUp() async throws {
        Declaring.path = State(wrappedValue: [1])
        DeclaringApplication.register()
    }

    /// A STACK'S DECLARATION STAYS THE ELEMENT IT IS THROUGH A PUSH AND A POP: the same mount, the same native view,
    /// however many pages join or go before it.
    func testAStacksDeclarationStaysItselfThroughAPushAndAPop() throws {
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        runtime.connectWindow()
        runtime.pump.turn()
        let stack = try XCTUnwrap(runtime.tree.root?.first(type: .navigationStack))
        let declared = try XCTUnwrap(stack.slots.first)
        let native = try XCTUnwrap(declared.native as? NoView)

        Declaring.path.wrappedValue = [1, 2, 3]
        runtime.pump.turn()
        XCTAssertTrue(stack.slots.first === declared, "pushed: the same element")
        XCTAssertTrue(stack.slots.first?.native === native, "and the same view")

        Declaring.path.wrappedValue = []
        runtime.pump.turn()
        XCTAssertTrue(stack.slots.first === declared, "popped: the same element")
        XCTAssertTrue(stack.slots.first?.native === native, "and the same view")
        XCTAssertEqual(declared.lifecycle, .active)
    }

    /// AN INSET AROUND A STACK IS ITS OWN, NOT A PAGE: held apart from its pages, whole patch or sparse; the same
    /// inset in a layout is a child it arranges.
    func testAnInsetAroundAStackIsItsOwnNotAPage() throws {
        let runtime = HostRuntime(clock: WoundClock(), reducesMotion: { true }, makeNative: { _ in NoView() }, log: { _ in })
        var inset = HostPatch(id: .named("banner"), type: .safeAreaInset)
        inset.children = .arranged([HostPatch(id: .named("layer"), type: .zStack)])
        var stack = HostPatch(id: .named("stack"), type: .navigationStack)
        stack.children = .arranged([HostPatch(id: .named("root"), type: .page), inset])
        runtime.tree.apply(stack, complete: true)
        let mounted = try XCTUnwrap(runtime.tree.root)
        XCTAssertEqual(mounted.children.map(\.id), [.named("root")], "its pages alone")
        XCTAssertEqual(mounted.slots.map(\.id), [.named("banner")], "the inset its own")

        let banner = try XCTUnwrap(mounted.slots.first)
        var spaced = HostPatch(id: .named("banner"), type: .safeAreaInset)
        spaced.properties[SafeAreaInsetContract.spacing.token] = .number(12)
        var sparse = HostPatch(id: .named("stack"), type: .navigationStack)
        sparse.children = .changed([spaced])
        let accepted = runtime.tree.intake.take(sparse, generation: 2) { runtime.tree.apply($0, complete: false) }
        XCTAssertTrue(accepted, "a sparse patch to the stack's inset is no drift")
        XCTAssertTrue(mounted.slots.first === banner, "the same inset")
        XCTAssertEqual(banner.value(SafeAreaInsetContract.spacing.token), .number(12), "with its new spacing")

        var layout = HostPatch(id: .named("stackLayout"), type: .stack)
        layout.children = .arranged([inset])
        runtime.tree.apply(layout, complete: true)
        XCTAssertEqual(runtime.tree.root?.arrangedChildren.map(\.id), [.named("banner")], "a layout arranges it")
    }
}
