// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
import Foundation
@testable import StateUIGTKDriver
import XCTest

/// The conformance suite on GTK: a family a contract, each one test, its verdicts GTK's column of the
/// control dictionary.
@MainActor
final class GTKConformanceTests: XCTestCase {
    override func setUp() async throws {
        onUIThread { GTKBackends.registered }
    }

    func testSpinner() { conform(SpinnerFamily.self) }
    func testButton() { conform(ButtonFamily.self) }
    func testCanvas() { conform(CanvasFamily.self) }
    func testCapsule() { conform(CapsuleFamily.self) }
    func testSurface() { conform(SurfaceFamily.self) }
    func testLayout() { conform(LayoutFamily.self) }
    func testColorPicker() { conform(ColorPickerFamily.self) }
    func testSpacer() { conform(SpacerFamily.self) }
    func testDatePicker() { conform(DatePickerFamily.self) }
    func testEllipse() { conform(EllipseFamily.self) }
    func testGrid() { conform(GridFamily.self) }
    func testSplitDivider() { conform(SplitDividerFamily.self) }
    func testSplitView() { conform(SplitViewFamily.self) }
    func testStack() { conform(StackFamily.self) }
    func testImage() { conform(ImageFamily.self) }
    func testText() { conform(TextFamily.self) }
    func testLine() { conform(LineFamily.self) }
    func testMap() { conform(MapFamily.self) }
    func testPath() { conform(PathFamily.self) }
    func testPicker() { conform(PickerFamily.self) }
    func testPolygon() { conform(PolygonFamily.self) }
    func testPolyline() { conform(PolylineFamily.self) }
    func testProgressBar() { conform(ProgressBarFamily.self) }
    func testRectangle() { conform(RectangleFamily.self) }
    func testScrollView() { conform(ScrollViewFamily.self) }
    func testItemsView() { conform(ItemsViewFamily.self) }
    func testSearchField() { conform(SearchFieldFamily.self) }
    func testSlider() { conform(SliderFamily.self) }
    func testStepper() { conform(StepperFamily.self) }
    func testToggle() { conform(ToggleFamily.self) }
    func testTextEditor() { conform(TextEditorFamily.self) }
    func testTextField() { conform(TextFieldFamily.self) }
    func testTimePicker() { conform(TimePickerFamily.self) }
    func testWebView() { conform(WebViewFamily.self) }
    func testZStack() { conform(ZStackFamily.self) }
    func testApplication() { conform(ApplicationFamily.self) }
    func testContextMenu() { conform(ContextMenuFamily.self) }
    func testPopover() { conform(PopoverFamily.self) }
    func testButtonMenu() { conform(ButtonMenuFamily.self) }
    func testMenu() { conform(MenuFamily.self) }
    func testMenuBar() { conform(MenuBarFamily.self) }
    func testMenuItem() { conform(MenuItemFamily.self) }
    func testMenuToggle() { conform(MenuToggleFamily.self) }
    func testMenuPicker() { conform(MenuPickerFamily.self) }
    func testMenuHeading() { conform(MenuHeadingFamily.self) }
    func testToolbarSpacer() { conform(ToolbarSpacerFamily.self) }
    func testSeparator() { conform(SeparatorFamily.self) }
    func testMenuSeparator() { conform(MenuSeparatorFamily.self) }
    func testAnchor() { conform(AnchorFamily.self) }
    func testSheet() { conform(SheetFamily.self) }
    func testNavigationStack() { conform(NavigationStackFamily.self) }
    func testOverlay() { conform(OverlayFamily.self) }
    func testBottomView() { conform(BottomViewFamily.self) }
    func testSafeAreaInset() { conform(SafeAreaInsetFamily.self) }
    func testScrollEdge() { conform(ScrollEdgeFamily.self) }
    func testSafeAreaElement() { conform(SafeAreaElementFamily.self) }
    func testPage() { conform(PageFamily.self) }
    func testMapMarker() { conform(MapMarkerFamily.self) }
    func testScene() { conform(SceneFamily.self) }
    func testTextSpan() { conform(TextSpanFamily.self) }
    func testTextSpans() { conform(TextSpansFamily.self) }
    func testSidebarView() { conform(SidebarViewFamily.self) }
    func testTabView() { conform(TabViewFamily.self) }
    func testControlContent() { conform(ControlContentFamily.self) }
    func testControlContentElement() { conform(ControlContentElementFamily.self) }
    func testToolbarButton() { conform(ToolbarButtonFamily.self) }
    func testToolbarGroup() { conform(ToolbarGroupFamily.self) }
    func testToolbarLabel() { conform(ToolbarLabelFamily.self) }
    func testToolbarSearchField() { conform(ToolbarSearchFieldFamily.self) }
    func testToolbarToggle() { conform(ToolbarToggleFamily.self) }
    func testWindow() { conform(WindowFamily.self) }
    func testAutomationElement() { conform(AutomationElementFamily.self) }
    func testVisualElement() { conform(VisualElementFamily.self) }
    func testView() { conform(ViewFamily.self) }
    func testLayoutElement() { conform(LayoutElementFamily.self) }
    func testStackElement() { conform(StackElementFamily.self) }
    func testTextInput() { conform(TextInputFamily.self) }
    func testShape() { conform(ShapeFamily.self) }
    func testFilledShape() { conform(FilledShapeFamily.self) }
    func testCorneredShape() { conform(CorneredShapeFamily.self) }
    func testTextualElement() { conform(TextualElementFamily.self) }
    func testTextColorElement() { conform(TextColorElementFamily.self) }
    func testFontElement() { conform(FontElementFamily.self) }
    func testTextAlignmentElement() { conform(TextAlignmentElementFamily.self) }
    func testLineHeightElement() { conform(LineHeightElementFamily.self) }
    func testLetterSpacingElement() { conform(LetterSpacingElementFamily.self) }
    func testTextDecorationsElement() { conform(TextDecorationsElementFamily.self) }
    func testPaddingElement() { conform(PaddingElementFamily.self) }
    func testDividedElement() { conform(DividedElementFamily.self) }
    func testBorderElement() { conform(BorderElementFamily.self) }
    func testContentModeElement() { conform(ContentModeElementFamily.self) }
    func testTintElement() { conform(TintElementFamily.self) }
    func testLanguageElement() { conform(LanguageElementFamily.self) }
    func testPointsShape() { conform(PointsShapeFamily.self) }
    func testLineBreakElement() { conform(LineBreakElementFamily.self) }
    func testPlaceholderElement() { conform(PlaceholderElementFamily.self) }
    func testStyledElement() { conform(StyledElementFamily.self) }
    func testTextElement() { conform(TextElementFamily.self) }
    func testShortcutElement() { conform(ShortcutElementFamily.self) }
    func testIconElement() { conform(IconElementFamily.self) }
    func testBackgroundElement() { conform(BackgroundElementFamily.self) }
    func testEnabledElement() { conform(EnabledElementFamily.self) }
    func testClickElement() { conform(ClickElementFamily.self) }
    func testRangeElement() { conform(RangeElementFamily.self) }
    func testSubmitElement() { conform(SubmitElementFamily.self) }
    func testTextFieldElement() { conform(TextFieldElementFamily.self) }
    func testSessionElement() { conform(SessionElementFamily.self) }
    func testHoverElement() { conform(HoverElementFamily.self) }
    func testPressElement() { conform(PressElementFamily.self) }
    func testPresentedElement() { conform(PresentedElementFamily.self) }
    func testPopupElement() { conform(PopupElementFamily.self) }
    func testToggleElement() { conform(ToggleElementFamily.self) }
    func testChoiceElement() { conform(ChoiceElementFamily.self) }
    func testKeyboardElement() { conform(KeyboardElementFamily.self) }
    func testFocusElement() { conform(FocusElementFamily.self) }
    func testRefreshElement() { conform(RefreshElementFamily.self) }
    func testBarElement() { conform(BarElementFamily.self) }
    func testBarScrollEdgeElement() { conform(BarScrollEdgeElementFamily.self) }
    func testToolbar() { conform(ToolbarFamily.self) }
    func testActionElement() { conform(ActionElementFamily.self) }
    func testButtonMenuElement() { conform(ButtonMenuElementFamily.self) }
    func testTextAndIconElement() { conform(TextAndIconElementFamily.self) }
    func testIconPlacementElement() { conform(IconPlacementElementFamily.self) }
    func testPageElement() { conform(PageElementFamily.self) }
    func testOpenedLinkElement() { conform(OpenedLinkElementFamily.self) }
    func testWindowCloseElement() { conform(WindowCloseElementFamily.self) }

    /// Runs `family` on GTK, and holds its verdicts to the family's file of GTK's marks.
    private func conform(_ family: any ConformanceFamily.Type) {
        onUIThread { GTKExports.conform(family) }
    }
}
