// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

/// What a write of a chosen document says on Android, whose provider decides what the application may write.
final class AndroidDocumentWriteTests: XCTestCase {
    static var allTests: [(String, (AndroidDocumentWriteTests) -> () throws -> Void)] {
        [("testADocumentWhoseGrantIsGoneIsSaidLost", testADocumentWhoseGrantIsGoneIsSaidLost)]
    }

    /// A document the provider no longer lets the application open - its grant revoked, or never given - is lost,
    /// not read-only: the user chooses it again or saves elsewhere.
    func testADocumentWhoseGrantIsGoneIsSaidLost() throws {
        try onMainActor {
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) { Text("Files") }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let ungranted = ChosenFile(
                address: "content://com.android.externalstorage.documents/document/primary%3Astateui-ungranted.txt",
                name: "stateui-ungranted.txt")
            var said: [DocumentWriteError?] = []
            host.fileToolkit.replace(ungranted, contents: [1]) { said.append($0) }
            for _ in 0..<100 {
                guard said.isEmpty else { break }
                TestWindow.run(for: 20)
                host.runtime.pump.turn()
            }
            XCTAssertEqual(said, [.accessLost])
        }
    }
}
