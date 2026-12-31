// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@testable import StateUIGTK
@testable import StateUIGTKDriver
import Foundation
import XCTest

/// What a write of a chosen document says on GTK, whose GIO replaces a file whole or leaves it as it was.
final class GTKDocumentWriteTests: XCTestCase {
    /// A file the provider denies writing is said read-only, and one gone is said lost - neither an unknown outcome,
    /// which would have the application check a file nothing touched.
    func testADeniedOrMissingFileSaysWhyAndKeepsItsBytes() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("gtk-write-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let locked = folder.appendingPathComponent("locked.txt")
        try Data([1, 2, 3]).write(to: locked)
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: locked.path) }

        onUIThread {
            let host = GTKRuntime.running { Text("Files") }
            var said: [String] = []
            @MainActor func write(_ name: String) {
                let file = ChosenFile(address: folder.appendingPathComponent(name).path, name: name)
                host.fileToolkit.replace(file, contents: [9]) { said.append("\(name): \(String(describing: $0))") }
            }
            write("locked.txt")
            write("gone.txt")
            host.settle { said.count == 2 }
            XCTAssertEqual(said.sorted(), ["gone.txt: Optional(StateUI.DocumentWriteError.accessLost)",
                                           "locked.txt: Optional(StateUI.DocumentWriteError.readOnly)"])
        }
        XCTAssertEqual(try Data(contentsOf: locked), Data([1, 2, 3]), "the denied file keeps its bytes")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["locked.txt"],
                       "a denied write leaves no file beside the document")
    }
}
