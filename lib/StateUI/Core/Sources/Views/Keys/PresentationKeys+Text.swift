// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The key of a view that sets its text in a font.
extension PresentationKeys where Target: FontElement & VisualElement {
    /// The size of its text.
    public var fontSize: MovingKey<Double> { MovingKey(FontElementContract.fontSize) }
}

/// The key of a view that sets the height of its lines.
extension PresentationKeys where Target: LineHeightElement & VisualElement {
    /// The height of a line of its text.
    public var lineHeight: MovingKey<Double> { MovingKey(LineHeightElementContract.lineHeight) }
}

/// The key of a view that spaces its letters.
extension PresentationKeys where Target: TrackingElement & VisualElement {
    /// The room between its letters.
    public var tracking: MovingKey<Double> { MovingKey(TrackingElementContract.tracking) }
}

/// The key of a view that colors its text.
extension PresentationKeys where Target: TextColorElement & VisualElement {
    /// The color of its text.
    public var textColor: MovingKey<Color> { MovingKey(TextColorElementContract.textColor) }
}

/// The key of a view with a tint.
extension PresentationKeys where Target: TintElement & VisualElement {
    /// The color it marks what it holds with.
    public var tint: MovingKey<Color> { MovingKey(TintElementContract.tint) }
}

/// The key of a view the user types in.
extension PresentationKeys where Target: TextInput {
    /// The color of the words shown while it is empty.
    public var placeholderColor: MovingKey<Color> { MovingKey(TextInputContract.placeholderColor) }
}
