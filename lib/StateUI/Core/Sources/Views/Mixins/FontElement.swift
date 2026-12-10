// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How the text of a control is set in type - its step of the platform's type
/// ramp, its size, its family, its weight, its slant and its digits.
public protocol FontElement: PropertyContainer {}

extension FontElement {
    /// The font the text is set in: each part `value` says, over what stands - a style's, or what was said before.
    ///
    ///     Text("Inbox").font(.title)
    ///     Text("let total = 3").font(.monospaced.size(13))
    public func font(_ value: Font) -> Modified { modified { value.write(into: &$0) } }

    /// How big the text is, in device units.
    public func fontSize(_ value: Double) -> Modified { setValue(FontElementContract.fontSize, value) }

    /// Which font, by the alias the app registered it under - not the file name.
    public func fontFamily(_ value: String) -> Modified { setValue(FontElementContract.fontFamily, "\(value)") }

    /// Italic or upright, and digits of one width or of their own.
    ///
    ///     Text("Total").fontAttributes(.italic)
    ///     Text("\(seconds) s").fontAttributes(.monospacedDigits)
    public func fontAttributes(_ value: FontAttributes) -> Modified { setValue(FontElementContract.fontAttributes, value) }

    /// How heavy the strokes are - regular, medium, semibold or bold - over the
    /// weight of the text's role.
    ///
    ///     Text("3 unread").fontWeight(.semibold)
    public func fontWeight(_ value: FontWeight) -> Modified { setValue(FontElementContract.fontWeight, value) }

    /// The step of the platform's type ramp the text is set in: the platform's
    /// own size and weight for it, growing with the user's text size. A
    /// `fontSize` or `fontWeight` stands over the role's.
    ///
    ///     Text("Inbox").textRole(.title)
    public func textRole(_ value: TextRole) -> Modified { setValue(FontElementContract.textRole, value) }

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

    /// `fontAttributes` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func fontAttributes(_ state: Binding<FontAttributes>) -> Modified {
        twin(FontElementContract.fontAttributes, by: state)
    }

    /// `fontWeight` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func fontWeight(_ state: Binding<FontWeight>) -> Modified {
        twin(FontElementContract.fontWeight, by: state)
    }

    /// `textRole` from a state, `$x`: the host sets each new value as it
    /// stands, and no view is rebuilt for it.
    public func textRole(_ state: Binding<TextRole>) -> Modified {
        twin(FontElementContract.textRole, by: state)
    }

    /// `isFontAutoScalingEnabled` from a state, `$x`: the host sets each new
    /// value as it stands, and no view is rebuilt for it.
    public func isFontAutoScalingEnabled(_ state: Binding<Bool>) -> Modified {
        twin(FontElementContract.isFontAutoScalingEnabled, by: state)
    }

    /// `fontSize` from a state, `$x`: the host animates the property to each
    /// new value, and no view is rebuilt for it.
    public func fontSize(_ state: Binding<Double>) -> Modified {
        twin(FontElementContract.fontSize, by: state)
    }
}
