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

/// What a view draws by the size of its place.
private enum DrawnRow: CaseIterable {
    case capsule, figure, gradient, button, picture
}

private struct DrawnRowView: View {
    let kind: DrawnRow
    let row: Int

    var body: some View {
        switch kind {
        case .capsule: HStack { Text("Tag \(row)") }.padding(8).background(.red).shape(.capsule).alignment(horizontal: .start)
        case .figure: Rectangle().fill(.red).width(24).height(24)
        case .gradient: HStack { Text("Row \(row)") }.background(.linearGradient([GradientStop(.red, 0), GradientStop(.blue, 1)])).shape(.roundedRectangle(8))
        case .button: Button("Row \(row)") {}.background(.red).shape(.capsule)
        case .picture: Button { } label: { Label("Row \(row)", icon: "test_wide.svg") }
        }
    }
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

    /// A RUN'S CARDS ARE LAID OUT IN A FEW PASSES, HOWEVER MANY: a card with round corners took its radius as it was placed,
    /// which has WinUI measure it again and ends the pass, so the run took one for each.
    /// Design: docs/design/platforms/winui/layout.md#what-ends-a-pass
    func testARunsCardsTakeAFewPassesHoweverMany() {
        onUIThread {
            var passes: [Int] = []
            for count in [3, 30] {
                let before = WinUILayoutView.passes
                let host = WinUIRuntime.running(room: Size(width: 800, height: 600)) {
                    VStack {
                        CarouselView(Array(0..<count)) { card in
                            ZStack {
                                Grid {
                                    VStack { Text("Card \(card)") }.background(.black).alignment(vertical: .bottom)
                                }
                            }
                            .background(.red)
                            .shape(.roundedRectangle(16))
                        }
                        .height(300)
                    }
                }
                XCTAssertEqual(host.layOut(), 0, "\(count) cards")
                passes.append(WinUILayoutView.passes - before)
                XCTAssertEqual(host.views(WinUITextView.self).count, count)
                XCTAssertTrue(host.views(WinUITextView.self).allSatisfy { $0.frame.width > 0 }, "every card's words stand")
            }
            XCTAssertLessThanOrEqual(passes[1], passes[0] + 2, "\(passes) passes for 3 cards and for 30")
        }
    }

    /// EVERYTHING DRAWN BY ITS SIZE IS LAID OUT IN A FEW PASSES, HOWEVER MANY STAND ON A PAGE: a capsule's corners, a figure, a
    /// gradient, a round button and a picture beside its words are written for all of them once the pass placing them is over.
    /// Design: docs/design/platforms/winui/layout.md#what-ends-a-pass
    func testWhatIsDrawnByItsSizeTakesAFewPassesHoweverMany() {
        onUIThread {
            for kind in DrawnRow.allCases {
                var passes: [Int] = []
                for count in [3, 30] {
                    let before = WinUILayoutView.passes
                    let host = WinUIRuntime.running(room: Size(width: 800, height: 2400)) {
                        VStack { ForEach(Array(0..<count)) { row in DrawnRowView(kind: kind, row: row) } }
                    }
                    XCTAssertEqual(host.layOut(), 0, "\(count) of \(kind)")
                    passes.append(WinUILayoutView.passes - before)
                }
                XCTAssertLessThanOrEqual(passes[1], passes[0] + 2, "\(kind): \(passes) passes for 3 and for 30")
            }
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
                .alignment(horizontal: .start, vertical: .top)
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
                Layout([0, 1], parameters: State(wrappedValue: 0.0).projectedValue) { index in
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
            let layout = try XCTUnwrap(host.runtime.tree.root?.first(type: .layout))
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
