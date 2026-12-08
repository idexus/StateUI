// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The key of a view that pads its content.
extension SampleKeys where Target: PaddingElement & VisualElement {
    /// The room it keeps around its content.
    public var padding: SampleKey<Insets> { SampleKey(PaddingElementContract.padding) }
}

/// The keys of a view with a border.
extension SampleKeys where Target: BorderElement & VisualElement {
    /// What its border is drawn with.
    public var stroke: SampleKey<Brush> { SampleKey(BorderElementContract.stroke) }

    /// How wide its border is drawn.
    public var lineWidth: SampleKey<Double> { SampleKey(BorderElementContract.lineWidth) }
}

/// The key of a stack.
extension SampleKeys where Target: StackElement {
    /// The room between its children.
    public var spacing: SampleKey<Double> { SampleKey(StackElementContract.spacing) }

    /// The gap between wrapped lines as shown, inherited from `spacing` until overridden.
    public var lineSpacing: SampleKey<Double> { SampleKey(StackElementContract.lineSpacing) }
}

/// The keys of a spacer.
extension SampleKeys where Target: SpacerProperties & VisualElement {
    /// The width it asks along a row.
    public var preferredWidth: SampleKey<Double> { SampleKey(SpacerContract.preferredWidth) }

    /// The height it asks along a column.
    public var preferredHeight: SampleKey<Double> { SampleKey(SpacerContract.preferredHeight) }
}

/// The keys of a grid.
extension SampleKeys where Target: GridProperties & VisualElement {
    /// The room between its rows.
    public var rowSpacing: SampleKey<Double> { SampleKey(GridContract.rowSpacing) }

    /// The room between its columns.
    public var columnSpacing: SampleKey<Double> { SampleKey(GridContract.columnSpacing) }
}
