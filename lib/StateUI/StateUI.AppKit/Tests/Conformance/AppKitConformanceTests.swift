// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance
import Foundation
import XCTest

/// The conformance suite on AppKit: a family a contract, each one test, its verdicts AppKit's column of the
/// control dictionary.
@MainActor
final class AppKitConformanceTests: XCTestCase {
    @MainActor func testSpinner() { conform(SpinnerFamily.self) }
    @MainActor func testButton() { conform(ButtonFamily.self) }
    @MainActor func testCanvas() { conform(CanvasFamily.self) }
    @MainActor func testCapsule() { conform(CapsuleFamily.self) }
    @MainActor func testSurface() { conform(SurfaceFamily.self) }
    @MainActor func testLayout() { conform(LayoutFamily.self) }
    @MainActor func testColorPicker() { conform(ColorPickerFamily.self) }
    @MainActor func testSpacer() { conform(SpacerFamily.self) }
    @MainActor func testDatePicker() { conform(DatePickerFamily.self) }
    @MainActor func testEllipse() { conform(EllipseFamily.self) }
    @MainActor func testGrid() { conform(GridFamily.self) }
    @MainActor func testSplitDivider() { conform(SplitDividerFamily.self) }
    @MainActor func testSplitView() { conform(SplitViewFamily.self) }
    @MainActor func testStack() { conform(StackFamily.self) }
    @MainActor func testImage() { conform(ImageFamily.self) }
    @MainActor func testText() { conform(TextFamily.self) }
    @MainActor func testLine() { conform(LineFamily.self) }
    @MainActor func testMap() { conform(MapFamily.self) }
    @MainActor func testPath() { conform(PathFamily.self) }
    @MainActor func testPicker() { conform(PickerFamily.self) }
    @MainActor func testPolygon() { conform(PolygonFamily.self) }
    @MainActor func testPolyline() { conform(PolylineFamily.self) }
    @MainActor func testProgressBar() { conform(ProgressBarFamily.self) }
    @MainActor func testRectangle() { conform(RectangleFamily.self) }
    @MainActor func testScrollView() { conform(ScrollViewFamily.self) }
    @MainActor func testItemsView() { conform(ItemsViewFamily.self) }
    @MainActor func testSearchField() { conform(SearchFieldFamily.self) }
    @MainActor func testSlider() { conform(SliderFamily.self) }
    @MainActor func testStepper() { conform(StepperFamily.self) }
    @MainActor func testToggle() { conform(ToggleFamily.self) }
    @MainActor func testTextEditor() { conform(TextEditorFamily.self) }
    @MainActor func testTextField() { conform(TextFieldFamily.self) }
    @MainActor func testTimePicker() { conform(TimePickerFamily.self) }
    @MainActor func testWebView() { conform(WebViewFamily.self) }
    @MainActor func testZStack() { conform(ZStackFamily.self) }
    @MainActor func testApplication() { conform(ApplicationFamily.self) }
    @MainActor func testContextMenu() { conform(ContextMenuFamily.self) }
    @MainActor func testPopover() { conform(PopoverFamily.self) }
    @MainActor func testButtonMenu() { conform(ButtonMenuFamily.self) }
    @MainActor func testMenu() { conform(MenuFamily.self) }
    @MainActor func testMenuBar() { conform(MenuBarFamily.self) }
    @MainActor func testMenuItem() { conform(MenuItemFamily.self) }
    @MainActor func testMenuToggle() { conform(MenuToggleFamily.self) }
    @MainActor func testMenuPicker() { conform(MenuPickerFamily.self) }
    @MainActor func testMenuHeading() { conform(MenuHeadingFamily.self) }
    @MainActor func testToolbarSpacer() { conform(ToolbarSpacerFamily.self) }
    @MainActor func testSeparator() { conform(SeparatorFamily.self) }
    @MainActor func testMenuSeparator() { conform(MenuSeparatorFamily.self) }
    @MainActor func testAnchor() { conform(AnchorFamily.self) }
    @MainActor func testSheet() { conform(SheetFamily.self) }
    @MainActor func testNavigationStack() { conform(NavigationStackFamily.self) }
    @MainActor func testOverlay() { conform(OverlayFamily.self) }
    @MainActor func testBottomView() { conform(BottomViewFamily.self) }
    @MainActor func testSafeAreaInset() { conform(SafeAreaInsetFamily.self) }
    @MainActor func testScrollEdge() { conform(ScrollEdgeFamily.self) }
    @MainActor func testSafeAreaElement() { conform(SafeAreaElementFamily.self) }
    @MainActor func testPage() { conform(PageFamily.self) }
    @MainActor func testMapMarker() { conform(MapMarkerFamily.self) }
    @MainActor func testScene() { conform(SceneFamily.self) }
    @MainActor func testTextSpan() { conform(TextSpanFamily.self) }
    @MainActor func testTextSpans() { conform(TextSpansFamily.self) }
    @MainActor func testSidebarView() { conform(SidebarViewFamily.self) }
    @MainActor func testTabView() { conform(TabViewFamily.self) }
    @MainActor func testControlContent() { conform(ControlContentFamily.self) }
    @MainActor func testControlContentElement() { conform(ControlContentElementFamily.self) }
    @MainActor func testToolbarButton() { conform(ToolbarButtonFamily.self) }
    @MainActor func testToolbarGroup() { conform(ToolbarGroupFamily.self) }
    @MainActor func testToolbarLabel() { conform(ToolbarLabelFamily.self) }
    @MainActor func testToolbarSearchField() { conform(ToolbarSearchFieldFamily.self) }
    @MainActor func testToolbarToggle() { conform(ToolbarToggleFamily.self) }
    @MainActor func testWindow() { conform(WindowFamily.self) }
    @MainActor func testAutomationElement() { conform(AutomationElementFamily.self) }
    @MainActor func testVisualElement1() { conform(VisualElementFamily.self, part: Conformance.Part(1, of: 24)) }
    @MainActor func testVisualElement2() { conform(VisualElementFamily.self, part: Conformance.Part(2, of: 24)) }
    @MainActor func testVisualElement3() { conform(VisualElementFamily.self, part: Conformance.Part(3, of: 24)) }
    @MainActor func testVisualElement4() { conform(VisualElementFamily.self, part: Conformance.Part(4, of: 24)) }
    @MainActor func testVisualElement5() { conform(VisualElementFamily.self, part: Conformance.Part(5, of: 24)) }
    @MainActor func testVisualElement6() { conform(VisualElementFamily.self, part: Conformance.Part(6, of: 24)) }
    @MainActor func testVisualElement7() { conform(VisualElementFamily.self, part: Conformance.Part(7, of: 24)) }
    @MainActor func testVisualElement8() { conform(VisualElementFamily.self, part: Conformance.Part(8, of: 24)) }
    @MainActor func testVisualElement9() { conform(VisualElementFamily.self, part: Conformance.Part(9, of: 24)) }
    @MainActor func testVisualElement10() { conform(VisualElementFamily.self, part: Conformance.Part(10, of: 24)) }
    @MainActor func testVisualElement11() { conform(VisualElementFamily.self, part: Conformance.Part(11, of: 24)) }
    @MainActor func testVisualElement12() { conform(VisualElementFamily.self, part: Conformance.Part(12, of: 24)) }
    @MainActor func testVisualElement13() { conform(VisualElementFamily.self, part: Conformance.Part(13, of: 24)) }
    @MainActor func testVisualElement14() { conform(VisualElementFamily.self, part: Conformance.Part(14, of: 24)) }
    @MainActor func testVisualElement15() { conform(VisualElementFamily.self, part: Conformance.Part(15, of: 24)) }
    @MainActor func testVisualElement16() { conform(VisualElementFamily.self, part: Conformance.Part(16, of: 24)) }
    @MainActor func testVisualElement17() { conform(VisualElementFamily.self, part: Conformance.Part(17, of: 24)) }
    @MainActor func testVisualElement18() { conform(VisualElementFamily.self, part: Conformance.Part(18, of: 24)) }
    @MainActor func testVisualElement19() { conform(VisualElementFamily.self, part: Conformance.Part(19, of: 24)) }
    @MainActor func testVisualElement20() { conform(VisualElementFamily.self, part: Conformance.Part(20, of: 24)) }
    @MainActor func testVisualElement21() { conform(VisualElementFamily.self, part: Conformance.Part(21, of: 24)) }
    @MainActor func testVisualElement22() { conform(VisualElementFamily.self, part: Conformance.Part(22, of: 24)) }
    @MainActor func testVisualElement23() { conform(VisualElementFamily.self, part: Conformance.Part(23, of: 24)) }
    @MainActor func testVisualElement24() { conform(VisualElementFamily.self, part: Conformance.Part(24, of: 24)) }
    @MainActor func testView1() { conform(ViewFamily.self, part: Conformance.Part(1, of: 11)) }
    @MainActor func testView2() { conform(ViewFamily.self, part: Conformance.Part(2, of: 11)) }
    @MainActor func testView3() { conform(ViewFamily.self, part: Conformance.Part(3, of: 11)) }
    @MainActor func testView4() { conform(ViewFamily.self, part: Conformance.Part(4, of: 11)) }
    @MainActor func testView5() { conform(ViewFamily.self, part: Conformance.Part(5, of: 11)) }
    @MainActor func testView6() { conform(ViewFamily.self, part: Conformance.Part(6, of: 11)) }
    @MainActor func testView7() { conform(ViewFamily.self, part: Conformance.Part(7, of: 11)) }
    @MainActor func testView8() { conform(ViewFamily.self, part: Conformance.Part(8, of: 11)) }
    @MainActor func testView9() { conform(ViewFamily.self, part: Conformance.Part(9, of: 11)) }
    @MainActor func testView10() { conform(ViewFamily.self, part: Conformance.Part(10, of: 11)) }
    @MainActor func testView11() { conform(ViewFamily.self, part: Conformance.Part(11, of: 11)) }
    @MainActor func testLayoutElement() { conform(LayoutElementFamily.self) }
    @MainActor func testStackElement() { conform(StackElementFamily.self) }
    @MainActor func testTextInput() { conform(TextInputFamily.self) }
    @MainActor func testShape1() { conform(ShapeFamily.self, part: Conformance.Part(1, of: 3)) }
    @MainActor func testShape2() { conform(ShapeFamily.self, part: Conformance.Part(2, of: 3)) }
    @MainActor func testShape3() { conform(ShapeFamily.self, part: Conformance.Part(3, of: 3)) }
    @MainActor func testFilledShape() { conform(FilledShapeFamily.self) }
    @MainActor func testCorneredShape() { conform(CorneredShapeFamily.self) }
    @MainActor func testTextualElement() { conform(TextualElementFamily.self) }
    @MainActor func testTextColorElement() { conform(TextColorElementFamily.self) }
    @MainActor func testFontElement() { conform(FontElementFamily.self) }
    @MainActor func testTextAlignmentElement() { conform(TextAlignmentElementFamily.self) }
    @MainActor func testLineHeightElement() { conform(LineHeightElementFamily.self) }
    @MainActor func testLetterSpacingElement() { conform(LetterSpacingElementFamily.self) }
    @MainActor func testTextDecorationsElement() { conform(TextDecorationsElementFamily.self) }
    @MainActor func testPaddingElement() { conform(PaddingElementFamily.self) }
    @MainActor func testDividedElement() { conform(DividedElementFamily.self) }
    @MainActor func testBorderElement() { conform(BorderElementFamily.self) }
    @MainActor func testContentModeElement() { conform(ContentModeElementFamily.self) }
    @MainActor func testTintElement() { conform(TintElementFamily.self) }
    @MainActor func testLanguageElement() { conform(LanguageElementFamily.self) }
    @MainActor func testPointsShape() { conform(PointsShapeFamily.self) }
    @MainActor func testLineBreakElement() { conform(LineBreakElementFamily.self) }
    @MainActor func testPlaceholderElement() { conform(PlaceholderElementFamily.self) }
    @MainActor func testStyledElement() { conform(StyledElementFamily.self) }
    @MainActor func testTextElement() { conform(TextElementFamily.self) }
    @MainActor func testShortcutElement() { conform(ShortcutElementFamily.self) }
    @MainActor func testIconElement() { conform(IconElementFamily.self) }
    @MainActor func testBackgroundElement() { conform(BackgroundElementFamily.self) }
    @MainActor func testEnabledElement() { conform(EnabledElementFamily.self) }
    @MainActor func testClickElement() { conform(ClickElementFamily.self) }
    @MainActor func testRangeElement() { conform(RangeElementFamily.self) }
    @MainActor func testSubmitElement() { conform(SubmitElementFamily.self) }
    @MainActor func testTextFieldElement() { conform(TextFieldElementFamily.self) }
    @MainActor func testSessionElement() { conform(SessionElementFamily.self) }
    @MainActor func testHoverElement() { conform(HoverElementFamily.self) }
    @MainActor func testPressElement() { conform(PressElementFamily.self) }
    @MainActor func testPresentedElement() { conform(PresentedElementFamily.self) }
    @MainActor func testPopupElement() { conform(PopupElementFamily.self) }
    @MainActor func testToggleElement() { conform(ToggleElementFamily.self) }
    @MainActor func testChoiceElement() { conform(ChoiceElementFamily.self) }
    @MainActor func testKeyboardElement() { conform(KeyboardElementFamily.self) }
    @MainActor func testFocusElement() { conform(FocusElementFamily.self) }
    @MainActor func testRefreshElement() { conform(RefreshElementFamily.self) }
    @MainActor func testBarElement() { conform(BarElementFamily.self) }
    @MainActor func testBarScrollEdgeElement() { conform(BarScrollEdgeElementFamily.self) }
    @MainActor func testToolbar() { conform(ToolbarFamily.self) }
    @MainActor func testActionElement() { conform(ActionElementFamily.self) }
    @MainActor func testButtonMenuElement() { conform(ButtonMenuElementFamily.self) }
    @MainActor func testTextAndIconElement() { conform(TextAndIconElementFamily.self) }
    @MainActor func testIconPlacementElement() { conform(IconPlacementElementFamily.self) }
    @MainActor func testPageElement() { conform(PageElementFamily.self) }
    @MainActor func testOpenedLinkElement() { conform(OpenedLinkElementFamily.self) }
    @MainActor func testWindowCloseElement() { conform(WindowCloseElementFamily.self) }

    /// Runs `family` - or `part` of it - on AppKit, and holds its verdicts to its file of AppKit's marks. A long
    /// family runs in parts, each a test of its own, so a part can be run alone and the parts side by side.
    @MainActor
    private func conform(_ family: any ConformanceFamily.Type, part: Conformance.Part = .whole) {
        let file = part == .whole ? family.name : "\(family.name)-\(part.number)"
        guard !AppKitExports.skips(family.name, at: "marks/appkit/\(file).txt") else { return }
        let driver = AppKitDriver()
        defer { driver.runtime?.finish() }
        let verdicts = Conformance.run(
            family, part: part, on: driver, report: { XCTFail($0.message, file: $0.file, line: $0.line) })
        XCTAssertNoThrow(try AppKitExports.hold(
            HostVerdict.text(verdicts, revision: AppKitExports.revision(of: family.name)),
            at: "marks/appkit/\(file).txt"))
    }
}
#endif
