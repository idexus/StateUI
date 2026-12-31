// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

private extension WindowKind where Value == Void {
    static let second = WindowKind("law.second")
}

/// The scene's width, as its pages last borrowed it.
@MainActor private var borrowed: Binding<Double>?
@MainActor private var built = 0

@MainActor private func borrow(_ width: Binding<Double>) {
    borrowed = width
    built += 1
}

/// A page showing the scene's width on a bar, and declaring the scene's law for it.
private struct Bar: View {
    @Binding var width: Double

    var body: some View {
        let _ = borrow($width)

        VStack { Rectangle().width($width).height(12) }
            .motionLaw(Bars.law, for: $width)
    }
}

/// A scene whose windows share one width: the first, and as many more as are opened.
private struct Bars: Scene {
    static let law = MotionLaw.eased(.milliseconds(900), curve: .linear)

    @State private var width = 140.0

    var body: some Scene {
        WindowGroup { Bar(width: $width) }
        WindowGroup(.second) { Bar(width: $width) }
    }
}

private struct BarsApplication: Application {
    var body: some Scene { Bars() }
}

/// The law a view declares for a binding, declared by two windows of one scene: the same motion from both is one
/// law, and a window that opens or closes while the state travels cuts nothing.
@MainActor
final class MotionDeclarationsWindowsTests: XCTestCase {
    private let renders = Renders()

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        (borrowed, built) = (nil, 0)
        Renderer.shared.setApplication(BarsApplication())
    }

    override func tearDown() async throws {
        OpenScenes.shared.reset()
    }

    private func render() {
        renders.render(OpenScenes.shared.tree(of: Renderer.shared.madeApplication()!))
    }

    /// Renders again what a window opening or closing changed, as the renderer does.
    private func renderChanges() {
        _ = renders.revisit(changed: Renderer.shared.pendingChanges)
    }

    private var application: ApplicationSession { StandardEnvironment.application }

    /// TWO WINDOWS OF ONE SCENE AGREE ON THE LAW: the second opens while the width travels and closes before it
    /// arrives - the movement goes on under the law throughout, nothing is said, and the law is one.
    func testAWindowOpeningAndClosingMidMovementCutsNothing() async throws {
        render()
        let width = try XCTUnwrap(borrowed)
        let key = ObjectIdentifier(width.storage)

        let run = try XCTUnwrap(width.motionChannel).move(to: 260)
        XCTAssertEqual(width.storage.channelLanes?.law, Bars.law, "the scene's law is the law")

        try await application.openWindow(.second)
        renderChanges()
        XCTAssertEqual(OpenScenes.shared.list.first?.windows.count, 2)
        XCTAssertGreaterThanOrEqual(built, 2, "the second window's page was built")
        XCTAssertNil(run.resultSoFar, "a second window agreeing cut the movement")
        XCTAssertEqual(width.storage.channelLanes?.destination, 260)
        XCTAssertNotEqual(width.storage.channelLanes?.value, 260, "landed where it was bound")
        XCTAssertEqual(Renderer.shared.motionDeclarations.declared(for: key, part: nil), .one(Bars.law))

        try await application.closeWindow(.second)
        renderChanges()
        XCTAssertEqual(OpenScenes.shared.list.first?.windows.count, 1)
        XCTAssertNil(run.resultSoFar, "the window closing cut the movement")
        XCTAssertNotEqual(width.storage.channelLanes?.value, 260)
        XCTAssertEqual(Renderer.shared.motionDeclarations.declared(for: key, part: nil), .one(Bars.law))
        XCTAssertFalse(hasComplained("law.second"), "two windows agreeing were said to differ")

        width.wrappedValue = 180
        XCTAssertEqual(width.storage.channelLanes?.law, Bars.law, "the next destination under the law still")
    }
}
