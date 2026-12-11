// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The forms a button holding content stands in on a page: a button, and a button with its menu apart, its click
/// its own in both. A host may stand another native control for each, so every case of a control's content runs
/// for each form. A menu's button holds none: a menu's face is its words and its picture.
enum ContentHolder: CaseIterable {
    case button, split

    /// A case's name for the form, after `element` where the family names one.
    func name(_ base: String, of element: String? = nil) -> String {
        let form: String? = switch self {
        case .button: nil
        case .split: "withAMenuApart"
        }
        return [element, form, base].compactMap { $0 }.joined(separator: ".")
    }

    /// The room the form may keep at its far edge beyond a button's own, for the arrow its menu opens by.
    var arrowRoom: Double { self == .button ? 0 : 48 }

    /// What the form's menu needs proved before a case chooses its entry.
    var needs: [VerdictSubject] {
        self == .button ? [] : [VerdictSubject(ClickElementContract.clicked, on: "MenuItem")]
    }

    /// The control known as `id`, saying `text`, `width` wide where one is told, running `action` where its click is
    /// its own, hearing its press by `pressed` and showing `content`; its menu holds one entry, "Entry", known as
    /// "entry", running `entry`. `lettered`, its words wear a look of their own: larger, heavier, spaced apart.
    @MainActor
    func control<Content: Views>(
        _ text: String, id: String, width: Double? = nil, lettered: Bool = false,
        action: @escaping @MainActor () -> Void = {}, pressed: (@MainActor @Sendable () -> Void)? = nil,
        entry: @escaping @MainActor () -> Void = {}, @ViewBuilder content: @escaping () -> Content
    ) -> AnyView {
        switch self {
        case .button:
            Self.dressed(Button(text, action: action) { _ in content() }.id(id), width, lettered, pressed)
        case .split:
            Self.dressed(
                Button(text, action: action) { _ in content() }.menu { Button("Entry", action: entry).id("entry") }
                    .id(id),
                width, lettered, pressed)
        }
    }

    /// The same control showing its words: no content.
    @MainActor
    func words(
        _ text: String, id: String, action: @escaping @MainActor () -> Void = {}, entry: @escaping @MainActor () -> Void = {}
    ) -> AnyView {
        switch self {
        case .button: AnyView(Button(text, action: action).id(id))
        case .split: AnyView(Button(text, action: action).menu { Button("Entry", action: entry).id("entry") }.id(id))
        }
    }

    @MainActor
    private static func dressed<Control: ElementView & PressElement & FontElement & LetterSpacingElement>(
        _ control: Control, _ width: Double?, _ lettered: Bool, _ pressed: (@MainActor @Sendable () -> Void)?
    ) -> AnyView {
        var control = control
        if let width { control = control.width(width) }
        if lettered { control = control.font(.size(22).weight(.bold)).letterSpacing(2) }
        if let pressed { control = control.onPressed(pressed) }
        return AnyView(control)
    }
}
