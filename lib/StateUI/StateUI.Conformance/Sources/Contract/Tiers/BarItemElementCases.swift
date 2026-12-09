// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The cases every item on a bar is held to where its host draws the bar itself - a button, a setting, a group: it
/// stands on the background the tree gives it, takes the values of the style it names, and follows the pointer over
/// it. The families of the tiers it wears take up the cases proving their members.
enum BarItemElementCases {
    /// The items: every element `BarItemElement` describes.
    static let items: [String] = [ToolbarButtonContract.nodeType, ToolbarToggleContract.nodeType,
        ToolbarGroupContract.nodeType].map { $0.name }

    /// What wears a bar item's look: the items, and words on the bar nobody chooses.
    static let looked: [String] = items + [ToolbarLabelContract.nodeType.name]

    /// Every case written for the look, each made for everything wearing it.
    @MainActor static var written: [ConformanceCase] {
        looked.flatMap { element in
            [
                MemberCases.holds(BackgroundElementContract.background, on: element, .color(.steelBlue), then: .color(.firebrick)),
                styled(element),
            ]
        }
    }

    /// An item naming a style takes the background the style gives it.
    @MainActor
    static func styled(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).takesTheValuesOfTheStyleItNames", proves: [
            VerdictSubject(StyledElementContract.style, on: element),
        ], needs: [VerdictSubject(BackgroundElementContract.background, on: element)]) { s in
            s.start {
                Specimens.page(element, [Write(StyledElementContract.style, Name(Styled.key(element)))], beside: [WearsStyledSheet()])
            }
            let item = try s.element("specimen")

            try s.settle { try s.held(BackgroundElementContract.background, on: item) == .color(.steelBlue) }
            s.expect(try s.held(BackgroundElementContract.background, on: item), .color(.steelBlue), "the style's background")
        }
    }

    /// The pointer coming over an item shows its hovered values, and leaving gives its own back.
    @MainActor
    static func pointed(_ element: String) -> ConformanceCase {
        ConformanceCase("\(element).followsThePointerOverIt", proves: [
            VerdictSubject(HoverElementContract.pointerEntered, on: element),
            VerdictSubject(HoverElementContract.pointerExited, on: element),
        ], needs: [VerdictSubject(BackgroundElementContract.background, on: element)]) { s in
            s.start { BarItemStates.page(element, .hovered) }
            let item = try s.element("specimen")
            let background = { try s.held(BackgroundElementContract.background, on: item) }
            try s.settle { try background() == .color(.steelBlue) }

            try s.perform(.hover(at: Point(x: 8, y: 8)), on: item)
            try s.settle { try background() == .color(.firebrick) }
            s.expect(try background(), .color(.firebrick), "its hovered background")

            try s.perform(.leave, on: item)
            try s.settle { try background() == .color(.steelBlue) }
            s.expect(try background(), .color(.steelBlue), "its own again")
        }
    }
}

/// An item on a bar - by its node type's name - on a background of steel blue, firebrick in `state`, found as
/// "specimen" on its page's bar.
@MainActor
enum BarItemStates {
    /// The state an item shows firebrick in.
    enum Lit { case hovered, pressed }

    static func page(_ element: String, _ state: Lit) -> AnyView {
        AnyView(NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            switch element {
            case "ToolbarToggle":
                DeclaringPage(toggles: { [lit(Toggle("Ruler", isOn: false), state).id("specimen")] })
            case "ToolbarGroup":
                DeclaringPage(groups: { [lit(ToolbarGroup { ToolbarButton("Add"); ToolbarButton("Edit") }, state).id("specimen")] })
            default:
                DeclaringPage { [lit(Button("Save") {}, state).id("specimen")] }
            }
        } destination: { _ in Text("Pushed") })
    }

    private static func lit(_ button: Button, _ state: Lit) -> ToolbarButton {
        ToolbarButton(projecting: button.background(.steelBlue)
            .controlState(state == .pressed ? .pressed : .hovered) { $0.background(.firebrick) })
    }

    private static func lit(_ toggle: Toggle, _ state: Lit) -> ToolbarToggle {
        ToolbarToggle(projecting: toggle.background(.steelBlue)
            .controlState(state == .pressed ? .pressed : .hovered) { $0.background(.firebrick) })
    }

    private static func lit(_ item: ToolbarGroup, _ state: Lit) -> ToolbarGroup {
        item.background(.steelBlue).controlState(.hovered) { $0.background(.firebrick) }
    }
}
