// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A click on a control inside a view that counts its runs is the control's: a layout's card opens for a click on its
/// own part, and nothing for the click on its button, which the button takes.
@MainActor
final class AppKitCardButtonTests: XCTestCase {
    func testARealClickOnAButtonInACardIsTheButtons() throws {
        var opened: [Int] = []
        var pressed = 0
        let host = AppKitRuntime.running {
            Layout([0]) { _ in
                Button("Pin") { pressed += 1 }.width(60).height(32)
            } placements: { _ in
                [Placement(Rect(x: 0, y: 0, width: 140, height: 60))]
            }
            .onItemActivated { opened.append($0) }
            .width(140).height(60)
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let pin = try XCTUnwrap((host.runtime.tree.root?.first(type: .button)?.native as? AppKitElement)?.view)
        let card = try XCTUnwrap(pin.superview)
        let window = try XCTUnwrap(pin.window)
        window.contentView?.layoutSubtreeIfNeeded()
        window.orderFront(nil)
        // A button tracks the mouse itself, taking the release from the queue, as the system's comes; a view that
        // tracks nothing is sent both.
        func click(_ view: NSView, at local: NSPoint, tracking: Bool) throws {
            let point = view.convert(local, to: nil)
            let event = { (type: NSEvent.EventType) in
                try XCTUnwrap(NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            }
            if tracking {
                NSApp.postEvent(try event(.leftMouseUp), atStart: false)
                window.sendEvent(try event(.leftMouseDown))
                // A release no tracking took is the window's, as the system sends it.
                if let up = NSApp.nextEvent(matching: .leftMouseUp, until: Date(), inMode: .default, dequeue: true) {
                    window.sendEvent(up)
                }
            } else {
                window.sendEvent(try event(.leftMouseDown))
                RunLoop.current.run(until: Date().addingTimeInterval(0.05))
                host.runtime.pump.turn()
                window.sendEvent(try event(.leftMouseUp))
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            host.runtime.pump.turn()
        }

        let corner = NSPoint(x: card.bounds.maxX - 4, y: card.isFlipped ? card.bounds.maxY - 4 : card.bounds.minY + 4)
        XCTAssertFalse(pin.frame.contains(card.convert(corner, to: pin.superview)), "the corner is the card's own")
        try click(card, at: corner, tracking: false)
        XCTAssertEqual(opened, [0], "the card's own part opens it")

        RunLoop.current.run(until: Date().addingTimeInterval(1))
        try click(pin, at: NSPoint(x: pin.bounds.midX, y: pin.bounds.midY), tracking: true)
        XCTAssertEqual(pressed, 1, "the click pressed Pin")
        XCTAssertEqual(opened, [0], "Pin owns this click: the card opens nothing more")
    }
}
#endif
