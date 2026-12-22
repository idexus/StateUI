// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance
import XCTest

/// The conformance suite on Android Views: a family a contract, each one test, its verdicts Android's column of the
/// control dictionary - written into the test APK's files, where the stateui tool holds `lib/StateUI/exports/` to them.
final class AndroidConformanceTests: XCTestCase {
    static var allTests: [(String, (AndroidConformanceTests) -> () throws -> Void)] {
        [
            ("testSpinner", testSpinner),
            ("testButton", testButton),
            ("testCanvas", testCanvas),
            ("testCapsule", testCapsule),
            ("testSurface", testSurface),
            ("testLayout", testLayout),
            ("testColorPicker", testColorPicker),
            ("testDatePicker", testDatePicker),
            ("testEllipse", testEllipse),
            ("testGrid", testGrid),
            ("testSplitDivider", testSplitDivider),
            ("testSplitView", testSplitView),
            ("testStack", testStack),
            ("testImage", testImage),
            ("testText", testText),
            ("testLine", testLine),
            ("testMap", testMap),
            ("testPath", testPath),
            ("testPicker", testPicker),
            ("testPolygon", testPolygon),
            ("testPolyline", testPolyline),
            ("testProgressBar", testProgressBar),
            ("testRectangle", testRectangle),
            ("testScrollView", testScrollView),
            ("testItemsView", testItemsView),
            ("testSearchField", testSearchField),
            ("testSlider", testSlider),
            ("testSpacer", testSpacer),
            ("testStepper", testStepper),
            ("testToggle", testToggle),
            ("testTextEditor", testTextEditor),
            ("testTextField", testTextField),
            ("testTimePicker", testTimePicker),
            ("testWebView", testWebView),
            ("testZStack", testZStack),
            ("testApplication", testApplication),
            ("testContextMenu", testContextMenu),
            ("testPopover", testPopover),
            ("testButtonMenu", testButtonMenu),
            ("testMenu", testMenu),
            ("testMenuBar", testMenuBar),
            ("testMenuItem", testMenuItem),
            ("testMenuToggle", testMenuToggle),
            ("testMenuPicker", testMenuPicker),
            ("testMenuHeading", testMenuHeading),
            ("testToolbarSpacer", testToolbarSpacer),
            ("testSeparator", testSeparator),
            ("testMenuSeparator", testMenuSeparator),
            ("testAnchor", testAnchor),
            ("testSheet", testSheet),
            ("testNavigationStack", testNavigationStack),
            ("testOverlay", testOverlay),
            ("testBottomView", testBottomView),
            ("testSafeAreaInset", testSafeAreaInset),
            ("testScrollEdge", testScrollEdge),
            ("testSafeAreaElement", testSafeAreaElement),
            ("testPage", testPage),
            ("testMapMarker", testMapMarker),
            ("testScene", testScene),
            ("testTextSpan", testTextSpan),
            ("testTextSpans", testTextSpans),
            ("testSidebarView", testSidebarView),
            ("testTabView", testTabView),
            ("testControlContent", testControlContent),
            ("testControlContentElement", testControlContentElement),
            ("testToolbarButton", testToolbarButton),
            ("testToolbarGroup", testToolbarGroup),
            ("testToolbarLabel", testToolbarLabel),
            ("testToolbarSearchField", testToolbarSearchField),
            ("testToolbarToggle", testToolbarToggle),
            ("testWindow", testWindow),
            ("testAutomationElement", testAutomationElement),
            ("testVisualElement", testVisualElement),
            ("testView", testView),
            ("testLayoutElement", testLayoutElement),
            ("testStackElement", testStackElement),
            ("testTextInput", testTextInput),
            ("testShape", testShape),
            ("testFilledShape", testFilledShape),
            ("testCorneredShape", testCorneredShape),
            ("testTextualElement", testTextualElement),
            ("testTextColorElement", testTextColorElement),
            ("testFontElement", testFontElement),
            ("testTextAlignmentElement", testTextAlignmentElement),
            ("testLineHeightElement", testLineHeightElement),
            ("testLetterSpacingElement", testLetterSpacingElement),
            ("testTextDecorationsElement", testTextDecorationsElement),
            ("testPaddingElement", testPaddingElement),
            ("testDividedElement", testDividedElement),
            ("testBorderElement", testBorderElement),
            ("testContentModeElement", testContentModeElement),
            ("testTintElement", testTintElement),
            ("testLanguageElement", testLanguageElement),
            ("testPointsShape", testPointsShape),
            ("testLineBreakElement", testLineBreakElement),
            ("testPlaceholderElement", testPlaceholderElement),
            ("testStyledElement", testStyledElement),
            ("testTextElement", testTextElement),
            ("testShortcutElement", testShortcutElement),
            ("testIconElement", testIconElement),
            ("testBackgroundElement", testBackgroundElement),
            ("testEnabledElement", testEnabledElement),
            ("testClickElement", testClickElement),
            ("testRangeElement", testRangeElement),
            ("testSubmitElement", testSubmitElement),
            ("testTextFieldElement", testTextFieldElement),
            ("testSessionElement", testSessionElement),
            ("testHoverElement", testHoverElement),
            ("testPressElement", testPressElement),
            ("testPresentedElement", testPresentedElement),
            ("testPopupElement", testPopupElement),
            ("testToggleElement", testToggleElement),
            ("testChoiceElement", testChoiceElement),
            ("testKeyboardElement", testKeyboardElement),
            ("testFocusElement", testFocusElement),
            ("testRefreshElement", testRefreshElement),
            ("testBarElement", testBarElement),
            ("testBarScrollEdgeElement", testBarScrollEdgeElement),
            ("testToolbar", testToolbar),
            ("testActionElement", testActionElement),
            ("testButtonMenuElement", testButtonMenuElement),
            ("testTextAndIconElement", testTextAndIconElement),
            ("testIconPlacementElement", testIconPlacementElement),
            ("testPageElement", testPageElement),
            ("testOpenedLinkElement", testOpenedLinkElement),
            ("testWindowCloseElement", testWindowCloseElement),
            ("testAWindowsPhaseIsTheHostsOwnOnAWindowAlone", testAWindowsPhaseIsTheHostsOwnOnAWindowAlone),
        ]
    }

