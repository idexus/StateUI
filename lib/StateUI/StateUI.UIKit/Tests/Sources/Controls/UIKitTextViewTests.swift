// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// A label's own box on UIKit.
@MainActor
final class UIKitTextViewTests: XCTestCase {
    /// Words the user selects stand as a label's: the same height for the same words and padding, measured the
    /// same wherever they stand, and at the room's foot where the tree aligns them there - and they can be selected.
    @MainActor
    /// Wrapped words held to some lines end the last with an ellipsis, wrapping at words as UIKit does then; words
    /// free of a limit wrap as they say, and a line cut stays cut.
    func testWrappedWordsHeldToSomeLinesEndWithAnEllipsis() {
        let host = UIKitRuntime.running {
            VStack {
                Text("Words held to two lines").maximumLines(2)
                Text("Words free of a limit")
                Text("Characters held to one line").lineBreak(.characterWrap).maximumLines(1)
                Text("A line cut").lineBreak(.noWrap).maximumLines(2)
            }
        }
        defer { host.finish() }

        XCTAssertEqual(host.views(UIKitTextView.self).map(\.lineBreakMode),
                       [.byTruncatingTail, .byWordWrapping, .byTruncatingTail, .byClipping])
    }

    /// A padding's start and end follow the direction: a text's start stands at the left left to right and at the
    /// right right to left - again as the direction turns; a button takes it as UIKit's leading side, which it turns.
    func testAPaddingsStartStandsWhereTheDirectionStarts() throws {
        let rightToLeft = State(wrappedValue: false)
        let host = UIKitRuntime.running {
            VStack {
                Text("Ada").padding(start: 16, top: 0, end: 2, bottom: 0)
                Button("Go").padding(start: 16, top: 0, end: 2, bottom: 0)
            }
            .layoutDirection(rightToLeft.wrappedValue ? .rightToLeft : .leftToRight)
        }
        defer { host.finish() }
        let label = try XCTUnwrap(host.views(UIKitTextView.self).first)
        let button = try XCTUnwrap(host.views(UIKitButtonView.self).first)
        XCTAssertEqual([label.padding.left, label.padding.right], [16, 2], "a text's start at the left")
        XCTAssertEqual(button.configuration?.contentInsets.leading, 16, "a button's start leads")

        rightToLeft.wrappedValue = true
        host.settle { label.padding.right == 16 }
        XCTAssertEqual([label.padding.left, label.padding.right], [2, 16], "a text's start at the right")
        XCTAssertEqual(button.configuration?.contentInsets.leading, 16, "a button's start still leads")
        XCTAssertEqual(button.effectiveUserInterfaceLayoutDirection, .rightToLeft, "and leading is the right")
    }

    func testSelectableWordsStandAsALabelsDo() {
        let label = UIKitTextView()
        let selectable = UIKitSelectableTextView()
        for view in [label, selectable] as [any UIKitTextWordsView] {
            view.setText("Some words, long enough to wrap onto a second line in a narrow room")
            view.setPadding(Insets(6))
        }
        let room = CGSize(width: 200, height: CGFloat.greatestFiniteMagnitude)
        let height = label.sizeThatFits(room).height
        XCTAssertEqual(selectable.sizeThatFits(room).height, height, accuracy: 2, "the label's height")
        XCTAssertTrue(selectable.isSelectable && !selectable.isEditable, "selected, never edited")

        selectable.setAlignment(horizontal: .start, vertical: .bottom)
        selectable.frame = CGRect(x: 0, y: 0, width: 200, height: height + 100)
        selectable.layoutIfNeeded()
        XCTAssertEqual(selectable.textContainerInset.top, 106, accuracy: 2, "at the room's foot, within the padding")
        XCTAssertEqual(selectable.sizeThatFits(room).height, height, accuracy: 2, "measured as it was")
    }

    /// The user's text size grows while the page stands: words wrapped in a narrow column stand taller, measured again
    /// with the layout around them, and as tall as before once it comes back.
    @MainActor
    func testWordsStandTallerAsTheUsersTextSizeGrowsWhileThePageStands() throws {
        let host = UIKitRuntime.running {
            VStack {
                Text("Words that wrap in a narrow column").width(120)
            }
        }
        defer { host.finish() }
        let label = try XCTUnwrap(host.views(UIKitTextView.self).first)
        let window = try XCTUnwrap(label.window)
        let standing = label.frame.height
        XCTAssertGreaterThan(standing, 0)
        for grown in [true, false] {
            if grown {
                window.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
            } else {
                window.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
            }
            window.updateTraitsIfNeeded()
            host.settle { grown ? label.frame.height > standing * 1.5 : label.frame.height == standing }
            if grown {
                XCTAssertGreaterThan(label.frame.height, standing * 1.5, "grown")
            } else {
                XCTAssertEqual(label.frame.height, standing, "back")
            }
        }
    }

