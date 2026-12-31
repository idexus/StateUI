// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidTextViewTests: XCTestCase {
    static var allTests: [(String, (AndroidTextViewTests) -> () throws -> Void)] {
        [
            ("testATextsSpansAreRunsOfItsWords", testATextsSpansAreRunsOfItsWords),
            ("testNeighborsOfOneLookShareItsSpan", testNeighborsOfOneLookShareItsSpan),
            ("testWordsInTheWordsColorDrawAsWordsGivenNone", testWordsInTheWordsColorDrawAsWordsGivenNone),
            ("testALinkThatCannotBeChosenIsDimmed", testALinkThatCannotBeChosenIsDimmed),
            ("testATextShowsAsManyLinesAsItsBreakAllows", testATextShowsAsManyLinesAsItsBreakAllows),
            ("testWrappedWordsHeldToSomeLinesEndWithAnEllipsis", testWrappedWordsHeldToSomeLinesEndWithAnEllipsis),
            ("testATextsCaseAndLetterSpacingAreItsOwn", testATextsCaseAndLetterSpacingAreItsOwn),
            ("testABackgroundBrushIsDrawnAcrossTheView", testABackgroundBrushIsDrawnAcrossTheView),
            ("testALabelsWordsStandInTheThemesPrimaryColor", testALabelsWordsStandInTheThemesPrimaryColor),
            ("testAPaddingsStartStandsWhereTheDirectionStarts", testAPaddingsStartStandsWhereTheDirectionStarts),
        ]
    }

    /// A padding's start and end follow the direction: a text's and a button's start stand at the left left to right
    /// and at the right right to left - again as the direction turns.
    func testAPaddingsStartStandsWhereTheDirectionStarts() throws {
        try onMainActor {
            let rightToLeft = State(wrappedValue: false)
            let host = AndroidRuntime.running {
                VStack {
                    Text("Ada").padding(start: 16, top: 0, end: 2, bottom: 0)
                    Button("Go").padding(start: 16, top: 0, end: 2, bottom: 0)
                }
                .layoutDirection(rightToLeft.wrappedValue ? .rightToLeft : .leftToRight)
            }
            let views: [AndroidTextualView] = [
                try XCTUnwrap(host.views(AndroidTextView.self).first),
                try XCTUnwrap(host.views(AndroidButtonView.self).first),
            ]
            let (start, end) = (views[0].pixels(16), views[0].pixels(2))
            @MainActor func sides(_ view: AndroidTextualView) -> [Int32] {
                [JavaAPI.getPaddingLeft, JavaAPI.getPaddingRight].map { Java.callInt(view.reference, $0) }
            }
            XCTAssertEqual(views.map(sides), [[start, end], [start, end]], "the start at the left")

            rightToLeft.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(views.map(sides), [[end, start], [end, start]], "the start at the right")
        }
    }

    /// A link that cannot be chosen shows its words dimmed, as the theme dims what cannot be chosen.
    func testALinkThatCannotBeChosenIsDimmed() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Link("On", address: "https://www.swift.org")
                    Link("Off", address: "https://www.swift.org").isEnabled(false)
                }
            }
            host.layOut()
            let links = host.views(AndroidButtonView.self)
            XCTAssertEqual(links.count, 2)
            let alpha = links.map { UInt32(bitPattern: Java.callInt($0.reference, AndroidDriver.getCurrentTextColor)) >> 24 }

            XCTAssertEqual(alpha[0], 255)
            XCTAssertLessThan(alpha[1], 200, "the disabled one's words dimmed")
        }
    }

    /// Words in the platform's words color (`Color.text`) draw as words no color is given for: the theme's own.
    func testWordsInTheWordsColorDrawAsWordsGivenNone() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Text("Plain")
                    Text("Worded").textColor(.text)
                }
            }
            host.layOut()
            let texts = host.views(AndroidTextView.self)
            XCTAssertEqual(texts.count, 2)
            let colors = texts.map { UInt32(bitPattern: Java.callInt($0.reference, TestJava.getCurrentTextColor)) }
            XCTAssertEqual(colors.count == 2 ? String(colors[1], radix: 16) : "", colors.first.map { String($0, radix: 16) })
        }
    }

    /// The runs' words are the label's, one after another, and a larger run makes the line taller.
    func testATextsSpansAreRunsOfItsWords() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Text {
                            TextSpan("small ").textColor(.red).font(.size(12))
                            TextSpan("large").font(.size(36).weight(.bold))
                        }
                        .alignment(horizontal: .start)
                    Text("small large").font(.size(12)).alignment(horizontal: .start)
                }
            }
            host.layOut()

            let labels = host.views(AndroidTextView.self)
            XCTAssertEqual(labels[0].text, "small large")
            XCTAssertGreaterThan(labels[0].frame.height, labels[1].frame.height * 3 / 2)
        }
    }

    /// Neighbors sharing a part of their look stand under one Java span of it - a listing of one size and many colors
    /// under one size - and each run keeps the whole of its own look.
    func testNeighborsOfOneLookShareItsSpan() {
        onMainActor {
            let host = AndroidRuntime.running {
                Text {
                    TextSpan("let ").textColor(.red).font(.size(13))
                    TextSpan("size").textColor(.blue).font(.size(13))
                    TextSpan("").textColor(.red).font(.size(20))
                    TextSpan(" = ").textColor(.blue).font(.size(13).weight(.bold))
                    TextSpan("13").textColor(.red).font(.size(13).weight(.bold)).textDecorations(.underline)
                    TextSpan(" pt").textColor(.red).font(.size(20))
                }
            }
            host.layOut()

            let label = host.views(AndroidTextView.self)[0].reference
            XCTAssertEqual(host.views(AndroidTextView.self)[0].text, "let size = 13 pt")
            let count = Java.staticMethod(AndroidDriver.testSpans, "count", "(Landroid/widget/TextView;)I")
            XCTAssertEqual(Java.callStaticInt(AndroidDriver.testSpans, count, .object(label)), 7, "two sizes, a weight, three colors, a line")
            @MainActor func looks(at place: Int32) -> [Double] {
                [Double(Java.callStaticFloat(AndroidDriver.testSpans, AndroidDriver.spanPoints, .object(label), .int(place))).rounded(),
                 Double(Java.callStaticInt(AndroidDriver.testSpans, AndroidDriver.spanWeight, .object(label), .int(place))),
                 Double(Java.callStaticInt(AndroidDriver.testSpans, AndroidDriver.spanLines, .object(label), .int(place)))]
            }
            XCTAssertEqual([0, 5, 9, 11, 14].map(looks), [[13, 400, 0], [13, 400, 0], [13, 700, 0], [13, 700, 1], [20, 400, 0]])
        }
    }

    /// The same words, too long for one line: wrapping shows them all, two lines at most shows two, and a
    /// truncated line one.
    func testATextShowsAsManyLinesAsItsBreakAllows() {
        onMainActor {
            let words = "one two three four five six seven eight nine ten eleven twelve"
            let host = AndroidRuntime.running {
                VStack {
                    Text(words).width(100)
                    Text(words).width(100).maximumLines(2)
                    Text(words).width(100).lineBreak(.tailTruncation)
                }
            }
            host.layOut()

            let lines = host.views(AndroidTextView.self).map { Java.callInt($0.reference, TestJava.getLineCount) }
            XCTAssertGreaterThan(lines[0], 2)
            let heights = host.views(AndroidTextView.self).map(\.frame.height)
            XCTAssertGreaterThan(heights[0], heights[1])
            XCTAssertGreaterThan(heights[1], heights[2])
        }
    }

    /// Wrapped words held to some lines end the last with an ellipsis; words free of a limit end with none, and a
    /// truncated line keeps its own.
    func testWrappedWordsHeldToSomeLinesEndWithAnEllipsis() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Text("Words held to two lines").maximumLines(2)
                    Text("Words free of a limit")
                    Text("Cut at the start").lineBreak(.headTruncation)
                }
            }
            host.layOut()

            let ends = host.views(AndroidTextView.self).map { view in
                Java.callObject(view.reference, Self.getEllipsize).map { Java.text(Java.callObject($0, Self.name)) }
            }
            XCTAssertEqual(ends, ["END", nil, "START"])
        }
    }

    @MainActor private static let getEllipsize = Java.method(
        JavaAPI.textView, "getEllipsize", "()Landroid/text/TextUtils$TruncateAt;")
    @MainActor private static let name = Java.method(JavaAPI.truncateAt, "name", "()Ljava/lang/String;")

    /// Upper case throughout, and letter spacing in points drawn as Android's share of the text size.
    func testATextsCaseAndLetterSpacingAreItsOwn() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Text("Hello").textCase(.uppercase).font(.size(20)).letterSpacing(2)
            }

            let label = try XCTUnwrap(host.views(AndroidTextView.self).first)
            XCTAssertEqual(label.text, "HELLO")
            let size = Java.callFloat(label.reference, JavaAPI.getTextSize)
            XCTAssertEqual(Java.callFloat(label.reference, TestJava.getLetterSpacing), 4 / size, accuracy: 0.0001)
        }
    }

    /// A gradient runs across the whole view, from its first color at the start point to its last at the end.
    func testABackgroundBrushIsDrawnAcrossTheView() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Text("")
                    .background(Brush.linearGradient(
                        [GradientStop(Color(hex: 0xFF0000), 0), GradientStop(Color(hex: 0x0000FF), 1)],
                        from: Point(x: 0, y: 0),
                        to: Point(x: 1, y: 0)))
                    .width(100)
                    .height(20)
                    .alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()

            let label = try XCTUnwrap(host.views(AndroidTextView.self).first)
            let drawn = label.pixels(at: [(0, 20), (199, 20)])
            XCTAssertGreaterThan(drawn[0] >> 16 & 0xFF, 0xF0, String(drawn[0], radix: 16))
            XCTAssertLessThan(drawn[0] & 0xFF, 0x10, String(drawn[0], radix: 16))
            XCTAssertLessThan(drawn[1] >> 16 & 0xFF, 0x10, String(drawn[1], radix: 16))
            XCTAssertGreaterThan(drawn[1] & 0xFF, 0xF0, String(drawn[1], radix: 16))
        }
    }

    /// A label whose color the tree states not stands in the theme's primary words color.
    func testALabelsWordsStandInTheThemesPrimaryColor() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                Text("Words").alignment(horizontal: .start, vertical: .top)
            }
            host.layOut()

            let label = try XCTUnwrap(host.views(AndroidTextView.self).first)
            let shown = UInt32(bitPattern: Java.callInt(label.reference, AndroidDriver.getCurrentTextColor))
            let primary = UInt32(bitPattern: Java.callStaticInt(
                AndroidDriver.testText, AndroidDriver.primaryWords, .object(AndroidRuntime.context)))
            XCTAssertEqual(String(shown, radix: 16), String(primary, radix: 16))
        }
    }
}
