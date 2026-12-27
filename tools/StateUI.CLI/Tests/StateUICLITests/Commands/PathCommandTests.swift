// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol
import XCTest

final class PathCommandTests: XCTestCase {
    func testImportAnswersWithOneSwiftExpressionOrOneError() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".d")
        defer { try? FileManager.default.removeItem(at: file) }
        try "M0 0 H10 Z".write(to: file, atomically: true, encoding: .utf8)
        let command = ["path", "import", "--file", file.path]
        let (imported, lines, _) = try await Stateui.run(command)
        XCTAssertTrue(imported.succeeded)
        XCTAssertTrue(lines.joined().contains("path.line(to: Point(x: 10, y: 0))"))
        let (encoded, output, _) = try await Stateui.run(command + ["--format", "json"])
        XCTAssertTrue(encoded.succeeded)
        let envelope = try ToolingJSON.decoder().decode(Envelope<String>.self, from: Data(output.joined().utf8))
        XCTAssertEqual(envelope.result, lines.joined(separator: "\n"))

        try "M0 0H10L1".write(to: file, atomically: true, encoding: .utf8)
        let (failure, partial, errors) = try await Stateui.run(command)
        XCTAssertFalse(failure.succeeded)
        XCTAssertTrue(partial.isEmpty)
        XCTAssertTrue(errors.joined().contains("character 10"))
    }
}
