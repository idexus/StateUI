// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

private extension WindowKind where Value == Void {
    static let second = WindowKind("rule.second")
}

/// The scene's width, as its pages last borrowed it.
@MainActor private var borrowed: Binding<Double>?

@MainActor private func borrow(_ width: Binding<Double>) { borrowed = width }

/// A page showing the scene's width on a bar, and declaring the scene's rule for it.
private struct Bar: View {
    @Binding var width: Double

    var body: some View {
        let _ = borrow($width)

        VStack { Rectangle().width($width).height(12) }
            .motionLaw(Bars.rule, for: $width)
    }
}

/// A scene whose windows share one width: the first, and as many more as are opened.
private struct Bars: Scene {
    static let rule = MotionLaw.eased(.milliseconds(900), curve: .linear)

    @State private var width = 140.0

    var body: some Scene {
        WindowGroup { Bar(width: $width) }
        WindowGroup(.second) { Bar(width: $width) }
    }
}

private struct BarsApplication: Application {
    var body: some Scene { Bars() }
}

/// The rule a view declares for a binding, declared by two windows of one scene: the same motion from both is one
/// rule, and a window that opens or closes while the state travels cuts nothing.
@MainActor
final class MotionRuleWindowsTests: XCTestCase {
    private let renders = Renders()

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        borrowed = nil
        Renderer.shared.setApplication(BarsApplication())
    }

    override func tearDown() async throws {
        OpenScenes.shared.reset()
    }

    private func render() {
        renders.render(OpenScenes.shared.tree(of: Renderer.shared.madeApplication()!))
    }

    private var application: ApplicationSession { StandardEnvironment.application }

    /// TWO WINDOWS OF ONE SCENE AGREE ON THE RULE: the second opens while the width travels and closes before it
    /// arrives - the movement goes on under the rule throughout, nothing is said, and the rule is one.
    func testAWindowOpeningAndClosingMidMovementCutsNothing() async throws {
        render()
        let width = try XCTUnwrap(borrowed)
        let key = ObjectIdentifier(width.storage)

        let run = width.journey.move(to: 260)
        XCTAssertEqual(width.storage.journeyLanes?.motion, Bars.rule, "the scene's rule is the law")

        try await application.openWindow(.second)
        render()
        XCTAssertEqual(OpenScenes.shared.list.first?.windows.count, 2)
        XCTAssertNil(run.outcome, "a second window agreeing cut the movement")
        XCTAssertEqual(width.storage.journeyLanes?.destination, 260)
        XCTAssertNotEqual(width.storage.journeyLanes?.value, 260, "landed where it was bound")
        XCTAssertEqual(Renderer.shared.motionRules.rule(of: key, part: nil), .one(Bars.rule))

        try await application.closeWindow(.second)
        render()
        XCTAssertEqual(OpenScenes.shared.list.first?.windows.count, 1)
        XCTAssertNil(run.outcome, "the window closing cut the movement")
        XCTAssertNotEqual(width.storage.journeyLanes?.value, 260)
        XCTAssertEqual(Renderer.shared.motionRules.rule(of: key, part: nil), .one(Bars.rule))
        XCTAssertFalse(hasComplained("rule.second"), "two windows agreeing were said to differ")

        width.wrappedValue = 180
        XCTAssertEqual(width.storage.journeyLanes?.motion, Bars.rule, "the next destination under the rule still")
    }
}
