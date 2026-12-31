// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Where the focus is, told to the elements following it by one pass every host whose toolkit tells only that the
/// focus moved shares.
@MainActor
final class FocusReportTests: XCTestCase {
    /// An element following its focus is told as the focus comes and as it goes, its last word kept, so a pass
    /// finding it where it was tells nothing; one following nothing is not asked.
    func testTheFocusIsToldOnceWhereItMoved() throws {
        let application = FocusApplication()
        Renderer.shared.setApplication(application)
        let runtime = HostRuntime.still()
        runtime.connectWindow()
        runtime.pump.turn()
        let root = try XCTUnwrap(runtime.tree.root)
        let following = try XCTUnwrap(root.first(id: .named("name")))
        var holder: ElementID? = .named("name")
        var asked: [ElementID] = []
        let pass = {
            root.reportFocus(in: runtime) { element in
                asked.append(element.id)
                return element.id == holder
            }
        }

        pass()
        XCTAssertIdentical(runtime.tree.root, root, "the first event keeps the focus reporter mounted")
        XCTAssertTrue(following.reportedFocus, "told it came")
        pass()
        XCTAssertTrue(following.reportedFocus)
        holder = nil
        pass()
        XCTAssertFalse(following.reportedFocus, "told it went")
        XCTAssertEqual(application.heard, [true, false], "a repeated pass raises no second event")
        XCTAssertEqual(Set(asked), [.named("name")], "what follows nothing is not asked")
    }
}

private final class FocusApplication: Application {
    var heard: [Bool] = []

    var body: some Scene {
        WindowGroup {
            VStack {
                Button("Name")
                    .onEvent(FocusElementContract.isFocusedChanged) { self.heard.append($0) }
                    .id("name")
                Text("Note").id("note")
            }
        }
    }
}
