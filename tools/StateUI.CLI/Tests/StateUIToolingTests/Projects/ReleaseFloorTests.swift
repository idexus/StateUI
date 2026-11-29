// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import XCTest

/// The oldest release the tool makes an application from is the editor's too: the editor offers no release the tool
/// refuses, and refuses none the tool takes.
final class ReleaseFloorTests: XCTestCase {
    func testTheEditorsOldestReleaseIsTheTools() throws {
        let editor = ProjectReaderTests.repository.appendingPathComponent("editors/VSCode")
        let manifest = try JSONSerialization.jsonObject(
            with: Data(contentsOf: editor.appendingPathComponent("package.json"))) as? [String: Any]
        let configuration = (manifest?["contributes"] as? [String: Any])?["configuration"] as? [String: Any]
        let setting = (configuration?["properties"] as? [String: Any])?["stateui.minimumRelease"] as? [String: Any]
        XCTAssertEqual(setting?["default"] as? String, Release.oldestUsable, "the editor's setting")

        let source = try String(contentsOf: editor.appendingPathComponent("Sources/extension.ts"), encoding: .utf8)
        let floor = source.firstMatch(of: #/const releaseFloor = "([0-9.]+)"/#).map { String($0.1) }
        XCTAssertEqual(floor, Release.oldestUsable, "the editor's floor, the least it offers whatever the setting says")
        XCTAssertNotNil(source.firstMatch(of: #/get<string>\("minimumRelease", releaseFloor\)/#), "the setting's fallback")
    }
}
