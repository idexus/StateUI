// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// The numbering a test starts on, `Renderer.clearStates()`: a fresh process's, with nothing standing of the
/// tree a test before it left.
@MainActor
final class StateNumberingTests: XCTestCase {
    private var model = Model()

    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
        model = Model()
        held = model
        Renderer.shared.setApplication(LeftApplication())
        _ = Renderer.shared.renderHost(baseline: 0)
    }

    /// CLEARING THE NUMBERING RELEASES THE TREE THAT STOOD: it names its states by number, and a number issued
    /// anew is another state's - whose channel a render of that tree would close.
    func testClearingTheNumberingReleasesTheTreeThatStood() throws {
        let taken = try XCTUnwrap(model.$level.storage.image?.number, "the page shows the state")

        Renderer.shared.clearStates()
        XCTAssertNil(Renderer.shared.rendered, "the tree outlived its numbering")

        let fade = State(wrappedValue: 1.0)
        Renders().render(Text("animated").opacity(fade.projectedValue).node)
        XCTAssertEqual(fade.number, taken, "the number the page's state had, issued anew")

        _ = Renderer.shared.renderHost(baseline: 0)
        XCTAssertEqual(
            fade.projectedValue.storage.image?.hasChannel, true,
            "a tree of the numbering before closed the channel of a state numbered after")
    }

    /// WHAT THE TREE'S LEAVING BOOKED RUNS IN NO LATER RENDER: a fresh process has nothing booked.
    func testWhatTheReleasedTreeBookedIsDropped() {
        Renderer.shared.clearStates()
        _ = Renderer.shared.renderHost(baseline: 0)

        XCTAssertEqual(model.log, [], "a handler of the tree before ran in a render after")
    }
}

/// The state the page left standing shows.
@MainActor
private final class Model {
    @State var level = 0.5
    var log: [String] = []
}

@MainActor private var held = Model()

private struct LeftApplication: Application {
    var body: some Scene {
        WindowGroup { Slider(held.$level).onDestroying { held.log.append("destroying") } }
    }
}