    /// A label resized draws its words again, whatever its height comes to: words drawn for one width and stretched
    /// to another break their lines anew only when something else has them drawn.
    @MainActor
    func testALabelResizedDrawsItsWordsAgain() throws {
        let window = UIWindow(windowScene: try XCTUnwrap(TestScene.scene))
        window.frame = CGRect(x: 0, y: 0, width: 1100, height: 400)
        window.isHidden = false
        defer { window.isHidden = true }
        let label = UIKitTextView()
        label.setLook { $0.size = 13 }
        label.setText(
            "Each hand is a box whose bottom sits at the face's center - its pivot - turned about that point, so "
                + "a hand drawn upright points at twelve.")
        window.addSubview(label)
        label.frame = CGRect(x: 20, y: 20, width: 984, height: 31.5)
        window.layoutIfNeeded()
        label.layer.displayIfNeeded()
        XCTAssertFalse(label.layer.needsDisplay())

        label.bounds.size = CGSize(width: 664, height: 31.5)
        label.layoutIfNeeded()
        XCTAssertTrue(label.layer.needsDisplay(), "narrower, its height the same")
    }

    /// Words measured without a width are not measured again in a wider room - a long listing in a scroller laid
    /// out as wide as its document each frame a page widens - but are in a narrower one, and once their words change.
    @MainActor
    func testWordsMeasuredWithoutAWidthAreNotMeasuredAgainInAWiderRoom() {
        let label = UIKitTextView()
        label.setText("Some words, long enough to wrap onto a second line in a narrow room")
        let unbounded = CGFloat.greatestFiniteMagnitude
        let natural = label.sizeThatFits(CGSize(width: unbounded, height: unbounded))
        XCTAssertEqual(label.sizeThatFits(CGSize(width: natural.width + 200, height: unbounded)), natural)
        XCTAssertEqual(label.sizeThatFits(CGSize(width: natural.width + 300, height: unbounded)), natural)
        XCTAssertEqual(label.nativeMeasurementCountForTesting, 1, "measured once")

        XCTAssertGreaterThan(label.sizeThatFits(CGSize(width: 120, height: unbounded)).height, natural.height)
        label.setText("Other words")
        _ = label.sizeThatFits(CGSize(width: natural.width + 200, height: unbounded))
        XCTAssertEqual(label.nativeMeasurementCountForTesting, 3, "a narrower room, then new words, are measured")
    }

    /// A label's background fills its whole box, the room around its words included - a color, and a brush.
    @MainActor
    func testATextsBackgroundFillsItsBox() {
        let label = UIKitTextView()
        label.setText("Box")
        label.setPadding(Insets(12))
        label.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
        label.setBackground(Color(red: 255, green: 0, blue: 0).memberValue)
        XCTAssertTrue(Self.draws(label, [255, 0, 0], at: CGPoint(x: 3, y: 3)), "a color, in the padding")

        label.setBackground(Brush.linearGradient([
            GradientStop(Color(red: 0, green: 0, blue: 255), 0), GradientStop(Color(red: 0, green: 0, blue: 255), 1),
        ]).memberValue)
        // Core Animation renders a gradient a shade off its stops' color into a bitmap.
        let corner = CGPoint(x: 97, y: 57)
        XCTAssertTrue(Self.draws(label, [0, 0, 255], at: corner, tolerance: 60), "a brush, to its corner")
    }

    /// Whether `view` draws `expected` - red, green and blue - at `point`, give or take `tolerance`.
    @MainActor
    private static func draws(_ view: UIView, _ expected: [Int], at point: CGPoint, tolerance: Int = 8) -> Bool {
        view.layer.displayIfNeeded()
        let (width, height) = (Int(view.bounds.width), Int(view.bounds.height))
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            view.layer.render(in: context)
            return true
        }
        let offset = (Int(point.y) * width + Int(point.x)) * 4
        let read = drawn ? [Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2])] : []
        return read.count == 3 && zip(read, expected).allSatisfy { abs($0 - $1) <= tolerance }
    }
}
