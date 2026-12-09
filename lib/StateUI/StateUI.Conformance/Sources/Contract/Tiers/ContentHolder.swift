// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The forms a control holding content stands in on a page: a button, a menu's button - its click opening the menu -
/// and a button with a click of its own and its menu apart. A host may stand another native control for each, so
/// every case of a control's content runs for each form.
enum ContentHolder: CaseIterable {
    case button, menu, split

    /// A case's name for the form, after `element` where the family names one.
    func name(_ base: String, of element: String? = nil) -> String {
        let form: String? = switch self {
        case .button: nil
        case .menu: "openingAMenu"
        case .split: "withAMenuApart"
        }
        return [element, form, base].compactMap { $0 }.joined(separator: ".")
    }

    /// Whether the control's click is its own action: a menu's button's opens its menu.
    var clicks: Bool { self != .menu }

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
            Self.dressed(Button(text, action: action).id(id), width, lettered, pressed, content)
        case .menu:
            Self.dressed(
                Menu(text) { Button("Entry", action: entry).id("entry") }.id(id), width, lettered, pressed, content)
        case .split:
            Self.dressed(
                Button(text, action: action).menu { Button("Entry", action: entry).id("entry") }.id(id), width,
                lettered, pressed, content)
        }
    }

    /// The same control showing its words: no content.
    @MainActor
    func words(
        _ text: String, id: String, action: @escaping @MainActor () -> Void = {}, entry: @escaping @MainActor () -> Void = {}
    ) -> AnyView {
        switch self {
        case .button: AnyView(Button(text, action: action).id(id))
        case .menu: AnyView(Menu(text) { Button("Entry", action: entry).id("entry") }.id(id))
        case .split: AnyView(Button(text, action: action).menu { Button("Entry", action: entry).id("entry") }.id(id))
        }
    }

    @MainActor
    private static func dressed<
        Control: ElementView & ControlContentElement & PressElement & FontElement & LetterSpacingElement, Content: Views
    >(
        _ control: Control, _ width: Double?, _ lettered: Bool, _ pressed: (@MainActor @Sendable () -> Void)?,
        _ content: @escaping () -> Content
    ) -> AnyView {
        var control = control.content(content)
        if let width { control = control.width(width) }
        if lettered { control = control.fontSize(22).fontWeight(.bold).letterSpacing(2) }
        if let pressed { control = control.onPressed(pressed) }
        return AnyView(control)
    }
}
