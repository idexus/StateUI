// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
import Foundation
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

/// A drop whose data another application holds: it is read on another thread, and XAML takes the drop's end on the UI
/// thread alone.
/// Design: docs/design/platforms/winui/input.md#a-drag-between-views
final class WinUIDropTests: XCTestCase {
    func testWordsDroppedFromAnotherApplicationArrive() throws {
        try onUIThread {
            let heard = State(wrappedValue: "nothing")
            let host = WinUIRuntime.running {
                ZStack { Text(heard.wrappedValue) }.width(200).height(80).onDropped { heard.wrappedValue = $0 }.id("basket")
            }
            defer { host.finish() }
            let basket = try XCTUnwrap(host.view(id: .named("basket")))

            stateui_winui_drop_from_elsewhere(basket.number, "from elsewhere", false)
            host.settle { heard.wrappedValue != "nothing" }

            XCTAssertEqual(heard.wrappedValue, "from elsewhere")
        }
    }

    func testAFileDroppedFromTheExplorerArrives() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("dropped-\(UUID().uuidString).txt")
        try Data("read".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        try onUIThread {
            let heard = State(wrappedValue: "nothing")
            let host = WinUIRuntime.running {
                ZStack { Text(heard.wrappedValue) }.width(200).height(80)
                    .onDropped(files: [FileType("Text", extensions: ["txt"])]) { files in heard.wrappedValue = files[0].name }
                    .id("basket")
            }
            defer { host.finish() }
            let basket = try XCTUnwrap(host.view(id: .named("basket")))
            let path = file.withUnsafeFileSystemRepresentation { $0.map { String(cString: $0) } ?? "" }

            stateui_winui_drop_from_elsewhere(basket.number, path.replacingOccurrences(of: "/", with: "\\"), true)
            host.settle { heard.wrappedValue != "nothing" }

            XCTAssertEqual(heard.wrappedValue, file.lastPathComponent)
        }
    }
}
