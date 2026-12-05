// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One state a control can be in, for the control type `Target`: after the
/// dot are the states that control enters, so `Style<Switch>().controlState(.on)`
/// compiles and `Style<Button>().controlState(.on)` does not.
public struct ControlState<Target>: Equatable, Sendable {
    /// The state's name.
    public var name: String { key.name }

    /// The name and the number the state is worked by (`InternedName`).
    let key: InternedName

    /// A state by its key - only the states offered below, each of which
    /// StateUI enters.
    init(_ key: InternedName) {
        self.key = key
    }
}

/// The states StateUI enters, each made once: a state is worked by its number.
enum ControlStateName {
    static let normal = InternedName("Normal")
    static let disabled = InternedName("Disabled")
    static let hovered = InternedName("Hovered")
    static let focused = InternedName("Focused")
    static let pressed = InternedName("Pressed")
    static let dragging = InternedName("Dragging")
    static let on = InternedName("On")
    static let off = InternedName("Off")
}

/// The states every view has.
extension ControlState where Target: VisualElement {
    /// The ordinary state - what a control is in when none of its other states
    /// holds, written or not.
    public static var normal: Self { Self(ControlStateName.normal) }

    /// While `isEnabled` is false.
    public static var disabled: Self { Self(ControlStateName.disabled) }

    /// While a pointer hovers over the control - a mouse, a trackpad's, or a pen held above the screen. A touch
    /// alone never hovers.
    public static var hovered: Self { Self(ControlStateName.hovered) }

    /// While the view is held down: a button by a finger, a pointer or a key, and any view that hears taps while the
    /// press stands over it - out as it leaves, lit again as it comes back.
    public static var pressed: Self { Self(ControlStateName.pressed) }
}

/// A view the hand takes by its own drag, `.interaction(.drag(…))`.
extension ControlState where Target: View {
    /// While the hand holds the view by its drag: from the moment the drag takes it - after the long press, where
    /// it begins so - until it is lifted, taken away or thrown, or the drag leaves the view.
    public static var dragging: Self { Self(ControlStateName.dragging) }
}

/// The states every item on a bar has - a button, a setting, a group of them.
extension ControlState where Target: BarItemElement {
    /// The ordinary state - what an item is in when none of its other states holds, written or not.
    public static var normal: Self { Self(ControlStateName.normal) }

    /// While `isEnabled` is false.
    public static var disabled: Self { Self(ControlStateName.disabled) }

    /// While a pointer hovers over the item - over a group, over any of its buttons: a mouse, a trackpad's, or a pen
    /// held above the screen. A touch alone never hovers.
    public static var hovered: Self { Self(ControlStateName.hovered) }
}

/// A button on a bar is pressed.
extension ControlState where Target: BarButtonElement {
    /// While the button is held down, by a finger, a pointer or a key.
    public static var pressed: Self { Self(ControlStateName.pressed) }
}

/// A setting on a bar says which way it is.
extension ControlState where Target == ToolbarToggle {
    /// While `isOn` is true.
    public static var on: Self { Self(ControlStateName.on) }

    /// While `isOn` is false.
    public static var off: Self { Self(ControlStateName.off) }
}

/// The state of a control taking the focus.
extension ControlState where Target: FocusElement {
    /// While the control has the keyboard focus, or what stands in it does.
    public static var focused: Self { Self(ControlStateName.focused) }
}

/// A toggle says which way it is, in every form.
extension ControlState where Target == Toggle {
    /// While `isOn` is true.
    public static var on: Self { Self(ControlStateName.on) }

    /// While `isOn` is false.
    public static var off: Self { Self(ControlStateName.off) }
}

/// A Switch says which way it is.
extension ControlState where Target == Switch {
    /// While `isOn` is true.
    public static var on: Self { Self(ControlStateName.on) }

    /// While `isOn` is false.
    public static var off: Self { Self(ControlStateName.off) }
}

/// A CheckBox says which way it is - the Switch's words for it.
extension ControlState where Target == CheckBox {
    /// While `isOn` is true.
    public static var on: Self { Self(ControlStateName.on) }

    /// While `isOn` is false.
    public static var off: Self { Self(ControlStateName.off) }
}
