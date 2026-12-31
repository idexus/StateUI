// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The key of a view that sets its text in a font.
extension SampleKeys where Target: FontElement & VisualElement {
    /// The size of its text.
    public var fontSize: SampleKey<Double> { SampleKey(FontElementContract.fontSize) }
}

/// The key of a view that sets the height of its lines.
extension SampleKeys where Target: LineHeightElement & VisualElement {
    /// The height of a line of its text.
    public var lineHeight: SampleKey<Double> { SampleKey(LineHeightElementContract.lineHeight) }
}

/// The key of a view that spaces its letters.
extension SampleKeys where Target: LetterSpacingElement & VisualElement {
    /// The room between its letters.
    public var letterSpacing: SampleKey<Double> { SampleKey(LetterSpacingElementContract.letterSpacing) }
}

/// The key of a view that colors its text.
extension SampleKeys where Target: TextColorElement & VisualElement {
    /// The color of its text.
    public var textColor: SampleKey<Color> { SampleKey(TextColorElementContract.textColor) }
}

/// The key of a view with a tint.
extension SampleKeys where Target: TintElement & VisualElement {
    /// The color it marks what it holds with.
    public var tint: SampleKey<Color> { SampleKey(TintElementContract.tint) }
}

/// The key of a view the user types in.
extension SampleKeys where Target: TextInput {
    /// The color of the words shown while it is empty.
    public var placeholderColor: SampleKey<Color> { SampleKey(TextInputContract.placeholderColor) }
}
