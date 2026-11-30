// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SpacerContract` on a host: a spacer takes the room its stack's other children leave, so the child after it
/// stands at the stack's far end - each case made for both stacks.
@_spi(Host) public enum SpacerFamily: ConformanceFamily {
    public static let name = "Spacer"

    public static var cases: [ConformanceCase] {
        [MemberCases.standsAlone("Spacer"), takesTheRoomLeft(.horizontal), takesTheRoomLeft(.vertical)]
    }

    /// In a stack 200 long, two boxes of 20 and a space between them: the second box stands at 180.
    @MainActor
    static func takesTheRoomLeft(_ orientation: Orientation) -> ConformanceCase {
        ConformanceCase("\(orientation).aSpacerTakesTheRoomItsStackLeaves", proves: [
            VerdictSubject(SpacerContract.self),
        ], needs: [VerdictSubject(ViewContract.layoutFrameChanged, on: "Rectangle")]) { s in
            let last = Received<[Double]>()
            s.start {
                VStack {
                    Stack(orientation) {
                        Rectangle()
                            .fill(.red)
                            .width(20)
                            .height(20)
                        Spacer()
                        Rectangle()
                            .fill(.blue)
                            .width(20)
                            .height(20)
                            .onEvent(ViewContract.layoutFrameChanged) { last.values.append($0) }
                    }
                    .spacing(8)
                    .width(orientation == .horizontal ? 200 : 40)
                    .height(orientation == .horizontal ? 40 : 200)
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }
            let along = orientation == .horizontal ? 0 : 1
            s.settle { last.values.last.map(ViewFrameReport.place)?[along] == 180 }
            s.expect(last.values.last.map(ViewFrameReport.place)?[along], 180, "at the stack's far end")
        }
    }
}
