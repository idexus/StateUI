// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if !os(Windows)
import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// The handbook's checks the manifest names, with a stand-in for SwiftPM.
final class HandbookTests: XCTestCase {
    /// A CHECK NEEDS EVERY CLASS IT NAMES: the samples' check whose review class no longer runs fails, though its
    /// listings class passed.
    func testTheSamplesCheckFailsWithoutOneOfItsClasses() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("handbook-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"suites":[{"id":"gallery","runner":"swiftpm","package":"."}],"checks":{"samples.check":{"suite":"gallery","selectors":["ListingsTests","ReviewTests"]}}}"#
        try json.write(to: root.appendingPathComponent(TestManifest.name), atomically: true, encoding: .utf8)
        let script = """
            #!/bin/sh
            echo "Test Case '-[M.ListingsTests testListing]' passed (0.01 seconds)."
            echo 'Executed 1 test, with 0 failures'
            """
        let swift = root.appendingPathComponent("swift")
        try script.write(to: swift, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        let book = Handbook(
            checkout: root, tools: ToolResolver(environment: ["SWIFT_BIN": swift.path]),
            permit: BuildPermit(folder: root.appendingPathComponent("state")))

        let phase = try await book.samples(update: false, reporter: BuildReporter())
        XCTAssertEqual(phase.status, .failed, "the review class ran no test")
    }
}
#endif
