// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension ViewFamily {
    @MainActor
    static func sizedInSplit(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).itsSplitLengthSetsTheRoomBeforeTheNextPanel", proves: [
            VerdictSubject(ViewContract.splitLength, on: element),
        ], needs: [
            VerdictSubject(SplitViewContract.self), VerdictSubject(ViewContract.layoutFrameChanged, on: RectangleContract.self),
        ]) { s in
            let width = State(wrappedValue: 64.0)
            let frame = Received<[Double]>()
            s.start {
                VStack {
                    SplitView(.horizontal) {
                        Specimens.view(element, [Write(ViewContract.splitLength, GridLength.fixed(width.wrappedValue))])
                        Rectangle().onEvent(ViewContract.layoutFrameChanged) { frame.values.append($0) }
                    }
                    .dividerThickness(8).width(200).height(80)
                }
            }
            let place = { frame.values.last.map(ViewFrameReport.place) }
            s.settle { place() == [72, 0, 128, 80] }
            s.expect(place(), [72, 0, 128, 80], "the next panel starts after the fixed panel and its divider")
            width.wrappedValue = 96
            s.settle { place() == [104, 0, 96, 80] }
            s.expect(place(), [104, 0, 96, 80], "the next panel follows the changed length")
        }
    }
}
