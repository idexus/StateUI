// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import Synchronization
import XCTest

final class WinUIPackagesTests: XCTestCase {
    /// The projection's stamp lists every pin, a line each, in the order the script writes it.
    func testTheStampListsEveryPin() {
        XCTAssertEqual(WinUIPackages.stamp.split(separator: "\n").count, WinUIPackages.pins.count)
        XCTAssertTrue(WinUIPackages.stamp.hasPrefix("microsoft.windows.cppwinrt 3.0."))
        XCTAssertThrowsError(try WinUIPackages.version(of: "microsoft.other"))
    }

    /// THE PROJECTION IS MADE ONCE, WHOEVER ASKS: two builds finding none at the same moment make it one after the
    /// other's wait - the second finds the first's standing and makes nothing, where it would have taken the folder
    /// away under the first.
    func testTwoBuildsMakeTheProjectionOnce() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("projection-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let permit = BuildPermit(folder: root.appendingPathComponent("state"))
        let projection = WinUIProjection(library: root, packages: WinUIPackages(environment: [:]), permit: permit)
        let made = Mutex(0)
        let make: @Sendable () async throws -> Void = {
            made.withLock { $0 += 1 }
            try FileManager.default.createDirectory(at: projection.folder, withIntermediateDirectories: true)
            try await Task.sleep(for: .milliseconds(300))
            try Data().write(to: projection.folder.appendingPathComponent(WinUIProjection.interop))
            try Data((WinUIPackages.stamp + "\n").utf8).write(to: projection.folder.appendingPathComponent("versions.txt"))
        }
        async let first: Void = projection.ready(reporter: BuildReporter(), making: make)
        async let second: Void = projection.ready(reporter: BuildReporter(), making: make)
        _ = try await (first, second)
        XCTAssertEqual(made.withLock { $0 }, 1, "the second found the first's")
        XCTAssertTrue(projection.isCurrent)
        XCTAssertEqual(permit.holders, [])
    }

    /// A PACKAGE STANDS WHOLE OR NOT AT ALL: unpacked beside its place and put there at once, so one found is one
    /// finished; where another fetch put it first, the second copy is dropped and the first left as it stands.
    func testAPackageIsPutInItsPlaceWhole() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("packages-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let place = root.appendingPathComponent("microsoft.example/1.0.0")
        func unpacked(_ words: String) throws -> URL {
            let staging = root.appendingPathComponent("unpacked-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
            try Data(words.utf8).write(to: staging.appendingPathComponent("microsoft.example.nuspec"))
            return staging
        }
        let (first, second) = (try unpacked("first"), try unpacked("second"))
        try WinUIPackages.place(first, at: place)
        try WinUIPackages.place(second, at: place)
        XCTAssertEqual(try String(contentsOf: place.appendingPathComponent("microsoft.example.nuspec"), encoding: .utf8), "first")
        XCTAssertFalse(FileManager.default.fileExists(atPath: first.path), "moved, not copied")
        XCTAssertFalse(FileManager.default.fileExists(atPath: second.path), "the second copy dropped")
    }

    #if os(Windows)
    /// Windows' own SHA-512 gives the digest of the standard's example.
    func testTheSystemsSHA512() throws {
        XCTAssertEqual(try WindowsHash.sha512(Data("abc".utf8)).base64EncodedString(),
                       "3a81oZNherrMQXNJriBBMRLm+k6JqX6iCp7u5ktV05ohkpkqJ0/BqDa6PCOj/uu9RU1EI2Q86A4qmslPpUyknw==")
    }
    #endif
}
