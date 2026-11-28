// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

private extension WindowKind where Value == Void {
    static let secondDot = WindowKind("animator.second")
}

/// The scene's offset, as its pages last borrowed it, and how often an animator of it ran.
@MainActor private var borrowed: Binding<Double>?
@MainActor private var ran = 0
@MainActor private var built = 0

@MainActor private func borrow(_ offset: Binding<Double>) {
    borrowed = offset
    built += 1
}

/// A page showing the scene's offset, and mounting an animator for it that lands it on its next frame.
private struct Dot: View {
    @Binding var offset: Double

    var body: some View {
        let _ = borrow($offset)

        Rectangle()
            .translationX($offset)
            .engine(animating: $offset) { _, motion in
                ran += 1
                motion.finish()
                return .wait
            }
    }
}

/// A scene whose windows share one offset: the first, and as many more as are opened.
private struct Dots: Scene {
    @State private var offset = 0.0

    var body: some Scene {
        WindowGroup { Dot(offset: $offset) }
        WindowGroup(.secondDot) { Dot(offset: $offset) }
    }
}

private struct DotsApplication: Application {
    var body: some Scene { Dots() }
}

/// An animator of a state a scene's windows share, mounted by two windows: two animators, which disagree.
@MainActor
final class AnimatorWindowsTests: XCTestCase {
    private let renders = Renders()

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        (borrowed, ran, built) = (nil, 0, 0)
        Renderer.shared.setApplication(DotsApplication())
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

    /// TWO WINDOWS, EACH MOUNTING THE ANIMATOR, DISAGREE: neither runs and a movement is refused; the second
    /// window closed, the first animates again.
    func testTwoWindowsMountingTheAnimatorDisagreeUntilOneCloses() async throws {
        render()
        let offset = try XCTUnwrap(borrowed)
        _ = HostBoundary.cycle(now: 0, reducesMotion: false)
        let first = try XCTUnwrap(offset.motionChannel).move(to: 30)
        HostBoundary.cycle(now: 16, reducesMotion: false).finished.forEach { HostBoundary.complete($0.completion, as: $0.result) }
        XCTAssertEqual(first.resultSoFar, .reached(.animated), "one window's animator animates")

        try await application.openWindow(.secondDot)
        renderChanges()
        XCTAssertEqual(OpenScenes.shared.list.first?.windows.count, 2)
        XCTAssertGreaterThanOrEqual(built, 2, "the second window's page was built")
        let ranBefore = ran
        XCTAssertEqual(try XCTUnwrap(offset.motionChannel).move(to: 50).resultSoFar, .notStarted(.conflictingDeclarations))
        _ = HostBoundary.cycle(now: 32, reducesMotion: false)
        XCTAssertEqual(ran, ranBefore, "an animator ran while two windows mounted one")

        try await application.closeWindow(.secondDot)
        renderChanges()
        XCTAssertEqual(OpenScenes.shared.list.first?.windows.count, 1)
        let again = try XCTUnwrap(offset.motionChannel).move(to: 70)
        HostBoundary.cycle(now: 48, reducesMotion: false).finished.forEach { HostBoundary.complete($0.completion, as: $0.result) }
        XCTAssertGreaterThan(ran, ranBefore, "the window left alone animates again")
        XCTAssertEqual(again.resultSoFar, .reached(.animated))
    }
}
