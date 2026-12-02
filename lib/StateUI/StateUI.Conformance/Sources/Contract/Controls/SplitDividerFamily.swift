// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An adjustable divider keeps its panel as neighbors change; its decoration follows focus and input.
@_spi(Host) public enum SplitDividerFamily: ConformanceFamily {
    public static let name = "SplitDivider"

    public static var cases: [ConformanceCase] { [changesNeighbors, decoratesFocus, announcedToTheReader, leavesTheKeyboard] }

    /// A hand dragging a divider leaves the keyboard in the field holding it, as a platform's own split view does.
    @MainActor
    private static var leavesTheKeyboard: ConformanceCase {
        ConformanceCase("aDragLeavesTheKeyboardWhereItStood", proves: [VerdictSubject(SplitDividerContract.self)], needs: [
            VerdictSubject(SplitViewContract.self), VerdictSubject(TextFieldContract.self),
            VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self),
        ]) { s in
            let words = State(wrappedValue: "")
            let frames = Received<[Double]>()
            let clock = DriverClock()
            s.start(clock: clock) {
                VStack {
                    TextField(words.projectedValue).id("field")
                    SplitView(.horizontal) {
                        Rectangle()
                        Rectangle().onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                    }
                    .dividerThickness(8).width(208).height(80)
                }
            }
            let field = try s.element("field")
            try s.perform(.focus, on: field)
            s.settle { (try? s.focused(field)) == true }
            s.expect(try s.focused(field), true, "the field holds the keyboard")
            let place = { frames.values.last.map(ViewFrameReport.place)?.first }
            s.settle { place() == 108 }
            s.frames(of: clock, until: 250)
            let handle = try s.element(ofType: .splitDivider)
            // Farther than any platform's touch slop: a drag, not a press, on every device.
            try s.perform(.pan(by: Point(x: 24, y: 0)), on: handle)
            s.settle { place() == 132 }
            s.expect(place(), 132, "the divider moved")
            s.expect(try s.focused(field), true, "the keyboard stays in the field")
            s.expect(try s.focused(handle), false, "the divider took no focus from the hand")
        }
    }

    @MainActor
    private static var announcedToTheReader: ConformanceCase {
        ConformanceCase("aScreenReaderFindsTheNamedAdjustableDivider", proves: [VerdictSubject(SplitDividerContract.self)]) { s in
            s.start {
                VStack {
                    SplitView(.horizontal) { Rectangle(); Rectangle() }.width(200).height(80)
                }
            }
            let handle = try s.element(ofType: .splitDivider)
            s.expect(try s.held(VisualElementContract.accessibilityLabel, on: handle), CoreLink().controlWords.divider, "the native divider's localized name")
            s.expect(try s.held(VisualElementContract.accessibilityRole, on: handle), .adjustable, "the native adjustable divider")
        }
    }

    @MainActor
    private static var changesNeighbors: ConformanceCase {
        ConformanceCase("standsAloneAsTheBoundaryAfterItsPanel", proves: [
            VerdictSubject(SplitDividerContract.self), VerdictSubject(SplitDividerContract.after),
        ], needs: [VerdictSubject(SplitViewContract.self), VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self)]) { s in
            let order = State(wrappedValue: [1, 2, 3])
            let clock = DriverClock()
            let frames = [Received<[Double]>(), Received<[Double]>(), Received<[Double]>()]
            s.start(clock: clock) {
                VStack {
                    SplitView(.horizontal) {
                        ForEach(order.wrappedValue, id: \.self) { index in
                            Rectangle().onEvent(ViewContract.layoutFrameChanged) { frames[index - 1].values.append($0) }
                        }
                    }
                    .dividerThickness(8).width(316).height(80)
                    .motionLaw(.eased(.milliseconds(180), curve: .linear))
                }
            }
            let position = { frames.map { $0.values.last.map(ViewFrameReport.place)?.first } }
            s.settle { position() == [0, 108, 216] }
            let afterOne = try s.element(ofType: .splitDivider)
            order.wrappedValue = [2, 1, 3]
            s.settle { position() == [108, 0, 216] }
            s.expect(position(), [108, 0, 216], "panel one now precedes panel three")
            s.frames(of: clock, until: 250)
            // Farther than any platform's touch slop: a drag, not a press, on every device.
            try s.perform(.pan(by: Point(x: 24, y: 0)), on: afterOne)
            s.settle { position() == [108, 0, 240] }
            s.expect(position(), [108, 0, 240], "the very same divider changes panel one and its new neighbor")
        }
    }

    @MainActor
    private static var decoratesFocus: ConformanceCase {
        ConformanceCase("theCustomDrawingFollowsTheDividersFocus", proves: [
            VerdictSubject(SplitDividerContract.contextChanged),
        ], needs: [VerdictSubject(SplitViewContract.self), VerdictSubject(FocusElementContract.isFocusedChanged, on: SplitDividerContract.self)]) { s in
            s.start {
                VStack {
                    SplitView(.vertical) {
                        Rectangle()
                        Rectangle()
                    }
                    .divider { divider in
                        if divider.isFocused && divider.isAdjustable && divider.orientation == .horizontal {
                            Capsule().id("focusedDrawing")
                        } else {
                            Capsule().id("restingDrawing")
                        }
                    }
                    .width(200).height(180)
                }
            }
            _ = try s.element("restingDrawing")
            let handle = try s.element(ofType: .splitDivider)
            try s.perform(.focus, on: handle)
            s.settle { (try? s.element("focusedDrawing")) != nil }
            s.expect((try? s.element("focusedDrawing")) != nil, true, "native focus reached the custom drawing")
            s.expect(try s.element(ofType: .splitDivider) === handle, true, "the same focused divider")
        }
    }
}
