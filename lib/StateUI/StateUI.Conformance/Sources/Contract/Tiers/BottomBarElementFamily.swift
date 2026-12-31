// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `BottomBarElementContract` on a host: the bar at a page's foot holds the look its arrangement gives it apart from the
/// one at the top, and the look the tree changes it to, on every element wearing the tier.
@_spi(Host) public enum BottomBarElementFamily: ConformanceFamily {
    public static let name = "BottomBarElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(BottomBarElementContract.self).flatMap { element in
            [
                MemberCases.holds(
                    BottomBarElementContract.bottomBarItemLook, on: element, .rounded, then: .glass,
                    page: withAFoot(_:_:beside:), late: true),
                MemberCases.holds(
                    BottomBarElementContract.bottomBarGroupSpacing, on: element, 6, then: 14,
                    page: withAFoot(_:_:beside:), late: true),
            ]
        } + [eachBarWearsItsOwn]
    }

    /// The page of the bar's family with a button on the bar at its foot.
    @MainActor
    private static func withAFoot(_ element: String, _ worn: [any Worn], beside: [any View]) -> AnyView {
        BarElementFamily.declaring(
            element, worn, beside: beside + [Text("Foot").toolbar(.bottom) { Button("Print") {} }])
    }

    /// A look said of both bars stands on both, one said of the foot on the foot alone, and said of both again on both
    /// again: of two words said of one bar the later stands.
    @MainActor private static var eachBarWearsItsOwn: ConformanceCase {
        ConformanceCase("NavigationStack.eachBarWearsTheLookSaidOfIt", proves: [
            VerdictSubject(BottomBarElementContract.bottomBarItemLook, on: NavigationStackContract.self),
        ], needs: [
            VerdictSubject(BarElementContract.barItemLook, on: NavigationStackContract.self),
            VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
        ]) { s in
            let step = State(wrappedValue: 0)
            s.start { bars(at: step.wrappedValue) { step.wrappedValue += 1 } }
            let stack = try s.specimen("NavigationStack")
            let looks: [(top: BarItemLook, foot: BarItemLook)] = [(.plain, .plain), (.plain, .rounded), (.glass, .glass)]
            for (index, look) in looks.enumerated() {
                if index > 0 { try s.perform(.activate, on: s.element("next")) }
                try s.settle {
                    try s.held(BarElementContract.barItemLook, on: stack) == look.top
                        && s.held(BottomBarElementContract.bottomBarItemLook, on: stack) == look.foot
                }
                s.expect(try s.held(BarElementContract.barItemLook, on: stack), look.top, "the top's, step \(index)")
                s.expect(try s.held(BottomBarElementContract.bottomBarItemLook, on: stack), look.foot, "the foot's, step \(index)")
            }
        }
    }

    /// A stack with a button on each of its page's two bars, wearing what it says of them at `step`; `next` goes on.
    @MainActor private static func bars(at step: Int, next: @escaping @MainActor () -> Void) -> AnyView {
        let stack = NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            Button("Next", action: next).id("next").pageTitle("Page")
                .toolbar { Button("Save") {} }
                .toolbar(.bottom) { Button("Print") {} }
        } destination: { _ in Text("Pushed") }
        .barItemLook(.plain)
        return switch step {
        case 0: AnyView(stack)
        case 1: AnyView(stack.barItemLook(.rounded, at: .bottom))
        default: AnyView(stack.barItemLook(.rounded, at: .bottom).barItemLook(.glass))
        }
    }
}
