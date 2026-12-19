// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUITooling
import StateUIToolingProtocol
import XCTest

final class TestCommandTests: XCTestCase {
    /// A DEVICE A HOST'S SUITE TAKES NONE OF IS REFUSED BEFORE ANYTHING RUNS: an application's or an editor's run of
    /// a host suite goes the repository's road, which says the device would go unused.
    func testAnUnusedDeviceIsRefusedBeforeSwiftRuns() async throws {
        #if os(macOS)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("test-run-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let json = #"{"schemaVersion":1,"repository":true,"suites":[{"id":"host:appkit","runner":"host","host":"appkit","package":"Host","product":"M","apiModules":["M"],"conformance":"ConformanceTests"}],"checks":{"api.module":{"suite":"host:appkit","selectors":["APITests"]}}}"#
        try Data(json.utf8).write(to: root.appendingPathComponent("stateui-tests.json"))
        let (swift, invoked) = (root.appendingPathComponent("swift"), root.appendingPathComponent("invoked"))
        let script = """
            #!/bin/sh
            touch '\(invoked.path)'
            case "$*" in *--show-bin-path*) echo '\(root.path)' ;; *) echo 'Executed 1 test, with 0 failures' ;; esac
            """
        try Data(script.utf8).write(to: swift)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)

        let result = try await ProcessRunner().run(ProcessRequest(
            .path(Stateui.path), arguments: ["test", "run", "--suite", "Host", "--host", "appkit", "--filter", "PageTests", "--device", "Unused"],
            environment: .inherited.setting("SWIFT_BIN", to: swift.path), workingDirectory: root.path, timeout: .seconds(30)))
        XCTAssertFalse(result.succeeded)
        XCTAssertFalse(FileManager.default.fileExists(atPath: invoked.path), "a local run started with an unused device")
        #endif
    }
}
