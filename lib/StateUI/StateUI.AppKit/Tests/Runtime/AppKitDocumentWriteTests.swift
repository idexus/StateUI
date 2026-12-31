// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import Foundation
@_spi(Host) import StateUI
@_spi(Host) import StateUIApple
import XCTest

/// What a write of a chosen document says on Apple's platforms, which replace a file through its coordinator.
final class AppKitDocumentWriteTests: XCTestCase {
    /// A file the provider denies writing is said read-only and keeps its bytes; one gone is said lost; one writable
    /// stands with the new bytes alone.
    func testADocumentWriteSaysWhyOrStandsWritten() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("write-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let locked = folder.appendingPathComponent("locked.txt")
        let open = folder.appendingPathComponent("open.txt")
        try Data([1, 2, 3]).write(to: locked)
        try Data([1, 2, 3]).write(to: open)
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: locked.path) }
        func file(_ url: URL) -> ChosenFile { ChosenFile(address: url.path, name: url.lastPathComponent) }

        let denied = await DocumentWrite.replace(file(locked), with: [9])
        XCTAssertEqual(denied, .readOnly)
        XCTAssertEqual(try Data(contentsOf: locked), Data([1, 2, 3]), "the denied file keeps its bytes")
        let gone = await DocumentWrite.replace(file(folder.appendingPathComponent("gone.txt")), with: [9])
        XCTAssertEqual(gone, .accessLost)
        let written = await DocumentWrite.replace(file(open), with: [9])
        XCTAssertNil(written)
        XCTAssertEqual(try Data(contentsOf: open), Data([9]), "the new bytes alone")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted(),
                       ["locked.txt", "open.txt"], "no write leaves a file beside the documents")
    }

    /// A write the provider could not finish - the folder takes no file beside the document - leaves the document as
    /// it was, written whole or not at all: it failed, and the application need not check what it holds.
    func testAWholeWriteThatFailsSaysSoAndKeepsTheBytes() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("write-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let document = folder.appendingPathComponent("document.txt")
        try Data([1, 2, 3]).write(to: document)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }

        let failed = await DocumentWrite.replace(ChosenFile(address: document.path, name: "document.txt"), with: [9])
        XCTAssertEqual(failed, .failed)
        XCTAssertEqual(try Data(contentsOf: document), Data([1, 2, 3]), "the document keeps its bytes")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["document.txt"],
                       "a failed write leaves no file beside the document")
    }
}
#endif
