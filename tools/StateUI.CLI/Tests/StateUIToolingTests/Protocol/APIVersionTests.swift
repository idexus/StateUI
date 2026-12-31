// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// The tool and the editor of one release speak one tooling API, and a client of another major is refused.
final class APIVersionTests: XCTestCase {
    /// API 2.0 ALONE: the tool and the editor speak it, a 1.x client shares no version with the tool, and a phase
    /// is written by its status alone.
    func testTheToolAndTheEditorSpeakAPI2Alone() throws {
        XCTAssertEqual(Release.apiVersions.map(\.newest), ["2.0"])
        XCTAssertNil(APIVersionRange.newestShared([APIVersionRange(major: 1, minMinor: 0, maxMinor: 9)], Release.apiVersions))
        let editor = ProjectReaderTests.repository.appendingPathComponent("editors/VSCode/Sources/Tooling/protocol.ts")
        let source = try String(contentsOf: editor, encoding: .utf8)
        XCTAssertNotNil(source.firstMatch(of: #/apiVersions: APIVersionRange\[\] = \[\{ major: 2, minMinor: 0, maxMinor: 0 \}\]/#),
                        "the editor speaks the tool's API")
        let phase = String(decoding: try JSONEncoder().encode(SuiteResult.Phase(name: "tests", status: .skipped)), as: UTF8.self)
        XCTAssertTrue(phase.contains(#""status":"skipped""#), phase)
        XCTAssertFalse(phase.contains(#""passed""#), phase)
    }
}
