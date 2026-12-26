// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitTextViewTests: XCTestCase {
    @MainActor
    func testPlainTextMapsTypographySpacingDecorationAndPadding() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties = [
            .text: .string("StateUI"),
            .textCase: .enumeration(TextCase.uppercase.rawValue),
            .textColor: .color(red: 20, green: 40, blue: 60, alpha: 255),
            .fontSize: .number(18),
            .fontWeight: FontWeight.bold.memberValue,
            .letterSpacing: .number(2),
            .textDecorations: .enumeration(
                TextDecorations.underline.union(.strikethrough).rawValue),
            .lineHeight: .number(1.5),
            .padding: .numbers([4, 5, 6, 7]),
            .horizontalTextAlignment: .enumeration(TextAlignment.center.rawValue),
            .verticalTextAlignment: .enumeration(VerticalTextAlignment.bottom.rawValue),
        ]

        host.applyForTesting(tree(label))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("label")) as? AppKitTextView)
        let attributes = native.attributedStringValue.attributes(at: 0, effectiveRange: nil)
        XCTAssertEqual(native.stringValue, "STATEUI")
        XCTAssertEqual((attributes[.font] as? NSFont)?.pointSize, 18)
        XCTAssertEqual(attributes[.kern] as? Double, 2)
        XCTAssertEqual(attributes[.underlineStyle] as? Int, NSUnderlineStyle.single.rawValue)
        XCTAssertEqual(attributes[.strikethroughStyle] as? Int, NSUnderlineStyle.single.rawValue)
        XCTAssertEqual(native.padding.top, 5)
        XCTAssertEqual(native.padding.left, 4)
        XCTAssertEqual(native.padding.bottom, 7)
        XCTAssertEqual(native.padding.right, 6)
        XCTAssertEqual(native.horizontalTextAlignment, .center)
        XCTAssertEqual(native.verticalTextAlignment, .end)
    }

    /// Where a text's words LAND, which is a different question from which
    /// alignment the view was handed: a cell draws attributed text by the
    /// paragraph style inside that text, so a stored `.center` proves nothing
    /// on its own.
    @MainActor
    func testATextsTextAlignmentMovesTheWordsItDraws() throws {
        let host = AppKitRuntime.running {
            VStack {
                Text("short").textAlignment(horizontal: .start)
                Text("short").textAlignment(horizontal: .center)
                Text("short").textAlignment(horizontal: .end)
            }
        }
        defer { host.finish() }
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        content.frame = NSRect(x: 0, y: 0, width: 400, height: 180)
        content.layoutSubtreeIfNeeded()

        let labels = host.nativeViews(AppKitTextView.self)
        XCTAssertEqual(labels.count, 3)
        XCTAssertEqual(labels[1].bounds.width, 400, "a label fills the stack it sits in")
        let ink = try labels.map { try firstInkColumn(of: $0) }

        XCTAssertGreaterThan(
            ink[1], ink[0] + 40,
            "centered words start well right of words at the start "
                + "(\(ink[1]) against \(ink[0]))")
        XCTAssertGreaterThan(
            ink[2], ink[1] + 40,
            "words at the end start well right of centered words "
                + "(\(ink[2]) against \(ink[1]))")
    }

    /// A line's start and end follow the direction: right to left, a text, a field, a search field, an editor and a
    /// picker standing at the end all stand at the left.
    @MainActor
    func testATextsEndFollowsTheDirectionAsAFieldsDoes() throws {
        let host = AppKitRuntime.running {
            VStack {
                Text("short").textAlignment(horizontal: .end)
                TextField("Ada").textAlignment(horizontal: .end)
                SearchField("Ada").textAlignment(horizontal: .end)
                TextEditor("Ada").textAlignment(horizontal: .end)
            }
            .layoutDirection(.rightToLeft)
        }
        defer { host.finish() }
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        content.frame = NSRect(x: 0, y: 0, width: 400, height: 300)
        content.layoutSubtreeIfNeeded()

        let label = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
        XCTAssertEqual(label.horizontalTextAlignment, .left, "a text")
        XCTAssertLessThan(try firstInkColumn(of: label), 40, "its words drawn at the left")
        XCTAssertEqual(host.nativeViews(AppKitTextFieldView.self).first?.textField.alignment, .left, "a field")
        XCTAssertEqual(host.nativeViews(AppKitSearchFieldView.self).first?.alignment, .left, "a search field")
        XCTAssertEqual(host.nativeViews(AppKitTextEditorView.self).first?.textView.alignment, .left, "an editor")
    }

    /// A padding's start and end follow the direction: a text's and a button's start stand at the left left to right
    /// and at the right right to left - again as the direction turns.
    @MainActor
    func testAPaddingsStartStandsWhereTheDirectionStarts() throws {
        let rightToLeft = State(wrappedValue: false)
        let host = AppKitRuntime.running {
            VStack {
                Text("Ada").padding(start: 16, top: 0, end: 2, bottom: 0)
                Button("Go").padding(start: 16, top: 0, end: 2, bottom: 0)
            }
            .layoutDirection(rightToLeft.wrappedValue ? .rightToLeft : .leftToRight)
        }
        defer { host.finish() }
        let label = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)
        let cell = try XCTUnwrap(host.nativeViews(NSButton.self).first?.cell as? AppKitButtonCell)
        func settle(until done: () -> Bool) {
            for _ in 0..<100 {
                guard !done() else { break }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
                host.runtime.pump.turn()
            }
        }
        XCTAssertEqual([label.padding.left, label.padding.right], [16, 2], "a text's start at the left")
        XCTAssertEqual([cell.padding.left, cell.padding.right], [16, 2], "a button's start at the left")

        rightToLeft.wrappedValue = true
        settle { label.padding.right == 16 && cell.padding.right == 16 }
        XCTAssertEqual([label.padding.left, label.padding.right], [2, 16], "a text's start at the right")
        XCTAssertEqual([cell.padding.left, cell.padding.right], [2, 16], "a button's start at the right")
    }

    /// The words `text` of `size` points in every color of a listing, a run a word, as tall a line as `line` says.
    private func colored(_ text: String, size: CGFloat, line: CGFloat = 0) -> NSAttributedString {
        let made = NSMutableAttributedString()
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = line
        for (place, word) in text.split(separator: " ", omittingEmptySubsequences: false).enumerated() {
            made.append(NSAttributedString(string: (place == 0 ? "" : " ") + word, attributes: [
                .font: NSFont.systemFont(ofSize: size, weight: place % 2 == 0 ? .regular : .bold),
                .foregroundColor: [NSColor.red, .blue, .labelColor][place % 3], .paragraphStyle: paragraph,
            ]))
        }
        return made
    }

    private func label(_ text: NSAttributedString, breaking: LineBreak = .wordWrap) -> AppKitTextView {
        let view = AppKitTextView()
        view.apply(
            attributedText: text, padding: NSEdgeInsets(), horizontalAlignment: .left, verticalAlignment: .start,
            breaking: breaking, maximumNumberOfLines: 0)
        return view
    }

    /// A TEXT OF SEVERAL PARAGRAPHS MEASURES AS ITS CELL SAYS THE WHOLE, whatever its fonts, its lines' height, its room
    /// and how it breaks - though it is measured a paragraph at a time.
    func testParagraphsMeasureAsTheCellSaysTheWhole() throws {
        let texts = [
            "One\nTwo\nThree", "One\n\nThree\n", "\nOne", "Zażółć 👨‍👩‍👧 漢字\r\nsecond",
            "A longer line of words that wraps in the room it is given\nand one more of it, long as well\n\nEnd",
        ]
        var off: [String] = []
        for text in texts {
            for (size, line) in [(CGFloat(11), CGFloat(0)), (13, 0), (15, 28), (22, 0)] {
                for breaking in [LineBreak.wordWrap, .characterWrap, .noWrap, .tailTruncation, .headTruncation, .middleTruncation] {
                    let view = label(colored(text, size: size, line: line), breaking: breaking)
                    let field = try XCTUnwrap(view.subviews.first as? NSTextField)
                    for width in [nil, 150, 400] as [CGFloat?] {
                        let whole = try XCTUnwrap(field.cell).cellSize(forBounds: NSRect(
                            x: 0, y: 0, width: width ?? .greatestFiniteMagnitude, height: .greatestFiniteMagnitude))
                        let measured = view.fittingContentSize(width: width)
                        let expected = NSSize(width: min(ceil(whole.width), width ?? .infinity), height: ceil(whole.height))
                        if abs(measured.width - expected.width) > 1 || abs(measured.height - expected.height) > 0.5 {
                            off.append("\(text.prefix(8).debugDescription) \(size) \(breaking) in \(width ?? 0): \(measured) not \(expected)")
                        }
                    }
                }
            }
        }
        XCTAssertEqual(off, [])
    }

    /// A LISTING OF EIGHT HUNDRED LINES IS MEASURED WELL UNDER A SECOND - some thirty milliseconds, where the cell asked for
    /// the whole takes five seconds and more: it lays out what is left of the text again for every line of it.
    func testALongTextIsMeasuredAtOnce() {
        let text = colored((0..<800).map { "let value\($0) = one and two and three" }.joined(separator: "\n"), size: 11)
        let view = label(text)
        let began = DispatchTime.now().uptimeNanoseconds
        XCTAssertGreaterThan(view.fittingContentSize(width: 700).height, 8_000)
        let took = Double(DispatchTime.now().uptimeNanoseconds - began) / 1e6
        XCTAssertLessThan(took, 1_000, "the page showing it stands still meanwhile")
    }

    /// A long text a scroller shows part of draws strip by strip from one layout of its words: uncovering more of
    /// it lays nothing out again, where a label of its own lays the whole text out for every strip.
    @MainActor
    func testALongTextDrawsEachStripFromOneLayout() throws {
        let host = AppKitRuntime.running {
            ScrollView {
                Text(String(repeating: "The same words, line after line. ", count: 300))
            }
            .height(120)
        }
        defer { host.finish() }
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        content.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        content.layoutSubtreeIfNeeded()

        let label = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first?.subviews.first as? AppKitLabel)
        XCTAssertGreaterThan(label.bounds.height, 400, "the text stands taller than the scroller shows")
        XCTAssertTrue(label.cell?.wraps == true && label.maximumNumberOfLines == 0, "a label that wraps, every line shown")
        for top in stride(from: 0.0, to: 400, by: 40) {
            let strip = NSRect(x: 0, y: top, width: label.bounds.width, height: 40)
            let drawn = try XCTUnwrap(label.bitmapImageRepForCachingDisplay(in: strip))
            label.cacheDisplay(in: strip, to: drawn)
        }
        XCTAssertEqual(label.layoutsForTesting, 1, "ten strips drawn from one layout")
    }

    /// Where a text's words sit DOWN the height it was given. This one moves
    /// the native field's frame rather than the text inside it, so it answers a
    /// different question from the alignment across the width - and it is
    /// measured the same way, as ink.
    @MainActor
    func testATextsVerticalTextAlignmentMovesTheWordsItDraws() throws {
        let host = AppKitRuntime.running {
            VStack {
                Text("short").textAlignment(vertical: .top).height(60)
                Text("short").textAlignment(vertical: .center).height(60)
                Text("short").textAlignment(vertical: .bottom).height(60)
            }
        }
        defer { host.finish() }
        let content = try XCTUnwrap(host.windowsForTesting.first?.window?.contentView)
        content.frame = NSRect(x: 0, y: 0, width: 400, height: 220)
        content.layoutSubtreeIfNeeded()

        let labels = host.nativeViews(AppKitTextView.self)
        XCTAssertEqual(labels.count, 3)
        XCTAssertEqual(labels[1].bounds.height, 60, "a label keeps the height it asked for")
        let ink = try labels.map { try firstInkRow(of: $0) }

        XCTAssertGreaterThan(
            ink[1], ink[0] + 10,
            "centered words sit below words at the start "
                + "(\(ink[1]) against \(ink[0]))")
        XCTAssertGreaterThan(
            ink[2], ink[1] + 10,
            "words at the end sit below centered words "
                + "(\(ink[2]) against \(ink[1]))")
    }

    @MainActor
    func testFormattedSpansBecomeOneAttributedNativeString() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var first = HostPatch(id: .named("first"), type: .textSpan)
        first.properties = [
            .text: .string("let "),
            .textColor: .color(red: 128, green: 0, blue: 128, alpha: 255),
            .fontWeight: FontWeight.bold.memberValue,
        ]
        var second = HostPatch(id: .named("second"), type: .textSpan)
        second.properties = [
            .text: .string("counter"),
            .background: .color(red: 240, green: 230, blue: 140, alpha: 255),
            .textCase: .enumeration(TextCase.uppercase.rawValue),
        ]
        var formatted = HostPatch(id: .named("formatted"), type: .textSpans)
        formatted.children = .arranged([first, second])
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties[.fontSize] = .number(15)
        label.children = .arranged([formatted])

        host.applyForTesting(tree(label))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("label")) as? AppKitTextView)
        XCTAssertEqual(native.stringValue, "let COUNTER")
        XCTAssertNotNil(native.attributedStringValue.attribute(
            .foregroundColor, at: 0, effectiveRange: nil) as? NSColor)
        XCTAssertNotNil(native.attributedStringValue.attribute(
            .backgroundColor, at: 4, effectiveRange: nil) as? NSColor)
        XCTAssertTrue(
            (native.attributedStringValue.attribute(.font, at: 0, effectiveRange: nil)
                as? NSFont)?.fontDescriptor.symbolicTraits.contains(.bold) == true)
    }

    @MainActor
    func testSparseSpanPatchLeavesEveryOtherRunUnchanged() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var first = HostPatch(id: .named("first"), type: .textSpan)
        first.properties = [.text: .string("A"), .textColor: .color(
            red: 0, green: 0, blue: 0, alpha: 255)]
        var second = HostPatch(id: .named("second"), type: .textSpan)
        second.properties = [.text: .string("B"), .textColor: .color(
            red: 0, green: 0, blue: 255, alpha: 255)]
        var formatted = HostPatch(id: .named("formatted"), type: .textSpans)
        formatted.children = .arranged([first, second])
        var label = HostPatch(id: .named("label"), type: .text)
        label.children = .arranged([formatted])
        host.applyForTesting(tree(label))

        var changedSecond = HostPatch(id: .named("second"), type: .textSpan)
        changedSecond.properties[.textColor] = .color(
            red: 255, green: 0, blue: 0, alpha: 255)
        var changedFormatted = HostPatch(id: .named("formatted"), type: .textSpans)
        changedFormatted.children = .changed([changedSecond])
        var changedLabel = HostPatch(id: .named("label"), type: .text)
        changedLabel.children = .changed([changedFormatted])
        host.applyForTesting(changedTree(changedLabel))

        let native = try XCTUnwrap(
            host.viewForTesting(id: .named("label")) as? AppKitTextView)
        XCTAssertEqual(native.stringValue, "AB")
        let firstColor = try XCTUnwrap((native.attributedStringValue.attribute(
            .foregroundColor, at: 0, effectiveRange: nil) as? NSColor)?.usingColorSpace(.sRGB))
        let secondColor = try XCTUnwrap((native.attributedStringValue.attribute(
            .foregroundColor, at: 1, effectiveRange: nil) as? NSColor)?.usingColorSpace(.sRGB))
        XCTAssertEqual(firstColor.redComponent, 0, accuracy: 0.001)
        XCTAssertEqual(secondColor.redComponent, 1, accuracy: 0.001)
    }

    @MainActor
    func testVerticalAlignmentUsesThePaddedContentRectangle() {
        let view = AppKitTextView()
        view.frame = NSRect(x: 0, y: 0, width: 100, height: 80)
        view.apply(
            attributedText: NSAttributedString(
                string: "one line", attributes: [.font: NSFont.systemFont(ofSize: 12)]),
            padding: NSEdgeInsets(top: 6, left: 4, bottom: 10, right: 8),
            horizontalAlignment: .left,
            verticalAlignment: .end,
            breaking: .noWrap,
            maximumNumberOfLines: 1)

        view.layoutSubtreeIfNeeded()

        XCTAssertEqual(view.textFrame.minX, 4, accuracy: 0.001)
        XCTAssertEqual(view.textFrame.maxY, 70, accuracy: 0.001)
        XCTAssertLessThan(view.textFrame.height, 64)
    }

    @MainActor
    func testAWidthConstraintMeasuresWrappingWithoutInventingFill() {
        let view = AppKitTextView()
        view.apply(
            attributedText: NSAttributedString(
                string: "short", attributes: [.font: NSFont.systemFont(ofSize: 13)]),
            padding: NSEdgeInsets(top: 2, left: 5, bottom: 3, right: 7),
            horizontalAlignment: .left,
            verticalAlignment: .start,
            breaking: .wordWrap,
            maximumNumberOfLines: 0)

        let measured = view.fittingContentSize(width: 300)

        XCTAssertLessThan(measured.width, 100)
        XCTAssertGreaterThanOrEqual(measured.width, 12)
    }

    @MainActor
    func testMaximumLinesUsesTheAuthoredParagraphLineHeight() {
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = 30
        paragraph.maximumLineHeight = 30
        let view = AppKitTextView()
        view.apply(
            attributedText: NSAttributedString(
                string: "one\ntwo\nthree",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 10),
                    .paragraphStyle: paragraph,
                ]),
            padding: NSEdgeInsets(),
            horizontalAlignment: .left,
            verticalAlignment: .start,
            breaking: .wordWrap,
            maximumNumberOfLines: 2)

        XCTAssertEqual(view.fittingContentSize(width: 100).height, 60, accuracy: 1)
    }

    /// A text's font family reaches its native text.
    @MainActor
    func testATextsFontFamilyComesThroughTheHost() throws {
        let host = AppKitRuntime.running { Text("Ada").font(.family("Menlo")) }
        defer { host.finish() }
        let label = try XCTUnwrap(host.nativeViews(AppKitTextView.self).first)

        let font = label.attributedStringValue.attribute(.font, at: 0, effectiveRange: nil)
        XCTAssertEqual((font as? NSFont)?.familyName, "Menlo")
    }

    /// A label's line break and line count reach its native text: a clip or
    /// a cut shows one line whatever the count, and a wrap shows the count it
    /// was given. A label that says neither wraps without a limit.
    @MainActor
    func testATextsLineBreakAndMaximumLinesReachItsNativeText() throws {
        let host = AppKitRuntime.running {
            VStack {
                Text("Plain")
                Text("Clip").lineBreak(.noWrap).maximumLines(3)
                Text("Words").lineBreak(.wordWrap).maximumLines(3)
                Text("Characters").lineBreak(.characterWrap).maximumLines(3)
                Text("Head").lineBreak(.headTruncation).maximumLines(3)
                Text("Tail").lineBreak(.tailTruncation).maximumLines(3)
                Text("Middle").lineBreak(.middleTruncation).maximumLines(3)
            }
        }
        defer { host.finish() }
        let texts = host.nativeViews(AppKitTextView.self).map {
            $0.subviews.compactMap { $0 as? NSTextField }.first
        }

        XCTAssertEqual(texts.map { $0?.lineBreakMode }, [
            .byWordWrapping, .byClipping, .byWordWrapping, .byCharWrapping,
            .byTruncatingHead, .byTruncatingTail, .byTruncatingMiddle,
        ])
        XCTAssertEqual(texts.map { $0?.maximumNumberOfLines }, [0, 1, 3, 3, 1, 1, 1])
        XCTAssertEqual(texts.map { $0?.cell?.truncatesLastVisibleLine }, [false, false, true, true, false, false, false],
                       "wrapped words held to some lines end the last with an ellipsis")
    }
}

#endif
