// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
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
}
