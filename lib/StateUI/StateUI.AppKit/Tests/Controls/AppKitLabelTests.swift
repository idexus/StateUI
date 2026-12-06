// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A label's words stand at their own height in the middle of its row, beside its picture's middle - in a row as tall
/// as its picture and in one a button beside it made taller - where a stretched view would draw them at its top.
@MainActor
final class AppKitLabelTests: XCTestCase {
    func testItsWordsStandAtTheirOwnHeightInItsPicturesMiddle() throws {
        let host = AppKitRuntime.running {
            VStack {
                Text("Synced")
                HStack {
                    Label("Synced", icon: .platform(.refresh))
                    Button("Sync") {}.padding(horizontal: 12, vertical: 12)
                }
                Label("Synced", icon: .platform(.mail)).iconSize(28)
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { host.finish() }
        try XCTUnwrap(host.windowsForTesting.first?.window?.contentView).layoutSubtreeIfNeeded()
        let words = host.nativeViews(AppKitTextView.self), pictures = host.nativeViews(AppKitImageView.self)
        let frame = { (view: NSView) in view.convert(view.bounds, to: nil) }
        XCTAssertEqual(words.count, 3)
        XCTAssertEqual(pictures.count, 2)
        let own = frame(words[0]).height

        for (picture, text) in zip(pictures, words.dropFirst()) {
            XCTAssertEqual(frame(text).height, own, accuracy: 0.5, "its own height: \(frame(text))")
            XCTAssertEqual(frame(picture).midY, frame(text).midY, accuracy: 0.5, "\(frame(picture)) beside \(frame(text))")
        }
    }
}
#endif
