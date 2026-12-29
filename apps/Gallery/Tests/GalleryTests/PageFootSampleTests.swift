// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

@MainActor
final class PageFootSampleTests: XCTestCase {
    func testTheCapsuleProvidesTheMessageEditorsOnlyFrame() async throws {
        let layout = TestLayout(size: Size(width: 720, height: 900))
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) { PageFootSample() }
        try window.element("pageFoot.open").send(.activate)
        try await window.flush()
        let field = try window.element("pageFoot.message")
        XCTAssertEqual(try field.value(BorderElementContract.lineWidth), 0)
        try await field.perform(.focus)
        try await field.perform(.type("One\nTwo"))
        try await window.flush()
        XCTAssertEqual(try field.value(BorderElementContract.lineWidth), 0)
        try await window.close()
    }
}
