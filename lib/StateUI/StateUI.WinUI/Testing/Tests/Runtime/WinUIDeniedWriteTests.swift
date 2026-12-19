// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import WinSDK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

final class WinUIDeniedWriteTests: XCTestCase {
    func testDeniedReplacementLeavesNoCopyOfTheProposedBytes() throws {
        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: folder) }
        let target = folder.appendingPathComponent("draft.txt")
        try Data([1]).write(to: target)
        let path = target.path
        let lock = path.withCString(encodedAs: UTF16.self) {
            CreateFileW($0, DWORD(GENERIC_READ), DWORD(FILE_SHARE_READ), nil,
                        DWORD(OPEN_EXISTING), DWORD(FILE_ATTRIBUTE_NORMAL), nil)
        }
        guard lock != INVALID_HANDLE_VALUE, lock != nil else { return XCTFail("Could not hold the document open") }
        defer { _ = CloseHandle(lock) }
        onUIThread {
            let host = WinUIRuntime.running { Text("Files") }
            var replies: [DocumentWriteError?] = []
            let file = ChosenFile(address: path, name: "draft.txt")
            host.fileToolkit.replace(file, contents: [9, 8, 7]) { replies.append($0) }
            host.settle { !replies.isEmpty }
            XCTAssertEqual(replies.count, 1)
            XCTAssertNotNil(replies.first ?? nil, "The open handle denies replacement")
        }
        XCTAssertEqual(try Data(contentsOf: target), Data([1]))
        XCTAssertEqual(try files.contentsOfDirectory(atPath: folder.path), ["draft.txt"],
                       "Failed replacement left a second copy of the proposed contents")
    }
}
