// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The keys every view has: its size, its opacity, its transform and its background.
extension SampleKeys where Target: VisualElement {
    /// The width it asks for.
    public var width: SampleKey<Double> { SampleKey(VisualElementContract.width) }

    /// The height it asks for.
    public var height: SampleKey<Double> { SampleKey(VisualElementContract.height) }

    /// The least width it takes.
    public var minimumWidth: SampleKey<Double> { SampleKey(VisualElementContract.minimumWidth) }

    /// The least height it takes.
    public var minimumHeight: SampleKey<Double> { SampleKey(VisualElementContract.minimumHeight) }

    /// The most width it takes.
    public var maximumWidth: SampleKey<Double> { SampleKey(VisualElementContract.maximumWidth) }

    /// The most height it takes.
    public var maximumHeight: SampleKey<Double> { SampleKey(VisualElementContract.maximumHeight) }

    /// How opaque it is drawn.
    public var opacity: SampleKey<Double> { SampleKey(VisualElementContract.opacity) }

    /// Its turn in its own plane, in degrees.
    public var rotation: SampleKey<Double> { SampleKey(VisualElementContract.rotation) }

    /// Its turn about its horizontal axis, in degrees.
    public var rotationX: SampleKey<Double> { SampleKey(VisualElementContract.rotationX) }

    /// Its turn about its vertical axis, in degrees.
    public var rotationY: SampleKey<Double> { SampleKey(VisualElementContract.rotationY) }

    /// Its scale along both axes.
    public var scale: SampleKey<Double> { SampleKey(VisualElementContract.scale) }

    /// Its scale along the horizontal axis.
    public var scaleX: SampleKey<Double> { SampleKey(VisualElementContract.scaleX) }

    /// Its scale along the vertical axis.
    public var scaleY: SampleKey<Double> { SampleKey(VisualElementContract.scaleY) }

    /// How far it is drawn from its place, horizontally.
    public var translationX: SampleKey<Double> { SampleKey(VisualElementContract.translationX) }

    /// How far it is drawn from its place, vertically.
    public var translationY: SampleKey<Double> { SampleKey(VisualElementContract.translationY) }

    /// Where its transform is anchored across its width.
    public var pivotX: SampleKey<Double> { SampleKey(VisualElementContract.pivotX) }

    /// Where its transform is anchored across its height.
    public var pivotY: SampleKey<Double> { SampleKey(VisualElementContract.pivotY) }

    /// What is drawn behind its content.
    public var background: SampleKey<Material> { SampleKey(BackgroundElementContract.background) }
}

/// The key of a view placed by a layout.
extension SampleKeys where Target: View {
    /// Where its layout puts it, in its parent's coordinates: its destination, whether or not it has come
    /// there. `\.layoutFrame.width` is one number of it, `\.layoutFrame[in: .global]` the frame in the window's.
    public var layoutFrame: SampleKey<Rect> { SampleKey(frame: ViewContract.layoutFrame) }

    /// The rectangle around what is drawn of it, in its parent's coordinates: on its way to its place, and
    /// under its own transform.
    public var presentationFrame: SampleKey<Rect> { SampleKey(frame: ViewContract.presentationFrame) }

    /// The room it keeps around itself.
    public var margin: SampleKey<Insets> { SampleKey(ViewContract.margin) }
}
