// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor final class AppKitButtonLabelTests: XCTestCase {
    func testAnIconOnlyMenuKeepsTheHeightOfALineWithAndWithoutAnArrow() throws {
        let host = AppKitRuntime.running {
            HStack {
                Menu("View") { Button("Open") {} }
                    .textColor(.white).background(.blue).padding(horizontal: 16, vertical: 6).alignment(vertical: .center)
                ForEach([true, false]) { arrow in
                    Menu {
                        Button("Open") {}
                    } label: {
                        Label("More", icon: .more)
                    }
                    .shows(.iconOnly).showsMenuArrow(arrow)
                    .textColor(.white).background(.blue).padding(horizontal: 16, vertical: 6).alignment(vertical: .center)
                }
            }
        }
        defer { host.finish() }
        host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()
        let buttons = host.nativeViews(AppKitButtonView.self)
        XCTAssertEqual(buttons.count, 3)
        let reference = try XCTUnwrap(buttons.first)
        for button in buttons.dropFirst() {
            XCTAssertEqual(button.bounds.height, reference.bounds.height, accuracy: 1)
            XCTAssertEqual(button.imagePosition, .imageOnly)
            let image = try XCTUnwrap(button.image)
            let cell = try XCTUnwrap(button.cell as? AppKitButtonCell)
            let drawing = cell.imageRect(forBounds: button.bounds)
            XCTAssertLessThanOrEqual(drawing.height, image.size.height + 1)
            XCTAssertTrue(cell.clear(of: button.bounds).contains(drawing))
        }
    }

    func testSpacingMovesBothPartsOfTheLabelAndResizesTheButton() throws {
        let gap = State(wrappedValue: 4.0)
        let host = AppKitRuntime.running {
            VStack {
                Button {} label: {
                    Label("Media", icon: .play).iconSize(34).iconSpacing(gap.wrappedValue)
                }
                .background(.blue).padding(horizontal: 16, vertical: 6)
            }.motionLaw(.none)
        }
        defer { host.finish() }
        let button = try XCTUnwrap(host.nativeViews(AppKitButtonView.self).first)
        let cell = try XCTUnwrap(button.cell as? AppKitButtonCell)
        var widths: [CGFloat] = []
        for value in [4.0, 24.0, 0.0] {
            gap.wrappedValue = value
            host.runtime.pump.turn()
            host.windowsForTesting.first?.window?.contentView?.layoutSubtreeIfNeeded()
            let picture = cell.imageRect(forBounds: button.bounds)
            let words = cell.titleRect(forBounds: button.bounds)
            widths.append(button.fittingSize.width)
            XCTAssertEqual(words.minX - picture.maxX, value, accuracy: 1, "\(picture) \(words)")
            XCTAssertEqual(words.union(picture).midX, button.bounds.midX, accuracy: 1)
        }
        XCTAssertEqual(widths[1] - widths[0], 20, accuracy: 1)
        XCTAssertEqual(widths[0] - widths[2], 4, accuracy: 1)
    }

    func testSpacingFollowsTheIconOnEverySideOfButtonsAndToggles() throws {
        let host = AppKitRuntime.running {
            VStack {
                ForEach([IconSide.start, .end, .top, .bottom]) { side in
                    HStack {
                        Button {} label: {
                            Label("Open", icon: .play).iconSide(side).iconSpacing(12)
                        }
                        .background(.blue)
                        Toggle(isOn: true) {
                            Label("Pin", icon: .lock).iconSide(side).iconSpacing(12)
                        }
                        .kind(.button).background(.blue)
                    }
                }
            }
        }
        defer { host.finish() }
        let buttons: [NSButton] = host.nativeViews(AppKitButtonView.self) + host.nativeViews(AppKitToggleButtonView.self)
        XCTAssertEqual(buttons.count, 8)
        for button in buttons {
            let cell = try XCTUnwrap(button.cell as? AppKitButtonCell)
            for room in [button.intrinsicContentSize, NSSize(width: 190, height: 100)] {
                let bounds = NSRect(origin: .zero, size: room)
                let icon = cell.imageRect(forBounds: bounds)
                let words = cell.titleRect(forBounds: bounds)
                let gap: CGFloat = switch button.imagePosition {
                case .imageLeading: words.minX - icon.maxX
                case .imageTrailing: icon.minX - words.maxX
                case .imageAbove: words.minY - icon.maxY
                case .imageBelow: icon.minY - words.maxY
                default: -1
                }
                XCTAssertEqual(gap, 12, accuracy: 0.5, "\(button.title) \(icon) \(words)")
                XCTAssertTrue(bounds.insetBy(dx: -1, dy: -1).contains(icon.union(words)), "\(room) \(icon) \(words)")
            }
        }
    }
}
