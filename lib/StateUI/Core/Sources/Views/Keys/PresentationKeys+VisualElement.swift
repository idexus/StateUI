// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The keys every view has: its size, its opacity, its transform and its background.
extension PresentationKeys where Target: VisualElement {
    /// The width it asks for.
    public var width: MovingKey<Double> { MovingKey(VisualElementContract.width) }

    /// The height it asks for.
    public var height: MovingKey<Double> { MovingKey(VisualElementContract.height) }

    /// The least width it takes.
    public var minimumWidth: MovingKey<Double> { MovingKey(VisualElementContract.minimumWidth) }

    /// The least height it takes.
    public var minimumHeight: MovingKey<Double> { MovingKey(VisualElementContract.minimumHeight) }

    /// The most width it takes.
    public var maximumWidth: MovingKey<Double> { MovingKey(VisualElementContract.maximumWidth) }

    /// The most height it takes.
    public var maximumHeight: MovingKey<Double> { MovingKey(VisualElementContract.maximumHeight) }

    /// How opaque it is drawn.
    public var opacity: MovingKey<Double> { MovingKey(VisualElementContract.opacity) }

    /// Its turn in its own plane, in degrees.
    public var rotation: MovingKey<Double> { MovingKey(VisualElementContract.rotation) }

    /// Its turn about its horizontal axis, in degrees.
    public var rotationX: MovingKey<Double> { MovingKey(VisualElementContract.rotationX) }

    /// Its turn about its vertical axis, in degrees.
    public var rotationY: MovingKey<Double> { MovingKey(VisualElementContract.rotationY) }

    /// Its scale along both axes.
    public var scale: MovingKey<Double> { MovingKey(VisualElementContract.scale) }

    /// Its scale along the horizontal axis.
    public var scaleX: MovingKey<Double> { MovingKey(VisualElementContract.scaleX) }

    /// Its scale along the vertical axis.
    public var scaleY: MovingKey<Double> { MovingKey(VisualElementContract.scaleY) }

    /// How far it is drawn from its place, horizontally.
    public var translationX: MovingKey<Double> { MovingKey(VisualElementContract.translationX) }

    /// How far it is drawn from its place, vertically.
    public var translationY: MovingKey<Double> { MovingKey(VisualElementContract.translationY) }

    /// Where its transform is anchored across its width.
    public var pivotX: MovingKey<Double> { MovingKey(VisualElementContract.pivotX) }

    /// Where its transform is anchored across its height.
    public var pivotY: MovingKey<Double> { MovingKey(VisualElementContract.pivotY) }

    /// What is drawn behind its content.
    public var background: MovingKey<Material> { MovingKey(BackgroundElementContract.background) }
}

/// The key of a view placed by a layout.
extension PresentationKeys where Target: View {
    /// The room it keeps around itself.
    public var margin: MovingKey<Insets> { MovingKey(ViewContract.margin) }
}
