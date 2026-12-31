// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUITooling
import StateUIToolingProtocol
import XCTest

final class RepoCommandTests: XCTestCase {
    func testLocalBuildOptionsCannotBeIgnored() async throws {
        for options in [["--suite", "host:appkit", "--thread-sanitizer"],
                        ["--suite", "core", "--device", "Ubuntu", "--configuration", "release"],
                        ["--suite", "testing", "--thread-sanitizer", "--list"]] {
            let (result, _, errors) = try await Stateui.run(["repo", "test"] + options)
            XCTAssertFalse(result.succeeded)
            XCTAssertTrue(errors.joined().contains("local SwiftPM package"))
        }
    }

    /// A suite's own options are refused with a plan before anything runs - none of them quietly dropped.
    func testASuitesOptionsAreRefusedWithAPlan() async throws {
        for options in [["--filter", "ServeCommandTests"], ["--build-only"], ["--architecture", "arm64"],
                        ["--artifact", "/tmp/apk"], ["--configuration", "release"], ["--thread-sanitizer"]] {
            let (result, _, errors) = try await Stateui.run(["repo", "test", "--plan", "portable", "--suite", "nothing"] + options)
            XCTAssertFalse(result.succeeded, "\(options)")
            XCTAssertTrue(errors.joined().contains("--suite alone"), "\(options): \(errors)")
        }
    }
}
