// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `PaddingElementContract` on a host: what an element holds stands its padding in from its edges - a layout's
/// children, a control's words - and the padding the tree changes it to, on every element wearing the tier.
@_spi(Host) public enum PaddingElementFamily: ConformanceFamily {
    public static let name = "PaddingElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(PaddingElementContract.self).flatMap { element in
            (holdsChildren(element) ? [keepsItsChildIn(element)] : [])
                + [MemberCases.holds(PaddingElementContract.padding, on: element, Insets(4), then: Insets(start: 8, top: 2, end: 8, bottom: 2),
                                 with: Words.on(element))]
        }
    }

    /// Whether `element` is a layout, whose padding its children's frames show.
    static func holdsChildren(_ element: String) -> Bool {
        ["Grid", "SplitView", "Stack", "ZStack", "ScrollView"].contains(element)
    }

    /// A layout's child stands its padding in from the layout's corner, and the padding the tree changes it to.
    @MainActor
    static func keepsItsChildIn(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).keepsItsChildItsPaddingIn", proves: [
            VerdictSubject(PaddingElementContract.padding, on: element),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let wide = State(wrappedValue: false)
            let frames = Received<[Double]>()
            s.start {
                VStack {
                    Padded.layout(element, padding: wide.wrappedValue ? Insets(start: 20, top: 12, end: 0, bottom: 0) : Insets(start: 10, top: 6, end: 0, bottom: 0)) {
                        Rectangle()
                            .fill(.red)
                            .width(20)
                            .height(20)
                            .horizontalAlignment(.start)
                            .verticalAlignment(.start)
                            .onEvent(ViewContract.layoutFrameChanged) { frames.values.append($0) }
                    }
                    Button("Wider").onClicked { wide.wrappedValue = true }.id("change")
                }
                .horizontalAlignment(.start)
                .verticalAlignment(.start)
            }

            s.settle { frames.values.last.map(ViewFrameReport.place)?.prefix(2) == [10, 6] }
            s.expect(frames.values.last.map(ViewFrameReport.place).map { Array($0.prefix(2)) }, [10, 6])
            try s.perform(.activate, on: s.element("change"))
            s.settle { frames.values.last.map(ViewFrameReport.place)?.prefix(2) == [20, 12] }
            s.expect(frames.values.last.map(ViewFrameReport.place).map { Array($0.prefix(2)) }, [20, 12])
        }
    }
}

/// A layout of each kind holding a view within its padding.
@MainActor
enum Padded {
    /// A layout of `element`'s kind holding `content`, `padding` in.
    static func layout(_ element: String, padding: Insets, _ content: () -> any View) -> AnyView {
        let held = AnyView(content())
        let dressing = Dressing([Write(PaddingElementContract.padding, padding)], id: "layout")
        let layout: any View = switch element {
        case "Grid": dressing.dress(Grid { held })
        case "SplitView": dressing.dress(SplitView(.horizontal) { held })
        case "Stack": dressing.dress(HStack { held })
        case "ZStack": dressing.dress(ZStack { held })
        case "ScrollView": dressing.dress(ScrollView { held }.height(100))
        default: dressing.dress(VStack { held })
        }
        return AnyView(layout)
    }
}
