// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The key of a view that pads its content.
extension PresentationKeys where Target: PaddingElement & VisualElement {
    /// The room it keeps around its content.
    public var padding: MovingKey<Insets> { MovingKey(PaddingElementContract.padding) }
}

/// The keys of a view with a border.
extension PresentationKeys where Target: BorderElement & VisualElement {
    /// What its border is drawn with.
    public var stroke: MovingKey<Brush> { MovingKey(BorderElementContract.stroke) }

    /// How wide its border is drawn.
    public var lineWidth: MovingKey<Double> { MovingKey(BorderElementContract.lineWidth) }
}

/// The key of a stack.
extension PresentationKeys where Target: Stack {
    /// The room between its children.
    public var spacing: MovingKey<Double> { MovingKey(StackContract.spacing) }
}

/// The key of a row that wraps.
extension PresentationKeys where Target: HStackProperties & VisualElement {
    /// The room between its lines.
    public var rowSpacing: MovingKey<Double> { MovingKey(HStackContract.rowSpacing) }
}

/// The keys of a grid.
extension PresentationKeys where Target: GridProperties & VisualElement {
    /// The room between its rows.
    public var rowSpacing: MovingKey<Double> { MovingKey(GridContract.rowSpacing) }

    /// The room between its columns.
    public var columnSpacing: MovingKey<Double> { MovingKey(GridContract.columnSpacing) }
}
