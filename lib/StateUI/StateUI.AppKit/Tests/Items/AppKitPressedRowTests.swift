// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitPressedRowTests: XCTestCase {
    func testReplacingThePressedRowCannotOpenItsReplacement() throws {
        let data = State(wrappedValue: [1, 2, 3])
        var opened: [Int] = []
        let host = AppKitRuntime.running(reducesMotion: true) {
            ItemsView(data.wrappedValue, id: \.self) { Text("Row \($0)").height(48) }
                .width(300).height(200).onItemActivated { opened.append($0) }
        }
        defer { host.finish() }
        let list = try XCTUnwrap(host.nativeViews(AppKitItemsView.self).first)
        let collection = list.collection
        let window = try XCTUnwrap(collection.window)
        let path = IndexPath(item: 0, section: 0)
        func settle(_ label: String) throws {
            for _ in 0..<100 {
                guard !AppKitRuntime.views(NSTextField.self, in: collection).contains(where: { $0.stringValue == label })
                else { break }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
                host.runtime.pump.turn()
                window.layoutIfNeeded()
            }
            let cell = try XCTUnwrap(collection.item(at: path)?.view)
            XCTAssertTrue(AppKitRuntime.views(NSTextField.self, in: cell).contains { $0.stringValue == label })
        }
        try settle("Row 1")
        let cell = try XCTUnwrap(collection.item(at: path)?.view)
        let point = cell.convert(NSPoint(x: cell.bounds.midX, y: cell.bounds.midY), to: nil)
        func event(_ type: NSEvent.EventType) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0))
        }
        collection.mouseDown(with: try event(.leftMouseDown))
        data.wrappedValue = [4, 2, 3]
        try settle("Row 4")
        XCTAssertEqual(collection.indexPathForItem(at: collection.convert(point, from: nil)), path)
        collection.mouseUp(with: try event(.leftMouseUp))
        host.runtime.pump.turn()
        XCTAssertEqual(opened, [], "The press belonged to row 1, never to row 4")
        collection.mouseDown(with: try event(.leftMouseDown))
        collection.mouseUp(with: try event(.leftMouseUp))
        host.runtime.pump.turn()
        XCTAssertEqual(opened, [4])
    }
}
