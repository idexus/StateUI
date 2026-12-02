// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `DividedElementContract` on a host: each divider takes the room its element gives it, and a thickness bound to a
/// state moves the panel after it as the state changes - on every element wearing the tier.
@_spi(Host) public enum DividedElementFamily: ConformanceFamily {
    public static let name = "DividedElement"

    public static var cases: [ConformanceCase] {
        Specimens.wearing(DividedElementContract.self).map(takesItsRoom)
    }

    /// Two panels side by side in 200 points: the second stands half of each point the divider gains further on.
    @MainActor
    static func takesItsRoom(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).eachDividerTakesTheRoomItIsGiven", proves: [
            VerdictSubject(DividedElementContract.dividerThickness, on: element),
        ], needs: [VerdictSubject(ViewContract.presentationFrameChanged, on: RectangleContract.self)]) { s in
            let thickness = State(wrappedValue: 8.0)
            let frames = Received<[Double]>()
            s.start {
                VStack { Divided.layout(element, thickness: thickness.projectedValue, reporting: frames).width(200).height(160) }
            }
            @MainActor func start() -> Double? { frames.values.last.map(ViewFrameReport.inWindow)?[0] }
            s.settle { start() != nil }
            let before = start() ?? 0
            thickness.wrappedValue = 20
            s.settle { (start() ?? 0) >= before + 6 - 0.5 }
            s.expect((start() ?? 0) - before, 6, "half of the twelve points the divider gained")
        }
    }
}

/// An element of each kind dividing two panels, the second reporting where it stands.
@MainActor
enum Divided {
    /// Two panels of `element`'s kind, `thickness` between them, the second sending its frames to `frames`.
    static func layout(_ element: String, thickness: Binding<Double>, reporting frames: Received<[Double]>) -> AnyView {
        let reporter = { Rectangle().onEvent(ViewContract.presentationFrameChanged) { frames.values.append($0) } }
        switch element {
        case "SplitWorkspace":
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.columns(.group([.one]), .group([.two]))))
            return AnyView(SplitWorkspace(layout.projectedValue) { tab in
                SplitTab(tab.item.rawValue) { tab.item == .two ? AnyView(reporter()) : AnyView(Rectangle()) }
            }
            .dividerThickness(thickness))
        default:
            return AnyView(SplitView(.horizontal) { Rectangle(); reporter() }.dividerThickness(thickness))
        }
    }
}
