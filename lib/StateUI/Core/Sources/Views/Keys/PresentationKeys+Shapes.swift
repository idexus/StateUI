// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The keys of a shape.
extension PresentationKeys where Target: Shape {
    /// What its outline is drawn with.
    public var stroke: SampleKey<Brush> { SampleKey(ShapeContract.stroke) }

    /// How wide its outline is drawn.
    public var lineWidth: SampleKey<Double> { SampleKey(ShapeContract.lineWidth) }
}

/// The key of a shape with an inside.
extension PresentationKeys where Target: FilledShape {
    /// What its inside is drawn with.
    public var fill: SampleKey<Material> { SampleKey(FilledShapeContract.fill) }
}

/// The key of a rectangle.
extension PresentationKeys where Target: RectangleProperties & VisualElement {
    /// How far its corners are rounded.
    public var cornerRadius: SampleKey<CornerRadius> { SampleKey(RectangleContract.cornerRadius) }
}
