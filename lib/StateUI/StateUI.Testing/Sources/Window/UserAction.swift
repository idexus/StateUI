// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a user does to a view - a click, a toggle, words typed - which a test's window does as the user does.
///
/// A test makes an act by its name and hands it to `perform(_:)` or `send(_:)`:
///
///     try await field.perform(.type("Ada"))
///     try await button.perform(.activate)
///
/// Two acts are equal where they do the same; an act is never taken apart, so the acts a window offers grow with
/// no test changed.
public struct UserAction: Equatable, Sendable, CustomStringConvertible {
    /// Each act the window offers: the library's own closed list, which its switches go through whole.
    enum Kind: Equatable, Sendable {
        case activate
        case tap(count: Int)
        case toggle
        case type(String)
        case selectText(TextSelection)
        case submit
        case focus
        case slide(to: Double)
        case step(up: Bool)
        case choose(String)
        case pickDate(CalendarDate)
        case pickTime(ClockTime)
        case pickColor(Color)
        case performAccessibilityAction(String)
        case adjust(AccessibilityAdjustment)
        case pressDown(at: Point)
        case drag(to: Point)
        case lift
        case cancelPress
    }

    /// Which act this is.
    let kind: Kind

    /// Clicks a button, link or list item, or chooses a menu entry.
    public static let activate = UserAction(kind: .activate)

    /// A quick run of taps on the view.
    public static func tap(count: Int) -> UserAction { UserAction(kind: .tap(count: count)) }

    /// A switch's or a check box's turn.
    public static let toggle = UserAction(kind: .toggle)

    /// A field's words, as typing leaves them.
    public static func type(_ words: String) -> UserAction { UserAction(kind: .type(words)) }

    /// A part of a field's text selected - the caret put, where the selection holds no character - as the
    /// keyboard or the pointer selects it.
    public static func selectText(_ selection: TextSelection) -> UserAction {
        UserAction(kind: .selectText(selection))
    }

    /// Enter pressed in a field.
    public static let submit = UserAction(kind: .submit)

    /// The keyboard moved to the view.
    public static let focus = UserAction(kind: .focus)

    /// A slider's thumb moved to a value.
    public static func slide(to value: Double) -> UserAction { UserAction(kind: .slide(to: value)) }

    /// A stepper's button, up or down: one step, which a stepper at the end of its range does not take.
    public static func step(up: Bool) -> UserAction { UserAction(kind: .step(up: up)) }

    /// A picker's choice, by the words its user sees.
    public static func choose(_ words: String) -> UserAction { UserAction(kind: .choose(words)) }

    /// A day picked from a date picker's calendar.
    public static func pickDate(_ day: CalendarDate) -> UserAction { UserAction(kind: .pickDate(day)) }

    /// A time of day picked from a time picker's clock.
    public static func pickTime(_ time: ClockTime) -> UserAction { UserAction(kind: .pickTime(time)) }

    /// A color picked in a color picker's panel.
    public static func pickColor(_ color: Color) -> UserAction { UserAction(kind: .pickColor(color)) }

    /// One of the view's actions performed, by its words, as a screen reader performs it.
    public static func performAccessibilityAction(_ name: String) -> UserAction {
        UserAction(kind: .performAccessibilityAction(name))
    }

    /// The view stepped up or down as a screen reader steps it.
    public static func adjust(_ step: AccessibilityAdjustment) -> UserAction { UserAction(kind: .adjust(step)) }

    /// A press going down on the view, at a point of the view as its layout placed it: a transform moving the view
    /// moves no point. It stays down until `lift` or `cancelPress`.
    public static func pressDown(at point: Point) -> UserAction { UserAction(kind: .pressDown(at: point)) }

    /// The press under way moved to a point: past where it went down it is a drag, at the speed the window's clock
    /// gives its moves.
    public static func drag(to point: Point) -> UserAction { UserAction(kind: .drag(to: point)) }

    /// The press under way let go where it stands: a drag's end, or - never moved - a tap or a click.
    public static let lift = UserAction(kind: .lift)

    /// The press under way taken away, as a call arriving takes it: what it began ends as cancelled.
    public static let cancelPress = UserAction(kind: .cancelPress)

    /// The act's name, as a failure says what cannot be done.
    public var description: String {
        switch kind {
        case .activate: "activate"
        case .tap: "tap"
        case .toggle: "toggle"
        case .type: "type"
        case .selectText: "selectText"
        case .submit: "submit"
        case .focus: "focus"
        case .slide: "slide"
        case .step: "step"
        case .choose: "choose"
        case .pickDate: "pickDate"
        case .pickTime: "pickTime"
        case .pickColor: "pickColor"
        case .performAccessibilityAction: "performAccessibilityAction"
        case .adjust: "adjust"
        case .pressDown: "pressDown"
        case .drag: "drag"
        case .lift: "lift"
        case .cancelPress: "cancelPress"
        }
    }

    /// The act as a driver does it to `element`: a choice at the one place among the picker's options that says its
    /// words, a lift where the press last stood, `pressedAt`.
    /// - Throws: `DriverCannot` where the picker offers no choice of those words, or two.
    /// Design: docs/design/host/testing.md#the-acts-a-window-offers
    @MainActor func driven(on element: MountedElement, pressedAt: Point?) throws -> StateUIHost.DriverAction {
        switch kind {
        case .activate: return .activate
        case .tap(let count): return .tap(count: count)
        case .toggle: return .toggle
        case .type(let words): return .type(words)
        case .selectText(let selection): return .selectText(selection)
        case .submit: return .submit
        case .focus: return .focus
        case .slide(let value): return .slide(to: value)
        case .step(let up): return .step(up: up)
        case .choose(let words):
            let offered = element.value(ChoiceElementContract.options.token)?.strings ?? []
            let places = offered.indices.filter { offered[$0] == words }
            guard places.count == 1 else {
                throw DriverCannot(
                    "choose \"\(words)\" on \(element.type.name)",
                    because: places.isEmpty ? "it offers no such choice" : "it offers \(places.count) of them")
            }
            return .choose(places[0])
        case .pickDate(let day): return .pickDate(day)
        case .pickTime(let time): return .pickTime(time)
        case .pickColor(let color): return .pickColor(color)
        case .performAccessibilityAction(let name): return .performAccessibilityAction(name)
        case .adjust(let step): return .adjust(step)
        case .pressDown(let point): return .pressDown(at: point)
        case .drag(let point): return .drag(to: point)
        case .lift: return .lift(at: pressedAt ?? Point(x: 0, y: 0))
        case .cancelPress: return .cancelPress
        }
    }
}
