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
    /// The room a divider takes for its look on the current device.
    @MainActor @_spi(Host) public static func defaultThickness(style: SplitDividerStyle?) -> Double {
        style == .dots ? 4 * lookScale : SplitViewContract.defaultDividerThickness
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

    /// The room a divider takes at its written thickness or its look's default.
    @MainActor @_spi(Host) public static func thickness(written: Double?, style: MemberValue?) -> Double {
        written ?? defaultThickness(style: style.flatMap(SplitDividerStyle.init(memberValue:)))
    }
}
