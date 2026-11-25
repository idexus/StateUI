// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The key of a control over a range: where it stands, on its way too where
/// the state it shows travels.
extension PresentationKeys where Target: RangeElement & VisualElement {
    /// Where it stands between its ends.
    public var value: MovingKey<Double> { MovingKey(RangeElementContract.value) }
}

/// The key of a scroller: how far it is scrolled - within its reach, where
/// the state bound to it with `.scrollOffset($offset)` was sent past it.
extension PresentationKeys where Target: ScrollViewProperties & VisualElement {
    /// How far its content is scrolled.
    public var scrollOffset: MovingKey<Point> { MovingKey(ScrollViewContract.scrollOffset) }
}

/// The key of a layout placed by parameters: the parameters themselves, in
/// their own type, as the layout shows them.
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
