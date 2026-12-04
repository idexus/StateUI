// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A style sheet with one named style for each kind of view a style can be written for - "Conformance.Button" and
/// the like - each dimming its view to half its opacity, and a page that gives the application that sheet.
@MainActor
enum Styled {
    /// The name of the style for `element`.
    static func key(_ element: String) -> String {
        "Conformance.\(element)"
    }

    /// Every kind's style.
    static var sheet: StyleSheet {
        StyleSheet {
            dimmed(Spinner.self)
            dimmed(Button.self)
            dimmed(Canvas.self)
            dimmed(Capsule.self)
            dimmed(CheckBox.self)
            dimmed(ColorPicker.self)
            dimmed(DatePicker.self)
            dimmed(Separator.self)
            dimmed(Ellipse.self)
            dimmed(Grid.self)
            dimmed(Image.self)
            dimmed(ItemsView<String>.self)
            dimmed(MotionLayout<[Int], Int, Double>.self)
            dimmed(Text.self)
            dimmed(Line.self)
            dimmed(Link.self)
            dimmed(Map.self)
            dimmed(Path.self)
            dimmed(Picker.self)
            dimmed(Polygon.self)
            dimmed(Polyline.self)
            dimmed(ProgressBar.self)
            dimmed(Rectangle.self)
            dimmed(ScrollView.self)
            dimmed(TextField.self, as: SearchFieldContract.self)
            dimmed(Slider.self)
            dimmed(Spacer.self)
            dimmed(Surface.self)
            dimmed(Stepper.self)
            dimmed(Switch.self)
            dimmed(TextEditor.self)
            dimmed(TextField.self)
            dimmed(TimePicker.self)
            dimmed(SplitView.self)
            dimmed(SplitWorkspace<WorkspaceSpecimen, Text>.self)
            dimmed(Stack.self)
            dimmed(WebView.self)
            dimmed(ZStack.self)
            onSteelBlue(ToolbarButton.self)
            onSteelBlue(ToolbarToggle.self)
            onSteelBlue(ControlGroup.self)
        }
    }

    /// The style for a bar's item `Target`, on a background of steel blue.
    static func onSteelBlue<Target: StyleTarget & BarItemElement>(_ target: Target.Type) -> [AnyStyle] {
        StyleBuilder.buildExpression(
            Style(StyleKey<Target>(key(Target.nodeType.name))).setValue(BackgroundElementContract.background, Material.color(.steelBlue)))
    }

    /// The style for `Target`, dimming it to half its opacity, under its own element's key - or that of `element`,
    /// the element of one of its kinds.
    static func dimmed<Target: StyleTarget>(
        _ target: Target.Type, as element: (any ElementContract.Type)? = nil
    ) -> [AnyStyle] {
        let name = element?.nodeType.name ?? Target.nodeType.name
        return StyleBuilder.buildExpression(
            Style(StyleKey<Target>(key(name))).setValue(VisualElementContract.opacity, 0.5))
    }
}

/// A page whose application wears `Styled.sheet`, holding `inner`.
struct StyledPage: View {
    let inner: any View

    @Environment(\.application) private var application

    var body: some View {
        let (inner, application) = (self.inner, self.application)
        return VStack { AnyView(inner) }.onCreated { application.styles = Styled.sheet }
    }
}

/// Nothing to see, standing beside a page's words: it gives its application `Styled.sheet` as it is made.
struct WearsStyledSheet: View {
    @Environment(\.application) private var application

    var body: some View {
        let application = self.application
        return Spacer().onCreated { application.styles = Styled.sheet }
    }
}
