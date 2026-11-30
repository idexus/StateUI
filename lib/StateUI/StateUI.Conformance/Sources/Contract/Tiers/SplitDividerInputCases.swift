// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension FocusElementFamily {
    @MainActor
    static var focusesTheDivider: ConformanceCase {
        ConformanceCase("SplitDivider.theKeyboardComesToTheDividerAndLeavesIt", proves: [
            VerdictSubject(FocusElementContract.focus, on: SplitDividerContract.name),
            VerdictSubject(FocusElementContract.unfocus, on: SplitDividerContract.name),
            VerdictSubject(FocusElementContract.isFocusedChanged, on: SplitDividerContract.name),
        ]) { s in
            s.start {
                VStack {
                    SplitView(.horizontal) { Rectangle(); Rectangle() }
                        .divider { divider in
                            if divider.isFocused { Capsule().id("taken") } else { Capsule().id("free") }
                        }
                        .width(208).height(80)
                    TextField("Next").id("next")
                }
            }
            let handle = try s.element(ofType: .splitDivider)
            try s.perform(.focus, on: handle)
            s.settle { (try? s.element("taken")) != nil }
            s.expect(try s.focused(handle), true, "the divider holds the keyboard")
            try s.perform(.focus, on: s.element("next"))
            s.settle { (try? s.element("free")) != nil }
            s.expect(try s.focused(handle), false, "the keyboard left the divider")
            s.expect(try s.focused(s.element("next")), true, "the next control holds the keyboard")
        }
    }
}

extension KeyboardElementFamily {
    @MainActor
    static var adjustsTheDivider: ConformanceCase {
        ConformanceCase("SplitDivider.theFocusedDividerTakesOnlyTheArrowsAcrossItsBoundary", proves: [
            VerdictSubject(KeyboardElementContract.keysTaken, on: SplitDividerContract.name),
            VerdictSubject(KeyboardElementContract.keyPressed, on: SplitDividerContract.name),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self)]) { s in
            let frame = Received<[Double]>()
            s.start {
                VStack {
                    SplitView(.horizontal) {
                        Rectangle().onEvent(ViewContract.layoutFrameChanged) { frame.values.append($0) }
                        Rectangle()
                    }.dividerThickness(8).width(208).height(80)
                }
            }
            let handle = try s.element(ofType: .splitDivider)
            let width = { frame.values.last.map(ViewFrameReport.size)?.first }
            try s.perform(.focus, on: handle)
            s.settle { width() == 100 }
            try s.perform(.pressKeys(KeyboardShortcut(.upArrow, modifiers: [])), on: handle)
            s.turn()
            s.expect(width(), 100, "an arrow along the divider leaves both panels in place")
            try s.perform(.pressKeys(KeyboardShortcut(.rightArrow, modifiers: [])), on: handle)
            s.settle { width() == 108 }
            s.expect(width(), 108, "the arrow across the divider grows its leading panel")
            try s.perform(.pressKeys(KeyboardShortcut(.leftArrow, modifiers: [])), on: handle)
            s.settle { width() == 100 }
            s.expect(width(), 100, "the opposite arrow gives the room back")
        }
    }
}
