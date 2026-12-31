// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@testable import GalleryUI
import StateUI
import StateUITesting
import XCTest

/// A list's row as the gallery's styles dress it.
@MainActor
final class ListRowTests: XCTestCase {
    /// A row stands in a rectangle: what lights it up under the pointer or a press fills it edge to edge, the group
    /// around it rounding only its own corners - never the shape a button of its own stands in.
    func testARowLightsUpAsARectangle() async throws {
        let window = try await TestWindow(motionLaw: .none) { StyledRow() }
        try await window.flush()
        try await window.flush()

        let row = try window.element(handle("row", "A row"))
        XCTAssertEqual(try row.value(BorderElementContract.lineWidth), 0, "dressed as the gallery's row")
        XCTAssertEqual(try row.value(BorderElementContract.shape), .rectangle)
    }
}

/// A row under the gallery's style sheet, as the application wears it.
private struct StyledRow: View {
    @Environment(\.application) private var application

    var body: some View {
        ListRow("A row", summary: "What it holds") {}
            .onAppearing { application.styles = AppStyles.sheet }
    }
}
