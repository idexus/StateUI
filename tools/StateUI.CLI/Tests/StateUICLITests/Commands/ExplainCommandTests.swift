// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUITooling
import StateUIToolingProtocol
import XCTest

final class ExplainCommandTests: XCTestCase {
    private static let repository = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testAnApplicationReadsTheOverloadsOfTheResolvedLibrary() async throws {
        let project = Self.repository.appendingPathComponent("apps/Studio").path
        let (result, lines, errors) = try await Stateui.run(
            "explain", "TextEditor.selection", "--project", project, "--format", "json")
        XCTAssertTrue(result.succeeded, errors.joined())
        let envelope = try ToolingJSON.decoder().decode(
            Envelope<SymbolExplanation>.self, from: Data(lines.joined(separator: "\n").utf8))
        let page = envelope.result.text(full: true)
        XCTAssertTrue(page.contains("Binding<TextSelection>"))
        XCTAssertTrue(page.contains("selection(_ value: TextSelection)"))
        XCTAssertTrue(page.contains("ReviewTests/testSelection"))
        XCTAssertTrue(page.contains("TextInput"))
        XCTAssertFalse(page.contains("import GalleryUI"))
    }

    func testTheSelectedHostHasItsOwnVerdict() async throws {
        let (result, lines, errors) = try await Stateui.run(
            "explain", "Toolbar.barButtonStyle", "--checkout", Self.repository.path, "--host", "uikit", "--full")
        XCTAssertTrue(result.succeeded, errors.joined())
        let page = lines.joined(separator: "\n")
        XCTAssertTrue(page.contains("uikit  ☑️"))
        XCTAssertTrue(page.contains("BarElement"))
        XCTAssertTrue(page.contains(".barButtonStyle(.plain)"))
        XCTAssertFalse(page.contains("android  "))
    }

    func testAReceiverOutsideTheCheckoutNeedsAProjectOrExplicitCheckout() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let (result, _, errors) = try await Stateui.run("explain", "Toolbar", "--project", folder.path)
        XCTAssertFalse(result.succeeded)
        XCTAssertTrue(errors.joined().contains("--checkout"))
    }
}
