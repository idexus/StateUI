// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// What the words dropped on a target landed as: its number, and the words.
@MainActor
private final class Landed {
    var drops: [String] = []
}

/// A target taking words, which Swap replaces with a new one in its place.
private struct SwappedTarget: View {
    let landed: Landed
    @State private var number = 1

    var body: some View {
        VStack {
            Text("target \(number)")
                .onDropped { [number, landed] words in landed.drops.append("\(number): \(words)") }
                .id(number)
            Button("Swap")
                .onClicked { number += 1 }
        }
    }
}

/// The drags a window takes as AppKit tells them: a view taking drops is found under the drag wherever it stands now.
@MainActor
final class AppKitDropTests: XCTestCase {
    /// A view dragged off glass is pictured on the window's ground in its own outline, its words over it: a picture
    /// of the view itself cannot hold the glass, which it drew as nothing - white, the words lost on it.
    func testAViewDraggedOffGlassIsPicturedOnTheWindowsGround() throws {
        let host = AppKitRuntime.running {
            HStack { Text("Tab").textColor(Color(hex: 0xFF0000)).fontSize(20) }
                .padding(horizontal: 30, vertical: 10)
                .background(.glass(.regular))
                .shape(.capsule)
                .id("tab")
        }
        defer { host.finish() }
        host.runtime.pump.turn()
        let view = try XCTUnwrap(host.viewForTesting(id: .named("tab")))
        view.frame = NSRect(x: 0, y: 0, width: 140, height: 44)
        view.layoutSubtreeIfNeeded()
        host.runtime.pump.turn()
        view.layoutSubtreeIfNeeded()
        let picture = try XCTUnwrap(AppKitDragSource.picture(of: view), "\(view.bounds)")
        let (width, height) = (Int(view.bounds.width), Int(view.bounds.height))
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        picture.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()
        func pixel(_ x: Int, _ y: Int) -> [UInt8] { Array(pixels[(y * width + x) * 4 ..< (y * width + x) * 4 + 4]) }

        var ground = NSColor.black
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            ground = NSColor.windowBackgroundColor.usingColorSpace(.deviceRGB) ?? .black
        }
        let expected = [ground.redComponent, ground.greenComponent, ground.blueComponent].map { UInt8(($0 * 255).rounded()) }
        let inside = pixel(12, height / 2)
        XCTAssertEqual(inside[3], 255, "the ground opaque in the outline: \(inside)")
        XCTAssertTrue(zip(inside.prefix(3), expected).allSatisfy { abs(Int($0) - Int($1)) <= 3 },
                      "the window's ground \(expected), not \(inside)")
        XCTAssertEqual(pixel(0, 0)[3], 0, "nothing past the capsule's corner")
        let red = stride(from: 0, to: pixels.count, by: 4).filter { pixels[$0] > 180 && pixels[$0 + 1] < 90 && pixels[$0 + 2] < 90 }
        XCTAssertFalse(red.isEmpty, "its words drawn over it")
    }

    /// A target replaced while a drag is over it: the drag moving over the new one finds it, and the words let go
    /// land in it.
    func testATargetComingUnderADragTakesItsDrop() throws {
        let landed = Landed()
        let host = AppKitRuntime.running { SwappedTarget(landed: landed) }
        defer { host.finish() }
        let target = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
        let root = try XCTUnwrap(target.window?.contentView as? AppKitWindowContentView)
        let drops = try XCTUnwrap(root.drops)
        let carried = AppKitDrops.Carried(words: "words")
        root.layoutSubtreeIfNeeded()
        let middle = target.convert(NSPoint(x: target.bounds.midX, y: target.bounds.midY), to: nil)
        XCTAssertEqual(drops.entered(at: middle, carrying: carried, in: root), .copy, "the drag is over the target")

        host.nativeViews(AppKitButtonView.self).first?.clickForTesting()
        host.runtime.pump.turn()
        root.layoutSubtreeIfNeeded()

        XCTAssertEqual(drops.moved(to: middle, carrying: carried, in: root), .copy, "the drag is over the new target")
        XCTAssertTrue(drops.dropped(carried))
        XCTAssertEqual(landed.drops, ["2: words"])
    }
}
#endif
