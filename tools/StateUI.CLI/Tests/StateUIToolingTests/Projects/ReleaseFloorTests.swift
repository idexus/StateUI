// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

/// The oldest release the tool makes an application from is the editor's too: the editor offers no release the tool
/// refuses, and refuses none the tool takes.
final class ReleaseFloorTests: XCTestCase {
    /// The current release notes give one minimum for the tool and editor.
    func testAReleaseHasOneDocumentedToolFloor() throws {
        let file = ProjectReaderTests.repository.appendingPathComponent("CHANGELOG.md")
        let changes = try String(contentsOf: file, encoding: .utf8)
        // A section is headed by its number, a tagged release's by its number and date.
        let section = try XCTUnwrap(changes.components(separatedBy: "\n## ").first { section in
            section.prefix { !$0.isNewline }.split(separator: " ").first.map(String.init) == Release.version
        })
        let floors = section.matches(of: /The tool builds (?:with StateUI |releases from )([0-9]+\.[0-9]+\.[0-9]+)/)
        XCTAssertEqual(floors.map { String($0.1) }, [Release.oldestUsable])
    }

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

    /// A RELEASE BELOW THE FLOOR IS REFUSED BEFORE IT IS CLONED: 0.8.6 - its WinUI relay without `Projection.h`, no
    /// authoring guide - is no release this tool builds, and nothing is fetched for it.
    func testAReleaseBelowTheFloorIsRefusedBeforeItIsCloned() async throws {
        XCTAssertEqual(Release.oldestUsable, "0.9.0")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("floor-\(UUID().uuidString)")
        do {
            _ = try await ReleaseCatalog().clone("0.8.6", of: "https://example.invalid/StateUI.git", into: folder)
            XCTFail("a release below the floor was cloned")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .incompatibleLibrary)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path), "nothing fetched")
    }
}
