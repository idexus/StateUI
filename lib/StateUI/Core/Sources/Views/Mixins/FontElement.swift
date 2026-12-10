// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How the text of a control is set in type - its step of the platform's type
/// ramp, its size, its family, its weight, its slant and its digits.
public protocol FontElement: PropertyContainer {}

extension FontElement {
    /// The font the text is set in: each part `value` says, over what stands - a style's, or what was said before.
    /// A size or a weight stands over the role's; a part not said is left as it stands.
    ///
    ///     Text("Inbox").font(.title)
    ///     Text("3 unread").font(.weight(.semibold))
    ///     Text("let total = 3").font(.monospaced.size(13))
    public func font(_ value: Font) -> Modified { modified { value.write(into: &$0) } }

    /// Whether the text grows with the system's text-size setting. On by
    /// default.
    public func isFontAutoScalingEnabled(_ value: Bool) -> Modified { setValue(FontElementContract.isFontAutoScalingEnabled, value) }
}

extension FontElement where Self: VisualElement {
    /// The font's size from a state, `$x`: the host animates the text to each new size, and no view is rebuilt
    /// for it.
    ///
    ///     Text("Total").font(.title).font(size: $size)
    public func font(size state: Binding<Double>) -> Modified {
        twin(FontElementContract.fontSize, by: state)
    }

    /// The font's weight from a state, `$x`: the host sets each new value as it stands, and no view is rebuilt
    /// for it.
    public func font(weight state: Binding<FontWeight>) -> Modified {
        twin(FontElementContract.fontWeight, by: state)
    }

    /// The font's step of the platform's type ramp from a state, `$x`: the host sets each new value as it stands,
    /// and no view is rebuilt for it.
    public func font(role state: Binding<TextRole>) -> Modified {
        twin(FontElementContract.textRole, by: state)
    }

    /// The font's slant and digits from a state, `$x`: the host sets each new value as it stands, and no view is
    /// rebuilt for it.
    public func font(attributes state: Binding<FontAttributes>) -> Modified {
        twin(FontElementContract.fontAttributes, by: state)
    }

    /// `isFontAutoScalingEnabled` from a state, `$x`: the host sets each new
    /// value as it stands, and no view is rebuilt for it.
    public func isFontAutoScalingEnabled(_ state: Binding<Bool>) -> Modified {
        twin(FontElementContract.isFontAutoScalingEnabled, by: state)
    }
}
