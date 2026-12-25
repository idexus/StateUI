import XCTest
import StateUI
import StateUITesting
@testable import StudioUI

@MainActor final class StudioPanelStyleTests: XCTestCase {
    func testPanelCommandsAndTabsHaveTheSameBareAppearanceAsTheMenu() async throws {
        let session = DeskSession(documents: StudioDocuments())
        let panel = try XCTUnwrap(session.layout.current.groups.first { $0.region == .editors })
        let window = try await TestWindow(motionLaw: .none) {
            VStack {
                DeskTools(session: session, panel: panel).accessibilityIdentifier("commands")
                session.tabButton(.source(.readme)) {}.accessibilityIdentifier("tab")
                Menu {} label: { Label("More", icon: .more) }.panelMenuFace().accessibilityIdentifier("menu")
            }
        }
        XCTAssertEqual(try window.element("commands").value(BarElementContract.barButtonStyle), .plain)
        for id in ["tab", "menu"] {
            let button = try window.element(id)
            XCTAssertEqual(try button.value(BackgroundElementContract.background), .color(.transparent))
            XCTAssertEqual(try button.value(BorderElementContract.lineWidth), 0)
        }
        try await window.close()
    }
}
