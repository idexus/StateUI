// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import Synchronization
import XCTest

final class WinUIHeaderTests: XCTestCase {
    func testOnlyTheProjectionIsPrecompiledAndSharedByMatchingBuilds() async throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent("WinUI header \(UUID().uuidString)")
        defer { try? files.removeItem(at: root) }
        let permit = BuildPermit(folder: root.appendingPathComponent("locks"))
        let projection = WinUIProjection(library: root, packages: WinUIPackages(environment: [:]), permit: permit)
        let relay = projection.folder.deletingLastPathComponent().appendingPathComponent("Sources/CStateUIWinUI")
        try files.createDirectory(at: relay, withIntermediateDirectories: true)
        try files.createDirectory(at: projection.folder, withIntermediateDirectories: true)
        try Data(WinUIPackages.stamp.utf8).write(to: projection.folder.appendingPathComponent("versions.txt"))
        let sdk = projection.folder.appendingPathComponent(WinUIProjection.interop)
        try Data("#define SDK_VALUE 1\n".utf8).write(to: sdk)
        let header = relay.appendingPathComponent("Projection.h")
        let contents = """
        #include <\(WinUIProjection.interop)>
        #if !defined(_MT) || !defined(_DLL) || !__has_feature(blocks)
        #error The relay uses blocks and the dynamic C runtime
        #endif
        #if defined(DEBUG) ? defined(__OPTIMIZE__) : !defined(__OPTIMIZE_SIZE__)
        #error SwiftPM disables optimization in Debug and optimizes for size in Release
        #endif
        """
        try Data(contents.utf8).write(to: header)
        let builds = Mutex(0)
        let reporter = BuildReporter(progress: { line in
            if line.hasPrefix("precompiling") { builds.withLock { $0 += 1 } }
        })
        @Sendable func build(_ architecture: Architecture = .arm64, _ configuration: BuildConfiguration = .debug) async throws -> URL {
            let environment = try await projection.environment(
                for: architecture, configuration: configuration, tools: ToolResolver(), in: .inherited, reporter: reporter)
            return URL(fileURLWithPath: try XCTUnwrap(environment.set["STATEUI_WINUI_PCH"]))
        }
        async let app = build()
        async let suite = build()
        let (first, second) = try await (app, suite)
        XCTAssertEqual(first, second)
        XCTAssertTrue(files.fileExists(atPath: first.path))
        for name in ["Relay.h", "CStateUIWinUI.h", "Fields.cpp"] {
            try Data("#error outside the projection".utf8).write(to: relay.appendingPathComponent(name))
        }
        let again = try await build()
        XCTAssertEqual(first, again)
        XCTAssertEqual(builds.withLock { $0 }, 1)
        let release = try await build(.arm64, .release)
        let other = try await build(.x86_64)
        XCTAssertEqual(Set([first, release, other]).count, 3)
        try Data("#define SDK_VALUE 1234\n".utf8).write(to: sdk)
        _ = try await build()
        XCTAssertEqual(builds.withLock { $0 }, 4)
        let changed = try await build()
        try Data("broken".utf8).write(to: changed)
        _ = try await build()
        XCTAssertEqual(builds.withLock { $0 }, 5)
        try Data("#error invalid projection".utf8).write(to: header)
        do {
            _ = try await build()
            XCTFail("An invalid header must stop the build")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .toolFailed)
        }
        XCTAssertEqual(permit.holders, [])
    }
}
