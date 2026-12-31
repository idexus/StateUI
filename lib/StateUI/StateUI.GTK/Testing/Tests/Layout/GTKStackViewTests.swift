// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

@MainActor
final class GTKStackViewTests: XCTestCase {
    func testGTKRequestsAWrappingColumnsWidthForItsHeight() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                Stack(.vertical) {
                    Rectangle().width(40).height(20)
                    Rectangle().width(40).height(30)
                    Rectangle().width(40).height(12)
                }
                .wraps(true)
                .spacing(8)
            }
            let stack = try XCTUnwrap(host.views(GTKStackView.self).first)
            XCTAssertEqual(gtk_widget_get_request_mode(stack.widget), GTK_SIZE_REQUEST_WIDTH_FOR_HEIGHT)
            var natural: Int32 = 0
            gtk_widget_measure(stack.widget, GTK_ORIENTATION_HORIZONTAL, 58, nil, &natural, nil, nil)
            XCTAssertEqual(natural, 88)
            gtk_widget_measure(stack.widget, GTK_ORIENTATION_HORIZONTAL, -1, nil, &natural, nil, nil)
            XCTAssertEqual(natural, 40)
        }
    }

    /// A vertical stack stands its children one under another, `spacing` apart, each as tall as GTK measured it.
    func testAVerticalStackStandsItsChildrenOneUnderAnother() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Text("one")
                    Text("two")
                }
                .spacing(10)
            }
            let labels = host.views(GTKTextView.self).map(\.laidOutFrame)

            XCTAssertEqual(labels.count, 2)
            XCTAssertEqual(labels[0].y, 0)
            XCTAssertGreaterThan(labels[0].height, 10, "GTK measured no words")
            XCTAssertEqual(labels[1].y, labels[0].height + 10, accuracy: 0.5)
        }
    }

    /// A horizontal stack stands its children side by side; padding keeps them in from its edge.
    func testAHorizontalStackStandsItsChildrenSideBySideWithinItsPadding() {
        onUIThread {
            let host = GTKRuntime.running {
                HStack {
                    Text("left")
                    Text("right")
                }
                .spacing(6)
                .padding(Insets(4))
            }
            let labels = host.views(GTKTextView.self).map(\.laidOutFrame)

            XCTAssertEqual(labels.count, 2)
            XCTAssertEqual(labels[0].x, 4, accuracy: 0.5)
            XCTAssertEqual(labels[0].y, 4, accuracy: 0.5)
            XCTAssertEqual(labels[1].x, labels[0].x + labels[0].width + 6, accuracy: 0.5)
        }
    }

    /// A button's size is its whole CSS box, as GTK measures it: the next child stands below all of it.
    func testAButtonTakesItsWholeBox() {
        onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Button("Tap")
                    Text("below")
                }
            }
            let button = host.views(GTKButtonView.self)[0]
            let measured = button.measure(width: nil, height: nil)

            XCTAssertEqual(button.laidOutFrame.height, measured.height, accuracy: 0.5)
            XCTAssertEqual(host.views(GTKTextView.self)[0].laidOutFrame.y, measured.height, accuracy: 0.5)
        }
    }
}
