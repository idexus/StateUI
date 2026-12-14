// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import UIKit
import XCTest

/// A button wears what its style says, and the moment the style leaves it, it looks as a button that never wore one.
@MainActor
final class UIKitButtonLookTests: XCTestCase {
    /// A button's words stand centered in it, on every line they wrap onto - its main action's filled look too; a
    /// link's words keep the reading's start.
    func testAButtonsWrappedWordsStandCentered() throws {
        let host = UIKitRuntime.running {
            VStack {
                Button("Words enough to stand on more than one line") {}.width(180).id("plain")
                Button("Words enough to stand on more than one line") {}.role(.primary).width(180).id("primary")
                Link("Words enough to stand on more than one line", address: "https://example.com").width(180)
            }
        }
        defer { host.finish() }
        host.layOut()
        let buttons = host.views(UIKitButtonView.self)
        XCTAssertEqual(buttons.count, 3)
        for button in buttons.prefix(2) {
            XCTAssertEqual(button.configuration?.titleAlignment, .center, "centered on every line")
        }
        XCTAssertNotEqual(buttons.last?.configuration?.titleAlignment, .center, "a link's words keep the reading's start")
    }

    func testAButtonWhoseStyleLeavesLooksAsOneThatNeverWoreIt() throws {
        let platform = State(wrappedValue: false)
        let host = UIKitRuntime.running { StyledButtons(platform: platform.projectedValue) }
        defer { host.finish() }
        host.layOut()
        let buttons = host.views(UIKitButtonView.self)
        XCTAssertEqual(buttons.count, 2)
        let (styled, plain) = (buttons[0], buttons[1])
        host.settle { styled.configuration?.contentInsets.leading == 30 }
        XCTAssertNotEqual(Self.edge(of: styled), Self.edge(of: plain), "the style's fill")

        platform.wrappedValue = true
        host.settle { styled.configuration?.contentInsets.leading != 30 }
        // The button's size travels to its own.
        for _ in 0..<60 {
            guard styled.bounds.size != plain.bounds.size else { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            host.frame()
            host.layOut()
        }

        XCTAssertEqual(Self.edge(of: styled), Self.edge(of: plain), "the platform's own box")
        XCTAssertEqual(styled.configuration?.contentInsets, plain.configuration?.contentInsets, "the platform's room")
        XCTAssertEqual(styled.bounds.size, plain.bounds.size)
    }

    /// A role draws as UIKit draws it where the tree draws nothing of its own: the main action filled in the tint, a
    /// destructive one's words in the system's red; a color the tree states wins.
    func testARoleDrawsAsUIKitDrawsIt() throws {
        let host = UIKitRuntime.running {
            VStack {
                Button("Save").role(.primary)
                Button("Delete").role(.destructive)
                Button("Erase").role(.destructive).textColor(.blue)
                Button("Plain")
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { host.finish() }
        host.layOut()
        let buttons = host.views(UIKitButtonView.self)
        XCTAssertEqual(buttons.count, 4)

        XCTAssertNotEqual(Self.edge(of: buttons[0]).last, 0, "the main action's box filled")
        XCTAssertEqual(Self.edge(of: buttons[3]).last, 0, "a plain one's clear")
        XCTAssertEqual(buttons[1].configuration?.baseForegroundColor, .systemRed, "a destructive action's words")
        XCTAssertNotEqual(buttons[2].configuration?.baseForegroundColor, .systemRed, "the tree's color wins")
    }

    /// A BOX CHANGING ITS COLOR KEEPS ITS CORNERS: a capsule whose fill travels to another color - a button let go,
    /// lit no more - hands UIKit its radius with every look it is given. UIKit moves its own box from the last look
    /// it was given, as it takes a highlight off: a look given without the radius rounds the box anew.
    func testABoxChangingItsColorKeepsItsCorners() throws {
        let lit = State(wrappedValue: true)
        let host = UIKitRuntime.running { LitButton(lit: lit.projectedValue) }
        defer { host.finish() }
        host.layOut()
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        host.settle { button.configuration?.background.cornerRadius ?? 0 > 0 }
        let whole = try XCTUnwrap(button.configuration?.background.cornerRadius)

        let given = GivenLooks()
        button.addObserver(given, forKeyPath: "configuration", options: [.new], context: nil)
        defer { button.removeObserver(given, forKeyPath: "configuration") }
        lit.wrappedValue = false
        for _ in 0..<30 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            host.frame()
            host.layOut()
        }

        XCTAssertFalse(given.radii.isEmpty, "the color traveled")
        XCTAssertEqual(given.radii.filter { abs($0 - whole) > 0.01 }, [], "every look given with the capsule's radius")
    }

    /// A toggle's button given a background stands in it alone, on as off - the box a button given it stands in, no
    /// gray and no tint of UIKit's own over it - its picture in the square its size says; one given none shows its
    /// state in UIKit's own look.
    func testAToggleButtonGivenABackgroundStandsInItAloneWhileOn() throws {
        let (red, blue) = (Color(hex: 0xFF0000), Color(hex: 0x0000FF))
        let host = UIKitRuntime.running {
            VStack {
                Button("Lock").background(red).icon(.lock).shows(.iconOnly).iconSize(24)
                Toggle("Lock", isOn: true).kind(.button).tint(blue).background(red)
                    .icon(.lock).shows(.iconOnly).iconSize(24)
                Toggle("Lock", isOn: false).kind(.button).tint(blue).background(red)
                    .icon(.lock).shows(.iconOnly).iconSize(24)
                Toggle("Lock", isOn: true).kind(.button).tint(blue).icon(.lock).shows(.iconOnly)
                Toggle("Lock", isOn: false).kind(.button).tint(blue).icon(.lock).shows(.iconOnly)
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { host.finish() }
        host.layOut()
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let toggles = host.views(UIKitToggleButtonView.self)
        XCTAssertEqual(toggles.count, 4)

        XCTAssertEqual(Self.edge(of: toggles[0]), Self.edge(of: button), "on, the box a button given it stands in")
        XCTAssertEqual(Self.edge(of: toggles[1]), Self.edge(of: button), "off, the same box")
        XCTAssertNotEqual(Self.edge(of: toggles[2]), Self.edge(of: toggles[3]), "UIKit's own face shows its state")
        XCTAssertEqual(toggles[0].configuration?.image.map { max($0.size.width, $0.size.height) }, 24, "its picture's square")
    }

    /// A toggle's button draws its picture in its words' color, as a button does - on its own face and on UIKit's.
    func testAToggleButtonsPictureStandsInItsWordsColor() throws {
        let green = Color(hex: 0x00FF00)
        let host = UIKitRuntime.running {
            VStack {
                Toggle("Info", isOn: false).kind(.button).icon(.info).shows(.iconOnly).textColor(green)
                    .background(.transparent)
                Toggle("Info", isOn: false).kind(.button).icon(.info).shows(.iconOnly).textColor(green)
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { host.finish() }
        host.layOut()
        let toggles = host.views(UIKitToggleButtonView.self)
        XCTAssertEqual(toggles.count, 2)

        XCTAssertEqual(toggles.map { Self.ink(of: $0) }, [[0, 255, 0], [0, 255, 0]], "the picture in the words' green")
    }

    /// A picture in the square `.iconSize` writes is drawn as it is unsized: a symbol tinted as the button's words
    /// are, a picture of the application's in its own colors.
    func testASizedPictureIsDrawnAsItIsUnsized() throws {
        let dot = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        let host = UIKitRuntime.running {
            VStack {
                Button("Info").icon(.info).shows(.iconOnly).textColor(Color(hex: 0x00FF00))
                Button("Info").icon(.info).shows(.iconOnly).textColor(Color(hex: 0x00FF00)).iconSize(15)
                Button("Dot").icon(.bytes(Array(dot))).shows(.iconOnly).textColor(Color(hex: 0x0000FF))
                Button("Dot").icon(.bytes(Array(dot))).shows(.iconOnly).textColor(Color(hex: 0x0000FF))
                    .iconSize(15)
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { host.finish() }
        host.layOut()
        let buttons = host.views(UIKitButtonView.self)
        XCTAssertEqual(buttons.count, 4)

        XCTAssertEqual(Self.ink(of: buttons[0]), [0, 255, 0], "the probe reads a symbol's tint")
        XCTAssertEqual(Self.ink(of: buttons[1]), [0, 255, 0], "a sized symbol tinted as the words are")
        XCTAssertEqual(Self.ink(of: buttons[2]), [255, 0, 0], "the probe reads a picture's own colors")
        XCTAssertEqual(Self.ink(of: buttons[3]), [255, 0, 0], "a sized picture in its own colors")
    }

    /// A platform icon in a square of a written size shows as large in a button as in an image of that size.
    func testAnIconInASquareIsAsLargeInAButtonAsInAnImage() throws {
        let host = UIKitRuntime.running {
            VStack {
                Button("Info").icon(.info).shows(.iconOnly).iconSize(14)
                Image(.info).width(14).height(14)
            }
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
        }
        defer { host.finish() }
        host.layOut()
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        let image = try XCTUnwrap(host.views(UIKitImageView.self).first)

        let (inButton, inImage) = (Self.inkExtent(of: button), Self.inkExtent(of: image))
        XCTAssertEqual(inButton.width, inImage.width, accuracy: 1, "button \(inButton), image \(inImage)")
        XCTAssertEqual(inButton.height, inImage.height, accuracy: 1, "button \(inButton), image \(inImage)")
        XCTAssertGreaterThan(inImage.width, 10, "the probe reads the glyph")
    }

    /// The size, in points, of the box holding every pixel `view` draws.
    private static func inkExtent(of view: UIView) -> CGSize {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        let image = UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { _ in
            _ = view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        guard let cgImage = image.cgImage else { return .zero }
        let (width, height) = (cgImage.width, cgImage.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return .zero }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var (left, right, top, bottom) = (width, -1, height, -1)
        for y in 0..<height {
            for x in 0..<width where bytes[(y * width + x) * 4 + 3] > 127 {
                (left, right, top, bottom) = (min(left, x), max(right, x), min(top, y), max(bottom, y))
            }
        }
        guard right >= left else { return .zero }
        return CGSize(width: Double(right - left + 1) / 3, height: Double(bottom - top + 1) / 3)
    }

    /// The color most of a button's opaque pixels are drawn in, as the screen shows it: its picture where it shows
    /// nothing else.
    private static func ink(of button: UIView) -> [UInt8] {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        let image = UIGraphicsImageRenderer(bounds: button.bounds, format: format).image { _ in
            _ = button.drawHierarchy(in: button.bounds, afterScreenUpdates: true)
        }
        guard let cgImage = image.cgImage else { return [] }
        let (width, height) = (cgImage.width, cgImage.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return [] }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var counts: [[UInt8]: Int] = [:]
        for at in stride(from: 0, to: bytes.count, by: 4) where bytes[at + 3] == 255 {
            counts[[bytes[at], bytes[at + 1], bytes[at + 2]], default: 0] += 1
        }
        return counts.max { $0.value < $1.value }?.key ?? []
    }

    /// `layer` and every layer under it.
    private static func layers(under layer: CALayer) -> [CALayer] {
        [layer] + (layer.sublayers ?? []).flatMap { layers(under: $0) }
    }

    /// The color drawn just inside the button's leading edge, halfway down: its box, clear of its words.
    private static func edge(of button: UIView) -> [UInt8] {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(bounds: button.bounds, format: format).image { context in
            button.layer.render(in: context.cgContext)
        }
        guard let data = image.cgImage?.dataProvider?.data, let bytes = CFDataGetBytePtr(data),
            let cgImage = image.cgImage else { return [] }
        let (x, y) = (6, cgImage.height / 2)
        let at = y * cgImage.bytesPerRow + x * cgImage.bitsPerPixel / 8
        return (0..<4).map { bytes[at + $0] }
    }
}

/// A button wearing the sheet's style, or the platform's own look where `platform` says, and one never styled.
private struct StyledButtons: View {
    @Binding var platform: Bool
    @Environment(\.application) private var application

    var body: some View {
        let application = self.application
        return VStack {
            Button("Save").style(platform ? .platform : nil)
            Button("Save").style(.platform)
        }
        .horizontalAlignment(.start)
        .verticalAlignment(.start)
        .onCreated {
            application.styles = StyleSheet {
                Style<Button>()
                    .textColor(.white)
                    .background(.red)
                    .lineWidth(0)
                    .shape(.capsule)
                    .padding(horizontal: 30, vertical: 20)
                    .controlState(.disabled) { $0
                        .textColor(.gray)
                        .background(.blue)
                    }
            }
        }
    }
}

/// A capsule button lit or not by `lit`, its fill traveling between the two.
private struct LitButton: View {
    @Binding var lit: Bool

    var body: some View {
        Button("Lit")
            .shape(.capsule)
            .background(lit ? .red : .blue)
            .lineWidth(0)
            .padding(horizontal: 22, vertical: 10)
            .horizontalAlignment(.start)
            .verticalAlignment(.start)
    }
}

/// The radius of every look a button is given, as UIKit hears its configuration set.
private final class GivenLooks: NSObject {
    var radii: [CGFloat] = []

    override func observeValue(
        forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        guard let look = change?[.newKey] as? NSObject,
              let radius = look.value(forKeyPath: "background.cornerRadius") as? CGFloat else { return }
        radii.append(radius)
    }
}
