// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What divides its room into panels the user resizes: the room each divider takes between neighboring panels.
public enum DividedElementContract: Tier {
    /// The tier's name.
    public static let name = "DividedElement"

    /// The room each divider takes between neighboring panels, in logical units; the element's own default unless set.
    public static let dividerThickness = ElementProperty<Self, Double>("dividerThickness", layer: .stateUI, moves: .spacing)

    /// The standard look drawn inside each divider where the element gives no drawing of its own; the platform's line
    /// unless set.
    public static let dividerStyle = ElementProperty<Self, SplitDividerStyle>("dividerStyle", layer: .stateUI)

    /// The tier's own members.
    public static let members: [any ContractMember] = [dividerThickness, dividerStyle]
}

extension DividedElementContract {
    /// The room each divider of an element of `type` takes where none is written: a workspace's the room the platform
    /// leaves around a floating panel where the host states one, else the dots' own 4 (6 on a phone or a tablet), else
    /// a workspace's 8 and a split view's 6 - one answer the differ and every host read alike.
    /// Design: docs/design/host/workspace.md#measuring-the-tree
    @MainActor @_spi(Host) public static func defaultThickness(of type: NodeType, style: SplitDividerStyle?) -> Double {
        if type == SplitWorkspaceContract.nodeType, let inset = HostBoundary.panelInset { return inset }
        if style == .dots { return 4 * lookScale }
        return type == SplitWorkspaceContract.nodeType
            ? SplitWorkspaceContract.defaultDividerThickness : SplitViewContract.defaultDividerThickness
    }

    /// How large the dots and the capsule stand against a desktop's: half as large again on a phone or a tablet,
    /// where a finger adjusts the divider - each mark, the room between the dots and their divider's room alike.
    /// Design: docs/design/host/layout.md#the-standard-looks
    @MainActor static var lookScale: Double {
        switch StandardEnvironment.device.info.formFactor {
        case .phone, .tablet: 1.5
        default: 1
        }
    }

    /// The room `element`'s dividers take: its own, else the default for its kind and look.
    @MainActor @_spi(Host) public static func thickness(written: Double?, of type: NodeType, style: MemberValue?) -> Double {
        written ?? defaultThickness(of: type, style: style.flatMap(SplitDividerStyle.init(memberValue:)))
    }
}
