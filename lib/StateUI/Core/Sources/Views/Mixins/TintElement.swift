// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A control's accent: the color the platform draws what is chosen, filled
/// or under way in - a switch that is on, the covered part of a slider, a
/// ticked box, the filled part of a bar, a spinner - and the color an image
/// draws an icon of the platform's in, the words' color where none is said;
/// a picture of the application's keeps its own colors.
///
/// A host with no way to tint a control draws the platform's own accent.
public protocol TintElement: PropertyContainer {}

extension TintElement {
    /// The color the control is accented in.
    ///
    ///     Toggle($isOn).tint(.orange)
    ///     Slider($volume).tint(.orange)
    ///     Image(.platform(.star)).tint(.orange)
    public func tint(_ value: Color) -> Modified {
        setValue(TintElementContract.tint, value)
    }
}

extension TintElement where Self: VisualElement {
    /// `tint` from a state, `$x`: the host animates the property to each new
    /// value, and no view is rebuilt for it.
    public func tint(_ state: Binding<Color>) -> Modified {
        twin(TintElementContract.tint, by: state)
    }
}