    func testSpinner() throws { try conform(SpinnerFamily.self) }
    func testButton() throws { try conform(ButtonFamily.self) }
    func testCanvas() throws { try conform(CanvasFamily.self) }
    func testCapsule() throws { try conform(CapsuleFamily.self) }
    func testSurface() throws { try conform(SurfaceFamily.self) }
    func testLayout() throws { try conform(LayoutFamily.self) }
    func testColorPicker() throws { try conform(ColorPickerFamily.self) }
    func testSpacer() throws { try conform(SpacerFamily.self) }
    func testDatePicker() throws { try conform(DatePickerFamily.self) }
    func testEllipse() throws { try conform(EllipseFamily.self) }
    func testGrid() throws { try conform(GridFamily.self) }
    func testSplitDivider() throws { try conform(SplitDividerFamily.self) }
    func testSplitView() throws { try conform(SplitViewFamily.self) }
    func testStack() throws { try conform(StackFamily.self) }
    func testImage() throws { try conform(ImageFamily.self) }
    func testText() throws { try conform(TextFamily.self) }
    func testLine() throws { try conform(LineFamily.self) }
    func testMap() throws { try conform(MapFamily.self) }
    func testPath() throws { try conform(PathFamily.self) }
    func testPicker() throws { try conform(PickerFamily.self) }
    func testPolygon() throws { try conform(PolygonFamily.self) }
    func testPolyline() throws { try conform(PolylineFamily.self) }
    func testProgressBar() throws { try conform(ProgressBarFamily.self) }
    func testRectangle() throws { try conform(RectangleFamily.self) }
    func testScrollView() throws { try conform(ScrollViewFamily.self) }
    func testItemsView() throws { try conform(ItemsViewFamily.self) }
    func testSearchField() throws { try conform(SearchFieldFamily.self) }
    func testSlider() throws { try conform(SliderFamily.self) }
    func testStepper() throws { try conform(StepperFamily.self) }
    func testToggle() throws { try conform(ToggleFamily.self) }
    func testTextEditor() throws { try conform(TextEditorFamily.self) }
    func testTextField() throws { try conform(TextFieldFamily.self) }
    func testTimePicker() throws { try conform(TimePickerFamily.self) }
    func testWebView() throws { try conform(WebViewFamily.self) }
    func testZStack() throws { try conform(ZStackFamily.self) }
    func testApplication() throws { try conform(ApplicationFamily.self) }
    func testContextMenu() throws { try conform(ContextMenuFamily.self) }
    func testPopover() throws { try conform(PopoverFamily.self) }
    func testButtonMenu() throws { try conform(ButtonMenuFamily.self) }
    func testMenu() throws { try conform(MenuFamily.self) }
    func testMenuBar() throws { try conform(MenuBarFamily.self) }
    func testMenuItem() throws { try conform(MenuItemFamily.self) }
    func testMenuToggle() throws { try conform(MenuToggleFamily.self) }
    func testMenuPicker() throws { try conform(MenuPickerFamily.self) }
    func testMenuHeading() throws { try conform(MenuHeadingFamily.self) }
    func testToolbarSpacer() throws { try conform(ToolbarSpacerFamily.self) }
    func testSeparator() throws { try conform(SeparatorFamily.self) }
    func testMenuSeparator() throws { try conform(MenuSeparatorFamily.self) }
    func testAnchor() throws { try conform(AnchorFamily.self) }
    func testSheet() throws { try conform(SheetFamily.self) }
    func testNavigationStack() throws { try conform(NavigationStackFamily.self) }
    func testOverlay() throws { try conform(OverlayFamily.self) }
    func testBottomView() throws { try conform(BottomViewFamily.self) }
    func testSafeAreaInset() throws { try conform(SafeAreaInsetFamily.self) }
    func testScrollEdge() throws { try conform(ScrollEdgeFamily.self) }
    func testSafeAreaElement() throws { try conform(SafeAreaElementFamily.self) }
    func testPage() throws { try conform(PageFamily.self) }
    func testMapMarker() throws { try conform(MapMarkerFamily.self) }
    func testScene() throws { try conform(SceneFamily.self) }
    func testTextSpan() throws { try conform(TextSpanFamily.self) }
    func testTextSpans() throws { try conform(TextSpansFamily.self) }
    func testSidebarView() throws { try conform(SidebarViewFamily.self) }
    func testTabView() throws { try conform(TabViewFamily.self) }
    func testControlContent() throws { try conform(ControlContentFamily.self) }
    func testControlContentElement() throws { try conform(ControlContentElementFamily.self) }
    func testToolbarButton() throws { try conform(ToolbarButtonFamily.self) }
    func testToolbarGroup() throws { try conform(ToolbarGroupFamily.self) }
    func testToolbarLabel() throws { try conform(ToolbarLabelFamily.self) }
    func testToolbarSearchField() throws { try conform(ToolbarSearchFieldFamily.self) }
    func testToolbarToggle() throws { try conform(ToolbarToggleFamily.self) }
    func testWindow() throws { try conform(WindowFamily.self) }
    func testAutomationElement() throws { try conform(AutomationElementFamily.self) }
    func testVisualElement() throws { try conform(VisualElementFamily.self) }
    func testView() throws { try conform(ViewFamily.self) }
    func testLayoutElement() throws { try conform(LayoutElementFamily.self) }
    func testStackElement() throws { try conform(StackElementFamily.self) }
    func testTextInput() throws { try conform(TextInputFamily.self) }
    func testShape() throws { try conform(ShapeFamily.self) }
    func testFilledShape() throws { try conform(FilledShapeFamily.self) }
    func testCorneredShape() throws { try conform(CorneredShapeFamily.self) }
    func testTextualElement() throws { try conform(TextualElementFamily.self) }
    func testTextColorElement() throws { try conform(TextColorElementFamily.self) }
    func testFontElement() throws { try conform(FontElementFamily.self) }
    func testTextAlignmentElement() throws { try conform(TextAlignmentElementFamily.self) }
    func testLineHeightElement() throws { try conform(LineHeightElementFamily.self) }
    func testLetterSpacingElement() throws { try conform(LetterSpacingElementFamily.self) }
    func testTextDecorationsElement() throws { try conform(TextDecorationsElementFamily.self) }
    func testPaddingElement() throws { try conform(PaddingElementFamily.self) }
    func testDividedElement() throws { try conform(DividedElementFamily.self) }
    func testBorderElement() throws { try conform(BorderElementFamily.self) }
    func testContentModeElement() throws { try conform(ContentModeElementFamily.self) }
    func testTintElement() throws { try conform(TintElementFamily.self) }
    func testLanguageElement() throws { try conform(LanguageElementFamily.self) }
    func testPointsShape() throws { try conform(PointsShapeFamily.self) }
    func testLineBreakElement() throws { try conform(LineBreakElementFamily.self) }
    func testPlaceholderElement() throws { try conform(PlaceholderElementFamily.self) }
    func testStyledElement() throws { try conform(StyledElementFamily.self) }
    func testTextElement() throws { try conform(TextElementFamily.self) }
    func testShortcutElement() throws { try conform(ShortcutElementFamily.self) }
    func testIconElement() throws { try conform(IconElementFamily.self) }
    func testBackgroundElement() throws { try conform(BackgroundElementFamily.self) }
    func testEnabledElement() throws { try conform(EnabledElementFamily.self) }
    func testClickElement() throws { try conform(ClickElementFamily.self) }
    func testRangeElement() throws { try conform(RangeElementFamily.self) }
    func testSubmitElement() throws { try conform(SubmitElementFamily.self) }
    func testTextFieldElement() throws { try conform(TextFieldElementFamily.self) }
    func testSessionElement() throws { try conform(SessionElementFamily.self) }
    func testHoverElement() throws { try conform(HoverElementFamily.self) }
    func testPressElement() throws { try conform(PressElementFamily.self) }
    func testPresentedElement() throws { try conform(PresentedElementFamily.self) }
    func testPopupElement() throws { try conform(PopupElementFamily.self) }
    func testToggleElement() throws { try conform(ToggleElementFamily.self) }
    func testChoiceElement() throws { try conform(ChoiceElementFamily.self) }
    func testKeyboardElement() throws { try conform(KeyboardElementFamily.self) }
    func testFocusElement() throws { try conform(FocusElementFamily.self) }
    func testRefreshElement() throws { try conform(RefreshElementFamily.self) }
    func testBarElement() throws { try conform(BarElementFamily.self) }
    func testBarScrollEdgeElement() throws { try conform(BarScrollEdgeElementFamily.self) }
    func testToolbar() throws { try conform(ToolbarFamily.self) }
    func testActionElement() throws { try conform(ActionElementFamily.self) }
    func testButtonMenuElement() throws { try conform(ButtonMenuElementFamily.self) }
    func testTextAndIconElement() throws { try conform(TextAndIconElementFamily.self) }
    func testIconPlacementElement() throws { try conform(IconPlacementElementFamily.self) }
    func testPageElement() throws { try conform(PageElementFamily.self) }
    func testOpenedLinkElement() throws { try conform(OpenedLinkElementFamily.self) }
    func testWindowCloseElement() throws { try conform(WindowCloseElementFamily.self) }

