// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit

@MainActor
final class UIKitToolbarButtonStyleTests: XCTestCase {
    func testAnAuthorChoosesPlainOrGlassForOneToolbar() throws {
        let style = State(wrappedValue: BarButtonStyle.plain)
        let locked = State(wrappedValue: false)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button {} label: { Label("Save", icon: .save) }
                    Toggle("Lock", isOn: locked.projectedValue)
                    Button("Other") {}.placement(at: .overflow)
                }
                .barButtonStyle(style.projectedValue)
                .id("panel")
                Toolbar { Button("Keep") {} }.id("other")
            }
        }
        defer { host.finish() }
        func bar(_ id: String) throws -> UIKitToolbarView {
            try XCTUnwrap((host.runtime.tree.root?.first(id: .named(id))?.native as? UIKitElement)?.view as? UIKitToolbarView)
        }
        let panel = try bar("panel")
        let other = try bar("other")
        func buttons(_ bar: UIKitToolbarView) -> [UIBarButtonItem] {
            (bar.items ?? []).filter { $0.primaryAction != nil || $0.menu != nil }
        }
        for choice in [BarButtonStyle.plain, .glass, .plain, .automatic] {
            style.wrappedValue = choice
            host.settle { buttons(panel).allSatisfy { $0.hidesSharedBackground == (choice == .plain) } }
            XCTAssertEqual(buttons(panel).count, 3)
            XCTAssertTrue(buttons(panel).allSatisfy { $0.hidesSharedBackground == (choice == .plain) }, "\(choice)")
            XCTAssertEqual(buttons(other).map(\.hidesSharedBackground), [false])
        }
    }
}
