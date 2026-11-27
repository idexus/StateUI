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
extension SampleKeys where Target: Stack {
    /// The room between its children.
    public var spacing: SampleKey<Double> { SampleKey(StackContract.spacing) }
}

/// The key of a row that wraps.
extension SampleKeys where Target: HStackProperties & VisualElement {
    /// The room between its lines.
    public var rowSpacing: SampleKey<Double> { SampleKey(HStackContract.rowSpacing) }
}

/// The keys of a grid.
extension SampleKeys where Target: GridProperties & VisualElement {
    /// The room between its rows.
    public var rowSpacing: SampleKey<Double> { SampleKey(GridContract.rowSpacing) }

    /// The room between its columns.
    public var columnSpacing: SampleKey<Double> { SampleKey(GridContract.columnSpacing) }
}