    /// The host tells a window its activity's phase: closing or minimizing anything else is Android's own.
    func testAWindowsPhaseIsTheHostsOwnOnAWindowAlone() {
        onMainActor {
            let driver = AndroidDriver()
            XCTAssertNotNil(driver.byHost("close on Window"))
            XCTAssertNil(driver.byHost("close on Picker"))
            XCTAssertNil(driver.byHost("switchAway on Page"))
        }
    }

    /// The verdicts of a family run in parts, gathered until its last part writes them.
    nonisolated(unsafe) private static var gathered: [String: [HostVerdict]] = [:]

    /// Runs `family` - or `part` of it - on Android Views, and writes its verdicts to its file of Android's marks once
    /// its last part has run. The runner runs a long family in parts, each in a message of the UI thread of its own.
    /// Design: docs/design/platforms/android/conformance.md#a-message-an-item
    func conform(_ family: any ConformanceFamily.Type, part: Conformance.Part = .whole) throws {
        try onMainActor {
            let driver = AndroidDriver()
            let verdicts = Conformance.run(
                family, part: part, on: driver, report: { XCTFail($0.message, file: $0.file, line: $0.line) })
            driver.close()
            let all = (Self.gathered.removeValue(forKey: family.name) ?? []) + verdicts
            guard part.number == part.count else { return Self.gathered[family.name] = all }
            try TestFiles.write(HostVerdict.text(HostVerdict.merged(all)), to: "marks/android/\(family.name).txt")
        }
    }
}
