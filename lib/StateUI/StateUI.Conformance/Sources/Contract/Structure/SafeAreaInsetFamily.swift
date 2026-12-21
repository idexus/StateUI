// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `SafeAreaInsetContract` on a host: a view written along an edge of another stands there, the other clear of it in
/// the rest of its room, the last written outermost, apart by its spacing or over by less than nothing; around a stack
/// it is the stack's own and stays the element it is as pages come and go.
@_spi(Host) public enum SafeAreaInsetFamily: ConformanceFamily {
    public static let name = "SafeAreaInset"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("standsAloneAlongItsViewsEdge", proves: [VerdictSubject(SafeAreaInsetContract.self)]) { s in
                s.start {
                    Rectangle()
                        .fill(.red)
                        .id("content")
                        .safeAreaInset(edge: .top, spacing: 0) {
                            Rectangle().fill(.blue).height(40).id("bar")
                        }
                }
                try s.settle { try abs(s.place(of: s.element("bar")).height - 40) < 1 }
                let (content, bar) = (try s.place(of: s.element("content")), try s.place(of: s.element("bar")))
                s.expect(bar.y + bar.height <= content.y + 0.5, true, "the content below its inset: \(content), \(bar)")
                s.expect(abs(bar.width - content.width) < 1, true, "the inset across the content: \(content), \(bar)")
            },
            eachEdge(.leftToRight, named: "eachEdgeStandsItsViewAlongItTheLastOutermost"),
            eachEdge(.rightToLeft, named: "eachEdgeStandsItsViewAlongItRightToLeft"),
            ConformanceCase("itsSpacingStandsTheContentApartOrOverIt", proves: [
                VerdictSubject(SafeAreaInsetContract.spacing),
            ]) { s in
                let spacing = State(wrappedValue: 16.0)
                s.start {
                    Rectangle()
                        .fill(.red)
                        .id("content")
                        .safeAreaInset(edge: .top, spacing: spacing.wrappedValue) {
                            Rectangle().fill(.blue).height(40).id("bar")
                        }
                }
                let gap = { () throws -> Double in
                    let (content, bar) = (try s.place(of: s.element("content")), try s.place(of: s.element("bar")))
                    return content.y - (bar.y + bar.height)
                }
                try s.settle { try abs(gap() - 16) < 1 }
                s.expect(try abs(gap() - 16) < 1, true, "apart by its spacing: \(try gap())")

                spacing.wrappedValue = -10
                try s.settle { try abs(gap() + 10) < 1 }
                s.expect(try abs(gap() + 10) < 1, true, "over its last ten points: \(try gap())")
            },
            ConformanceCase("aStacksInsetStaysItselfAsItsPagesComeAndGo", proves: [
                VerdictSubject(SafeAreaInsetContract.self),
            ], needs: [VerdictSubject(NavigationStackContract.self), VerdictSubject(PageElementContract.title, on: "Page")]) { s in
                let path = State(wrappedValue: [Int]())
                s.start {
                    NavigationStack(path.projectedValue) {
                        PhasePage(title: "Root", log: Received())
                    } destination: { number in
                        PhasePage(title: "Detail \(number)", log: Received())
                    }
                    .safeAreaInset(edge: .bottom, spacing: 0) { Text("Status").id("status") }
                }
                let window = try s.element(ofType: WindowContract.nodeType)
                try s.settle { try s.held(WindowContract.title, on: window) == "Root" }
                let status = try s.element("status")
                try s.settle { try s.place(of: status).height > 0 }
                for (path: next, title: title) in [(path: [7], title: "Detail 7"), (path: [], title: "Root")] {
                    path.wrappedValue = next
                    try s.settle { try s.held(WindowContract.title, on: window) == title }
                    s.expect(try s.held(WindowContract.title, on: window), title, "the page shown")
                    s.expect(try s.element("status") === status, true, "the same inset over \(title)")
                    s.expect(try s.place(of: status).height > 0, true, "standing on the screen over \(title)")
                }
            },
        ]
    }

    /// The case of the four edges in `direction`: the start on the left left to right, on the right right to left.
    @MainActor
    private static func eachEdge(_ direction: LayoutDirection, named name: String) -> ConformanceCase {
        ConformanceCase(name, proves: [VerdictSubject(SafeAreaInsetContract.edge)]) { s in
            s.start {
                VStack {
                    Rectangle()
                        .fill(.red)
                        .id("content")
                        .safeAreaInset(edge: .top, spacing: 0) { Rectangle().fill(.blue).height(20).id("top") }
                        .safeAreaInset(edge: .bottom, spacing: 0) { Rectangle().fill(.blue).height(20).id("bottom") }
                        .safeAreaInset(edge: .start, spacing: 0) { Rectangle().fill(.green).width(30).id("start") }
                        .safeAreaInset(edge: .end, spacing: 0) { Rectangle().fill(.green).width(30).id("end") }
                }
                .layoutDirection(direction)
            }
            try s.settle { try abs(s.place(of: s.element("end")).width - 30) < 1 }
            let place = { (id: String) in try s.place(of: s.element(id)) }
            let (content, top, bottom) = (try place("content"), try place("top"), try place("bottom"))
            let (start, end) = (try place("start"), try place("end"))
            let (left, right) = direction == .rightToLeft ? (end, start) : (start, end)
            s.expect(top.y + top.height <= content.y + 0.5, true, "the top above: \(top), \(content)")
            s.expect(bottom.y >= content.y + content.height - 0.5, true, "the bottom below: \(bottom), \(content)")
            s.expect(left.x + left.width <= content.x + 0.5, true, "the left one before: \(left), \(content)")
            s.expect(right.x >= content.x + content.width - 0.5, true, "the right one after: \(right), \(content)")
            s.expect(start.height >= top.height + content.height + bottom.height - 1, true,
                     "the start, written after the top and the bottom, outside both: \(start)")
        }
    }
}
