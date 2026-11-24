// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The keys of a shape.
extension PresentationKeys where Target: Shape {
    /// What its outline is drawn with.
    public var stroke: MovingKey<Brush> { MovingKey(ShapeContract.stroke) }

    /// How wide its outline is drawn.
    public var lineWidth: MovingKey<Double> { MovingKey(ShapeContract.lineWidth) }
}

/// The key of a shape with an inside.
extension PresentationKeys where Target: FilledShape {
    /// What its inside is drawn with.
    public var fill: MovingKey<Material> { MovingKey(FilledShapeContract.fill) }
}

/// The key of a rectangle.
extension PresentationKeys where Target: RectangleProperties & VisualElement {
    /// How far its corners are rounded.
    public var cornerRadius: MovingKey<CornerRadius> { MovingKey(RectangleContract.cornerRadius) }
}
