// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SafeAreaElementContract` on a host: a layout, a scroller or a list standing a page whole runs under what stands over
/// the page where it ignores the safe area, the keyboard included, and stands clear of it where it does not - and in a
/// panel, on every host, under an inset along an edge it ignores.
@_spi(Host) public enum SafeAreaElementFamily: ConformanceFamily {
    public static let name = "SafeAreaElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(SafeAreaElementContract.self)
            .flatMap { [underTheBars($0), clearOfTheKeyboard($0), underAnInset($0)] }
    }

    /// An element in a panel runs under the inset along the edge it ignores, its room the panel's whole, and stands
    /// clear of it again told to ignore none: what a desktop window, with nothing over its content, shows of it.
    @MainActor
    static func underAnInset(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).runsUnderAnInsetAlongTheEdgeItIgnores", proves: [
            VerdictSubject(SafeAreaElementContract.ignoresSafeArea, on: element),
        ], needs: [VerdictSubject(SafeAreaInsetContract.self)]) { s in
            let edges = State<SafeAreaEdges>(wrappedValue: [])
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    standing(element, ignores: edges.wrappedValue, heard: { frames.values.append($0) }) {
                        Rectangle().fill(.red)
                    }
                    .safeAreaInset(edge: .top) { Rectangle().fill(.blue).height(40) }
                    .width(300).height(180)
                }
                .alignment(horizontal: .start, vertical: .top)
            }
            let stands = { (room: [Double]) in
                frames.values.last.map { zip($0.prefix(4), room).allSatisfy { abs($0 - $1) < 1 } } == true
            }
            for (ignored, room) in [(SafeAreaEdges(), [0.0, 40, 300, 140]), (.top, [0, 0, 300, 180]), ([], [0, 40, 300, 140])] {
                edges.wrappedValue = ignored
                s.settle { stands(room) }
                s.expect(stands(room), true, "\(room) ignoring \(ignored.rawValue): \(frames.values.last ?? [])")
            }
        }
    }

    /// An element standing a page whole reaches out under what stands over the page - a window's bar, a status bar, a
    /// home indicator - where the tree says it ignores the safe area, its room the larger by it and
    /// holding the one it stood in, and stands back clear of it told to ignore none.
    @MainActor
    static func underTheBars(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).runsUnderWhatStandsOverItsPageWhereItIgnoresTheSafeArea", proves: [
            VerdictSubject(SafeAreaElementContract.ignoresSafeArea, on: element),
        ]) { s in
            let edges = State<SafeAreaEdges>(wrappedValue: [])
            let frames = Received<[Double]>()
            s.start {
                standing(element, ignores: edges.wrappedValue, heard: { frames.values.append($0) }) {
                    Rectangle()
                        .fill(.red)
                }
                .pageTitle("Under")
            }

            // A phone's bars, where the host's test window stands under none.
            try s.standUnderSystemBars(top: 24, bottom: 48)

            // Its room in the window: top, bottom, left, right.
            let room = { () -> [Double]? in
                guard let frame = frames.values.last else { return nil }
                let (corner, size) = (ViewFrameReport.inWindow(frame), ViewFrameReport.size(frame))
                return [corner[1], corner[1] + size[1], corner[0], corner[0] + size[0]]
            }
            s.settle { room() != nil }
            let clear = room() ?? []

            edges.wrappedValue = .all
            s.settle { room() != nil && room() != clear }
            let under = room() ?? []
            let holds = under.count == 4 && clear.count == 4 && under[0] <= clear[0] && under[1] >= clear[1]
                && under[2] <= clear[2] && under[3] >= clear[3]
            s.expect(holds && under != clear, true, "under what stands over it: \(under) around \(clear)")

            edges.wrappedValue = []
            s.settle { room() == clear }
            s.expect(room(), clear, "and clear of it again")
        }
    }

    /// An element standing a page whole stands clear of the keyboard docked at the window's foot - its foot as far above
    /// the window's as the keyboard is tall - runs under it where the tree says it ignores the bottom of the safe
    /// area, and stands as it stood once the keyboard goes.
    @MainActor
    static func clearOfTheKeyboard(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).standsClearOfTheKeyboardOrUnderItWhereItIgnoresTheSafeArea", proves: [
            VerdictSubject(SafeAreaElementContract.ignoresSafeArea, on: element),
        ]) { s in
            let edges = State<SafeAreaEdges>(wrappedValue: [])
            let frames = Received<[Double]>()
            s.start {
                standing(element, ignores: edges.wrappedValue, heard: { frames.values.append($0) }) {
                    Rectangle()
                        .fill(.red)
                }
            }

            // The foot of its room in the window.
            let foot = { () -> Double? in
                frames.values.last.map { ViewFrameReport.inWindow($0)[1] + ViewFrameReport.size($0)[1] }
            }
            s.settle { foot() != nil }
            let alone = foot() ?? 0

            let keyboard = 300.0
            try s.standUnderKeyboard(height: keyboard)
            s.settle { (foot() ?? alone) < alone }
            let clear = foot() ?? alone

            edges.wrappedValue = [.bottom]
            s.settle { (foot() ?? clear) > clear }
            let under = foot() ?? clear
            s.expect(abs(under - clear - keyboard) < 1, true, "clear of the keyboard by its height, \(under - clear) under it")

            edges.wrappedValue = []
            s.settle { foot() == clear }
            s.expect(foot(), clear, "and clear of it again")

            try s.standUnderKeyboard(height: 0)
            s.settle { foot() == alone }
            s.expect(foot(), alone, "and where it stood once the keyboard goes")
        }
    }

    /// An element of `element`'s kind holding `content`, ignoring the safe area as said, its frames told to `heard`.
    @MainActor
    private static func standing(
        _ element: String, ignores: SafeAreaEdges, heard: @escaping @MainActor ([Double]) -> Void,
        _ content: () -> any View
    ) -> AnyView {
        let dressing = Dressing([
            Write(SafeAreaElementContract.ignoresSafeArea, ignores), HearFrame(ViewContract.layoutFrame, heard),
        ], id: "layout")
        let held = AnyView(content())
        switch element {
        case "ScrollView": return AnyView(dressing.dress(ScrollView { held }))
        case "ItemsView": return AnyView(dressing.dress(ItemsView(0..<3) { Text("Item \($0)") }))
        default: return Holding.layout(element, ignores: ignores, heard: heard, content)
        }
    }
}
