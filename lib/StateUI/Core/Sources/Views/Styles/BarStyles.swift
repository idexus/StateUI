// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The look of a bar's elements: written for the kind of view an author places there, by a key naming its role on a
// bar, and resolved for the edge its bar stands at.
// Design: docs/design/views/styles.md#a-bars-look

extension StyleKey where Target == Button {
    /// The look of every action on a bar - a button, a menu, a link or a picker standing there - at either edge. A
    /// page's buttons wear it only where they ask for it by this key.
    ///
    ///     Style<Button>(.toolbarButton).font(.weight(.semibold))
    public static var toolbarButton: Self { Self(BarRole.action.name) }

    /// The look of the actions on the bar at `edge`, standing over `.toolbarButton` member by member.
    ///
    ///     Style<Button>(.toolbarButton(.bottom)).font(.weight(.regular))
    public static func toolbarButton(_ edge: ToolbarEdge) -> Self { Self(BarRole.action.name(at: edge)) }
}

extension StyleKey where Target == Toggle {
    /// The look of every setting on a bar - a toggle standing there - at either edge. A page's toggles wear it only
    /// where they ask for it by this key.
    ///
    ///     Style<Toggle>(.toolbarToggle).font(.weight(.semibold))
    public static var toolbarToggle: Self { Self(BarRole.setting.name) }

    /// The look of the settings on the bar at `edge`, standing over `.toolbarToggle` member by member.
    public static func toolbarToggle(_ edge: ToolbarEdge) -> Self { Self(BarRole.setting.name(at: edge)) }
}

extension StyleKey where Target == Text {
    /// Styles plain text on either toolbar. A page's own text keeps its regular style.
    public static var toolbarText: Self { Self(BarRole.text.name) }

    /// Overrides the toolbar text style at the given edge, property by property.
    public static func toolbarText(_ edge: ToolbarEdge) -> Self { Self(BarRole.text.name(at: edge)) }
}

extension StyleKey where Target == Label {
    /// Styles labels with an icon on either toolbar.
    public static var toolbarLabel: Self { Self(BarRole.label.name) }

    /// Overrides the toolbar label style at the given edge, property by property.
    public static func toolbarLabel(_ edge: ToolbarEdge) -> Self { Self(BarRole.label.name(at: edge)) }
}

extension StyleKey where Target == ToolbarGroup {
    /// The look of every group of a bar's actions at either edge - an action standing alone stands in a group of
    /// its own.
    ///
    ///     Style<ToolbarGroup>(.toolbarGroup).background(.white).padding(3)
    public static var toolbarGroup: Self { Self(BarRole.group.name) }

    /// The look of the groups on the bar at `edge`, standing over `.toolbarGroup` member by member.
    public static func toolbarGroup(_ edge: ToolbarEdge) -> Self { Self(BarRole.group.name(at: edge)) }
}

/// Where a bar's element stands: the kind of view its author wrote, whose keyed styles it asks for, and its bar's
/// edge, which `.toolbar` writes on every group and item.
struct BarStanding: Equatable {
    var author: NodeType
    var edge = ToolbarEdge.top
}

/// A role a bar's element plays - an action, a group - with the kind of view whose styles dress it there, and what of
/// a style it wears.
struct BarRole {
    /// The bar's element playing it, and the kind of view its look is written for.
    let element: NodeType
    let target: NodeType

    /// The role's key's name, at either edge.
    let name: String

    /// The members the element wears, and the states it is in; nil for every state.
    let worn: Set<InternedName>
    let states: Set<InternedName>?

    /// The name of the role's key at `edge`.
    func name(at edge: ToolbarEdge) -> String {
        "\(name).\(edge == .top ? "top" : "bottom")"
    }

    /// `style` as the element wears it: its members and states the element has, the rest left out.
    func dressing(_ style: AnyStyle) -> AnyStyle {
        var dressed = style
        dressed.properties = style.properties.filter { worn.contains($0.key.key) }
        dressed.states = style.states.compactMap { state in
            guard states?.contains(state.key) ?? true else { return nil }
            var kept = state
            kept.setters = state.setters.filter { worn.contains($0.key.key) }
            return kept
        }
        return dressed
    }

    static let action = BarRole(
        element: ToolbarButtonContract.nodeType, target: ButtonContract.nodeType, name: "toolbarButton",
        worn: ProjectionRules.worn(by: ToolbarButtonContract.self), states: actionStates)
    static let setting = BarRole(
        element: ToolbarToggleContract.nodeType, target: ToggleContract.nodeType, name: "toolbarToggle",
        worn: ProjectionRules.worn(by: ToolbarToggleContract.self), states: settingStates)
    static let group = BarRole(
        element: ToolbarGroupContract.nodeType, target: ToolbarGroupContract.nodeType, name: "toolbarGroup",
        worn: ProjectionRules.worn(by: ToolbarGroupContract.self), states: nil)

    static let text = BarRole(
        element: ToolbarLabelContract.nodeType, target: TextContract.nodeType, name: "toolbarText",
        worn: ProjectionRules.worn(by: ToolbarLabelContract.self), states: [])
    static let label = BarRole(
        element: ToolbarLabelContract.nodeType, target: ToolbarLabelContract.nodeType, name: "toolbarLabel",
        worn: ProjectionRules.worn(by: ToolbarLabelContract.self), states: [])

    /// Every role.
    static let all = [action, setting, group, text, label]

    /// The states a bar's action is in, as `ControlState<Button>` names them.
    static let actionStates: Set<InternedName> = [
        ControlStateName.normal, ControlStateName.disabled, ControlStateName.hovered, ControlStateName.pressed,
    ]

    /// The states a bar's setting is in: an action's, and which way it is.
    static let settingStates = actionStates.union([ControlStateName.on, ControlStateName.off])

    /// What is said of a group's style written with no key: a group stands on a bar alone, so its look is its role's.
    static let groupWithNoRole = "A ToolbarGroup's look is its role's on a bar, Style<ToolbarGroup>(.toolbarGroup): "
        + "a style written with no key dresses no group"

    /// The role `element` plays; nil for an element that takes its look by its own type.
    static func of(_ element: NodeType, author: NodeType? = nil) -> BarRole? {
        if element == ToolbarLabelContract.nodeType {
            return author == label.target ? label : text
        }
        return all.first { $0.element == element }
    }
}
