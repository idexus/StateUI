// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import StateUIConformance
import XCTest

final class WinUITextInputViewTests: XCTestCase {
    /// A search box draws its placeholder in a color of its own, through the theme resources its template reads,
    /// and in a new one written later with no theme read again; the template stands it at the start
    /// (`WinUIRealization`).
    func testASearchBoxDrawsItsPlaceholderInItsColor() throws {
        try onUIThread {
            let color = State(wrappedValue: Color(red: 255, green: 0, blue: 0))
            let host = WinUIRuntime.running {
                VStack {
                    TextField(State(wrappedValue: "").projectedValue).kind(.search)
                        .placeholder("MMMM")
                        .placeholderColor(color.wrappedValue)
                        .width(300)
                }
            }
            host.layOut()

            let search = try XCTUnwrap(host.views(WinUISearchFieldView.self).first)
            XCTAssertNotNil(Self.ink(in: search, of: Self.isRed), "the placeholder drawn red")
            let read = stateui_winui_themes_read_again()

            color.wrappedValue = Color(red: 0, green: 0, blue: 255)
            host.settle { Self.ink(in: search, of: Self.isBlue) != nil }
            XCTAssertNotNil(Self.ink(in: search, of: Self.isBlue), "the placeholder drawn blue")
            XCTAssertEqual(stateui_winui_themes_read_again(), read, "the theme read again")
        }
    }

    /// A placeholder in a color of its own stands where the words do: in the middle of a field whose words stand
    /// centered.
    func testAColoredPlaceholderStandsWhereTheWordsDo() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    TextField(State(wrappedValue: "").projectedValue)
                        .placeholder("MMMM")
                        .placeholderColor(Color(red: 255, green: 0, blue: 0))
                        .horizontalTextAlignment(.center)
                        .width(300)
                }
            }
            host.layOut()

            let field = try XCTUnwrap(host.views(WinUITextFieldView.self).first)
            let ink = try XCTUnwrap(Self.ink(in: field, of: Self.isRed), "the placeholder drawn red")
            XCTAssertTrue((100.0...200.0).contains((ink.lowerBound + ink.upperBound) / 2), "it stands at \(ink)")
        }
    }

    /// An editor that does not grow stands a line tall whatever it holds - as tall as an empty one that grows - and
    /// WinUI lays it out as tall as it is placed, on the window's pixels at any scale.
    func testAnEditorThatDoesNotGrowStandsALineTall() throws {
        try onUIThread {
            let host = WinUIRuntime.running {
                VStack {
                    TextEditor(State(wrappedValue: "").projectedValue).growsWithText(true).width(300)
                    TextEditor(State(wrappedValue: "One\nTwo\nThree").projectedValue).width(300)
                }
            }
            host.layOut()

            let editors = host.views(WinUITextEditorView.self)
            XCTAssertEqual(editors.count, 2)
            let (line, held) = try (XCTUnwrap(editors.first), XCTUnwrap(editors.last))
            XCTAssertGreaterThan(line.placedFrame.height, 0, "an empty editor stands a line tall")
            XCTAssertEqual(held.placedFrame.height, line.placedFrame.height, accuracy: 0.01, "placed a line tall")
            XCTAssertEqual(held.laidOutFrame.height, held.placedFrame.height, accuracy: 0.01, "laid out as placed")
        }
    }

    private static func isRed(_ argb: UInt32) -> Bool {
        (argb >> 16) & 0xFF > 150 && (argb >> 8) & 0xFF < 100 && argb & 0xFF < 100
    }

    private static func isBlue(_ argb: UInt32) -> Bool {
        (argb >> 16) & 0xFF < 100 && (argb >> 8) & 0xFF < 100 && argb & 0xFF > 150
    }

    /// Where a view draws in a color `matches` across its middle, in DIPs from its leading edge; nil for nowhere.
    @MainActor
    private static func ink(in view: WinUIView, of matches: (UInt32) -> Bool) -> ClosedRange<Double>? {
        let frame = view.frame
        let points = stride(from: 0.0, to: frame.width, by: 1).flatMap { x in
            [-2.0, 0, 2].map { dy in (x, frame.height / 2 + dy) }
        }
        let drawn = zip(points, view.pixels(at: points)).filter { matches($1) }.map(\.0.0)
        guard let first = drawn.min(), let last = drawn.max() else { return nil }
        return first...last
    }

    /// An outline nought wide is none at all, the template's frame neither; a field nothing outlines keeps WinUI's.
    func testAnOutlineNoughtWideTakesWinUIsOwnFrameAway() {
        onUIThread {
            let words = State(wrappedValue: "")
            let host = WinUIRuntime.running {
                VStack {
                    TextField(words.projectedValue).width(120).horizontalAlignment(.start)
                    TextField(words.projectedValue).lineWidth(0).width(120).horizontalAlignment(.start)
                }
            }
            let fields = host.views(WinUITextFieldView.self)
            let thickness = { (view: WinUIView) in WinUIStrings.read { stateui_winui_read(view.handle, "borderThickness", $0, $1) } }
            host.settle { fields.count == 2 && thickness(fields[1]).hasPrefix("0") }
            XCTAssertTrue(thickness(fields[1]).hasPrefix("0"), "no frame: \(thickness(fields[1]))")
            XCTAssertFalse(thickness(fields[0]).hasPrefix("0"), "WinUI's own: \(thickness(fields[0]))")
        }
    }
}
