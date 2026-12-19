// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUITesting
import XCTest

/// The Files sample's update writes to the file saved last: a later save the user cancels keeps it.
@MainActor final class FilesSampleTests: XCTestCase {
    /// A CANCELLED SAVE KEEPS THE FILE SAVED BEFORE: "Update saved file" stays enabled for it.
    func testACancelledSaveKeepsTheFileSavedBefore() async throws {
        var replies = TestResponses()
        replies.saveFile { _ in TestResponses.file(named: "first.txt") }
        replies.saveFile { _ in nil }
        let window = try await TestWindow(configuration: .init(responses: replies)) { FilesSample() }

        func button(_ title: String) throws -> TestElement {
            func path(_ element: MountedElement) -> [ElementID]? {
                if element.string(TextElementContract.text.token) == title { return [element.id] }
                for child in element.children + element.slots {
                    if let tail = path(child) { return [element.id] + tail }
                }
                return nil
            }
            let place = try XCTUnwrap(path(XCTUnwrap(window.root)))
            return TestElement(window: window, finding: .control { [place] })
        }
        let update = try button("Update saved file")
        XCTAssertFalse(try update.mounted().isEffectivelyEnabled)
        try await button("Save…").perform(.activate)
        XCTAssertTrue(try update.mounted().isEffectivelyEnabled)
        try await button("Save…").perform(.activate)
        XCTAssertTrue(try update.mounted().isEffectivelyEnabled, "a cancel keeps first.txt")
        try await window.close()
    }
}
