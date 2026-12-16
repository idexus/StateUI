// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUITooling
import XCTest

final class PreviewCommandTests: XCTestCase {
    func testUnrelatedOrIncompatibleResultsFailBeforeExecutingAnyTest() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let scenario = #"{"id":"note","intent":"Save the note","initial":"Empty","suite":"Notes","test":"NoteTests/testSave"}"#
        let text = #"{"schemaVersion":1,"suites":[{"id":"Notes","runner":"swiftpm","package":"."}],"scenarios":[\#(scenario)]}"#
        try Data(text.utf8).write(to: folder.appendingPathComponent("stateui-tests.json"))
        let file = folder.appendingPathComponent("before.json")
        let previous = #"{"apiVersion":"\#(Release.newestAPIVersion)","result":{"schema":1,"mode":"start","freshState":true,"passed":true,"scenario":\#(scenario),"repeatArguments":[]}}"#
        for (contents, reason) in [("{}", "Incompatible"), (previous, "initial conditions")] {
            try Data(contents.utf8).write(to: file)
            let (result, _, errors) = try await Stateui.run(
                "preview", "--scenario", "note", "--project", folder.path, "--compare", file.path)
            XCTAssertFalse(result.succeeded)
            XCTAssertTrue(errors.joined().contains(reason), errors.joined())
        }
    }
}
