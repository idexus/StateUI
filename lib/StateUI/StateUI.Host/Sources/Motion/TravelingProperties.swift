// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The properties a host moves frame by frame, element by element: those its views present and whose values travel.
/// Every other pair arrives at once, rather than keeping a motion alive that nothing shows.
/// Design: docs/design/host/motion.md#what-travels
@_spi(Host) public enum TravelingProperties {
    /// Whether a host moves `property` of an element of `type` frame by frame; `atRest` names, element type by
    /// element type, what the host's toolkit paints only at rest, which arrives at once there.
    public static func presents(_ property: PropertyKey, on type: NodeType, atRest: [NodeType: Set<PropertyKey>] = [:]) -> Bool {
        if atRest[type]?.contains(property) == true {
            return false
        }

        if nativeViewTypes.contains(type), sharedViewProperties.contains(property) {
            return true
        }

        if shapeTypes.contains(type), shapeProperties.contains(property) {
            return true
        }

        switch type {
        case .page:
            return contentPageProperties.contains(property)

        case .stack:
            return stackProperties.contains(property) || layoutBoxProperties.contains(property)

        case .grid:
            return gridProperties.contains(property) || layoutBoxProperties.contains(property)

        case .zStack:
            return property == .padding || layoutBoxProperties.contains(property)

        case .spacer:
            return spacerProperties.contains(property) || layoutBoxProperties.contains(property)

        case .layout, .surface:
            return layoutBoxProperties.contains(property)

        case .scrollView:
            return property == .padding || layoutBoxProperties.contains(property)

        case .text:
            return labelProperties.contains(property)

        case .textSpan:
            return spanProperties.contains(property)

        case .button:
            return buttonProperties.contains(property)


        case .textField, .textEditor, .searchField:
            return fieldProperties.contains(property)

        case .picker:
            return pickerProperties.contains(property)

        case .datePicker, .timePicker:
            return textControlProperties.contains(property)

        case .toggle:
            return property == .tint

        case .slider:
            return sliderProperties.contains(property)

        case .progressBar:
            return property == .progress

        case .navigationStack, .tabView, .sidebarView:
            return barProperties.contains(property)

        case .rectangle:
            return property == .cornerRadius

        case .line:
            return lineProperties.contains(property)

        case .path:
            return property == .geometry

        case .canvas:
            return property == .drawing || property == .input

        case .window:
            return windowProperties.contains(property)

        default:
            return false
        }
    }

    private static let nativeViewTypes: Set<NodeType> = [
        .spinner, .button,
        .datePicker, .textEditor, .ellipse, .textField, .canvas,
        .grid, .stack, .image, .itemsView, .text, .line,
        .path, .picker, .polygon, .polyline, .progressBar,
        .rectangle, .scrollView, .searchField, .slider,
        .stepper, .toggle, .timePicker, .zStack, .layout, .surface, .spacer,
    ]

    private static let shapeTypes: Set<NodeType> = [
        .ellipse, .line, .path, .polygon, .polyline, .rectangle,
    ]

    private static let sharedViewProperties: Set<PropertyKey> = [
        .opacity, .background,
        VisualElementContract.width.token, VisualElementContract.height.token,
        VisualElementContract.minimumWidth.token, VisualElementContract.minimumHeight.token,
        VisualElementContract.maximumWidth.token, VisualElementContract.maximumHeight.token,
        .rotation, .rotationX, .rotationY, .scale, .scaleX, .scaleY, .translationX, .translationY,
        .margin,
    ]

    private static let contentPageProperties: Set<PropertyKey> = [.background]

    private static let stackProperties: Set<PropertyKey> = [
        .padding, StackElementContract.spacing.token, StackElementContract.lineSpacing.token,
    ]

    /// The lengths a spacer asks along its stack.
    private static let spacerProperties: Set<PropertyKey> = [
        SpacerContract.preferredWidth.token, SpacerContract.preferredHeight.token,
    ]

    /// What a layout, a spacer or a surface draws of its own box.
    private static let layoutBoxProperties: Set<PropertyKey> = [
        .background, BorderElementContract.stroke.token, BorderElementContract.lineWidth.token, .shape,
    ]

    private static let gridProperties: Set<PropertyKey> = [
        .padding, GridContract.rowSpacing.token, .columnSpacing, .rows, .columns,
    ]

    private static let labelProperties: Set<PropertyKey> = [
        .padding, .fontSize, .textColor, .letterSpacing, .lineHeight,
    ]

    private static let spanProperties: Set<PropertyKey> = [
        .background, .fontSize, .textColor, .letterSpacing, .lineHeight,
    ]

    private static let textControlProperties: Set<PropertyKey> = [.fontSize, .textColor]

    private static let buttonProperties: Set<PropertyKey> = [
        .padding, .fontSize, .textColor, BorderElementContract.stroke.token, BorderElementContract.lineWidth.token,
        .shape,
    ]


    private static let fieldProperties: Set<PropertyKey> = [
        .fontSize, .textColor, .placeholderColor,
    ]


    private static let pickerProperties: Set<PropertyKey> = [.fontSize, .textColor, .tint]

    private static let sliderProperties: Set<PropertyKey> = [.value, .tint]

    private static let barProperties: Set<PropertyKey> = [.barBackground, .barForegroundColor]

    private static let shapeProperties: Set<PropertyKey> = [
        .fill, ShapeContract.stroke.token, ShapeContract.lineWidth.token, .dashPhase, .miterLimit,
        .geometryTransform,
    ]

    private static let lineProperties: Set<PropertyKey> = [.from, .to]

    private static let windowProperties: Set<PropertyKey> = [.x, .y, WindowContract.width.token, WindowContract.height.token]
}
