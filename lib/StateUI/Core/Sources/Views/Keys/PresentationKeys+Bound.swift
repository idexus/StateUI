// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The key of a control over a range: where it stands. A control showing a
/// state moves with that state, and every view showing it goes along.
extension PresentationKeys where Target: RangeElement & VisualElement {
    /// Where it stands between its ends.
    public var value: MovingKey<Double> { MovingKey(RangeElementContract.value) }
}

/// The key of a scroller: how far it is scrolled, which moves through the
/// state bound to it with `.scrollOffset($offset)` and through nothing else.
extension PresentationKeys where Target: ScrollViewProperties & VisualElement {
    /// How far its content is scrolled.
    public var scrollOffset: MovingKey<Point> { MovingKey(ScrollViewContract.scrollOffset) }
}

/// The key of a layout placed by parameters: the parameters themselves, in
/// their own type, moved as the state the layout was given.
extension PresentationKeys where Target: ParameterLayout & VisualElement {
    /// The parameters the layout places its views by.
    public var parameters: MovingKey<Target.Parameters> {
        MovingKey(MotionLayoutContract.parameters) { parameters in
            Target.Parameters.axes.map { parameters[keyPath: $0] }
        } shown: { numbers in
            let axes = Target.Parameters.axes
            guard numbers.count == axes.count else { return nil }

            var parameters = Target.Parameters()
            for (axis, number) in zip(axes, numbers) { parameters[keyPath: axis] = number }
            return parameters
        }
    }
}
