// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest

/// Words `depth` grids deep, each grid with words and a stack of its own beside them.
@MainActor
private func nest(_ depth: Int, _ words: String) -> AnyView {
    guard depth > 0 else { return AnyView(Text(words).margin(2)) }

    return AnyView(Grid {
        nest(depth - 1, words)
        Text("beside \(depth)").gridRow(1)
        VStack {
            Text("a \(depth)")
            Text("b \(depth)")
        }
        .gridColumn(1)
    }
    .rows(.automatic, .automatic)
    .columns(.automatic, .fill)
    .margin(2))
}

final class WinUIMeasurementTests: XCTestCase {
    /// A change sizes only the layouts above it and those whose room it moved, a few times each: words changing six
    /// grids deep size the grids above them and each grid's stack beside them, whose fill column narrows - a layout
    /// measured at every width asked of it sized its whole subtree again each time. A layout measured at its place
    /// inside an arrangement forgets its kept sizes and asks its children again at the width it was just sized at:
    /// eight such sizings here, which keep each text's last measure at its slot.
    /// Design: docs/design/platforms/winui/layout.md#measured-every-pass
    func testAChangeSizesOnlyTheLayoutsAboveIt() {
        onUIThread {
            let words = State(wrappedValue: "short")
            let host = WinUIRuntime.running { nest(6, words.wrappedValue) }
            host.layOut()

            let before = WinUILayoutView.sizings
            words.wrappedValue = "words a good deal longer"
            host.settle { host.views(WinUITextView.self).contains { $0.text == "words a good deal longer" } }
            host.layOut()

            XCTAssertLessThanOrEqual(WinUILayoutView.sizings - before, 68, "a few for each layout above it or beside it")
        }
    }

    /// A label that never wraps keeps its natural width whatever room is offered. WinUI measures such a line at
    /// the width just under its own - an ellipsis's worth shorter - so a layout feeding that size back into the
    /// room it offers measures it again for ever.
    /// Design: docs/design/platforms/winui/layout.md#measured-every-pass
    func testALabelThatNeverWrapsKeepsItsNaturalWidth() {
        onUIThread {
            let label = WinUITextualView()
            label.setText("words that never wrap")
            label.setLines(breaking: .noWrap, maximum: nil)

            let natural = label.measure(width: nil, height: nil)
            let narrower = label.measure(width: natural.width - 1, height: nil)

            XCTAssertEqual(narrower.width, natural.width, "a line that never wraps keeps its size")
        }
    }

    /// A button's caption that never wraps keeps its natural width too, so a layout cannot measure it for ever at
    /// the width it feeds back.
    /// Design: docs/design/platforms/winui/layout.md#measured-every-pass
    func testAButtonsNonWrappingCaptionKeepsItsNaturalWidth() {
        onUIThread {
            let button = WinUIButtonView()
            button.setText("words that never wrap")

            let natural = button.measure(width: nil, height: nil)
            let narrower = button.measure(width: natural.width - 1, height: nil)

            XCTAssertEqual(narrower.width, natural.width, "a button's line that never wraps keeps its size")
        }
    }

    /// A button's caption that comes to wrap is measured again: measured at no width while it stood on one line,
    /// it shows WinUI no change of its own, and the button stands as tall as its wrapped lines.
    /// Design: docs/design/platforms/winui/layout.md#measured-every-pass
    func testAButtonsCaptionThatComesToWrapIsMeasuredAgain() throws {
        try onUIThread {
            let wraps = State(wrappedValue: false)
            let host = WinUIRuntime.running {
                VStack {
                    Button("Words enough to break across more than one line")
                        .lineBreak(wraps.wrappedValue ? .wordWrap : .noWrap)
                        .width(100)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            host.layOut()
            let button = try XCTUnwrap(host.views(WinUIButtonView.self).first)
            let one = button.frame.height

            wraps.wrappedValue = true
            host.settle { button.frame.height > one * 1.5 }
            XCTAssertGreaterThan(button.frame.height, one * 1.5, "its caption wraps over lines")
        }
    }

    /// A PICTURE THAT ARRIVES IS PLACED AGAIN BY THE LAYOUT MEASURING IT, with no patch behind it: told to its view
    /// as a late file is, it stands the words after it right of its width.
    /// Design: docs/design/host/layout.md#a-view-its-toolkit-sized-anew
    func testAPictureThatArrivesIsPlacedAgainByTheLayoutMeasuringIt() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                PlacementLayout([0, 1], parameters: State(wrappedValue: 0.0).projectedValue) { index in
                    if index == 0 { Image("nowhere.png") } else { Text("after") }
                } placements: { context, _ in
                    var across = 0.0
                    return context.subviews.map { view in
                        let size = view.sizeThatFits()
                        defer { across += size.width }
                        return Placement(Rect(x: across, y: 0, width: size.width, height: size.height))
                    }
                }
            }
            defer { host.finish() }
            let picture = try XCTUnwrap(host.views(WinUIImageView.self).first)
            let layout = try XCTUnwrap(host.runtime.tree.root?.first(type: .placementLayout))
            // Where the layout's program puts the words: after the picture, as wide as it measured.
            let words = { layout.placements?.places.last?.bounds.x ?? -1 }
            host.settle { words() == 0 }
            XCTAssertEqual(words(), 0, "no picture yet: the words stand where the row begins")

            picture.apply(picture: HostPicture("test_wide.png", dark: false), aspect: .fit)
            host.settle { words() > 0 }
            XCTAssertEqual(words(), 40, accuracy: 0.5, "placed by the size the picture arrived at")
        }
    }
}
