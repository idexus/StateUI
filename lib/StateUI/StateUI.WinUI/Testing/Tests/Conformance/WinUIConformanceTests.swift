// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
import WinSDK
import Foundation
import XCTest
@testable import StateUIWinUIDriver

/// The conformance suite on WinUI: a family a contract, each one test, its verdicts WinUI's column of the
/// control dictionary.
final class WinUIConformanceTests: XCTestCase {
    override func setUp() {
        onUIThread { WinUIBackends.registered }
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
    func testVisualElement1() { conform(VisualElementFamily.self, part: Conformance.Part(1, of: 18)) }
    func testVisualElement2() { conform(VisualElementFamily.self, part: Conformance.Part(2, of: 18)) }
    func testVisualElement3() { conform(VisualElementFamily.self, part: Conformance.Part(3, of: 18)) }
    func testVisualElement4() { conform(VisualElementFamily.self, part: Conformance.Part(4, of: 18)) }
    func testVisualElement5() { conform(VisualElementFamily.self, part: Conformance.Part(5, of: 18)) }
    func testVisualElement6() { conform(VisualElementFamily.self, part: Conformance.Part(6, of: 18)) }
    func testVisualElement7() { conform(VisualElementFamily.self, part: Conformance.Part(7, of: 18)) }
    func testVisualElement8() { conform(VisualElementFamily.self, part: Conformance.Part(8, of: 18)) }
    func testVisualElement9() { conform(VisualElementFamily.self, part: Conformance.Part(9, of: 18)) }
    func testVisualElement10() { conform(VisualElementFamily.self, part: Conformance.Part(10, of: 18)) }
    func testVisualElement11() { conform(VisualElementFamily.self, part: Conformance.Part(11, of: 18)) }
    func testVisualElement12() { conform(VisualElementFamily.self, part: Conformance.Part(12, of: 18)) }
    func testVisualElement13() { conform(VisualElementFamily.self, part: Conformance.Part(13, of: 18)) }
    func testVisualElement14() { conform(VisualElementFamily.self, part: Conformance.Part(14, of: 18)) }
    func testVisualElement15() { conform(VisualElementFamily.self, part: Conformance.Part(15, of: 18)) }
    func testVisualElement16() { conform(VisualElementFamily.self, part: Conformance.Part(16, of: 18)) }
    func testVisualElement17() { conform(VisualElementFamily.self, part: Conformance.Part(17, of: 18)) }
    func testVisualElement18() { conform(VisualElementFamily.self, part: Conformance.Part(18, of: 18)) }
    func testView1() { conform(ViewFamily.self, part: Conformance.Part(1, of: 28)) }
    func testView2() { conform(ViewFamily.self, part: Conformance.Part(2, of: 28)) }
    func testView3() { conform(ViewFamily.self, part: Conformance.Part(3, of: 28)) }
    func testView4() { conform(ViewFamily.self, part: Conformance.Part(4, of: 28)) }
    func testView5() { conform(ViewFamily.self, part: Conformance.Part(5, of: 28)) }
    func testView6() { conform(ViewFamily.self, part: Conformance.Part(6, of: 28)) }
    func testView7() { conform(ViewFamily.self, part: Conformance.Part(7, of: 28)) }
    func testView8() { conform(ViewFamily.self, part: Conformance.Part(8, of: 28)) }
    func testView9() { conform(ViewFamily.self, part: Conformance.Part(9, of: 28)) }
    func testView10() { conform(ViewFamily.self, part: Conformance.Part(10, of: 28)) }
    func testView11() { conform(ViewFamily.self, part: Conformance.Part(11, of: 28)) }
    func testView12() { conform(ViewFamily.self, part: Conformance.Part(12, of: 28)) }
    func testView13() { conform(ViewFamily.self, part: Conformance.Part(13, of: 28)) }
    func testView14() { conform(ViewFamily.self, part: Conformance.Part(14, of: 28)) }
    func testView15() { conform(ViewFamily.self, part: Conformance.Part(15, of: 28)) }
    func testView16() { conform(ViewFamily.self, part: Conformance.Part(16, of: 28)) }
    func testView17() { conform(ViewFamily.self, part: Conformance.Part(17, of: 28)) }
    func testView18() { conform(ViewFamily.self, part: Conformance.Part(18, of: 28)) }
    func testView19() { conform(ViewFamily.self, part: Conformance.Part(19, of: 28)) }
    func testView20() { conform(ViewFamily.self, part: Conformance.Part(20, of: 28)) }
    func testView21() { conform(ViewFamily.self, part: Conformance.Part(21, of: 28)) }
    func testView22() { conform(ViewFamily.self, part: Conformance.Part(22, of: 28)) }
    func testView23() { conform(ViewFamily.self, part: Conformance.Part(23, of: 28)) }
    func testView24() { conform(ViewFamily.self, part: Conformance.Part(24, of: 28)) }
    func testView25() { conform(ViewFamily.self, part: Conformance.Part(25, of: 28)) }
    func testView26() { conform(ViewFamily.self, part: Conformance.Part(26, of: 28)) }
    func testView27() { conform(ViewFamily.self, part: Conformance.Part(27, of: 28)) }
    func testView28() { conform(ViewFamily.self, part: Conformance.Part(28, of: 28)) }
    func testLayoutElement() { conform(LayoutElementFamily.self) }
    func testStackElement() { conform(StackElementFamily.self) }
    func testTextInput() { conform(TextInputFamily.self) }
    func testShape1() { conform(ShapeFamily.self, part: Conformance.Part(1, of: 2)) }
    func testShape2() { conform(ShapeFamily.self, part: Conformance.Part(2, of: 2)) }
    func testFilledShape() { conform(FilledShapeFamily.self) }
    func testCorneredShape() { conform(CorneredShapeFamily.self) }
    func testTextualElement() { conform(TextualElementFamily.self) }
    func testTextColorElement() { conform(TextColorElementFamily.self) }
    func testFontElement1() { conform(FontElementFamily.self, part: Conformance.Part(1, of: 2)) }
    func testFontElement2() { conform(FontElementFamily.self, part: Conformance.Part(2, of: 2)) }
    func testTextAlignmentElement() { conform(TextAlignmentElementFamily.self) }
    func testLineHeightElement() { conform(LineHeightElementFamily.self) }
    func testLetterSpacingElement() { conform(LetterSpacingElementFamily.self) }
    func testTextDecorationsElement() { conform(TextDecorationsElementFamily.self) }
    func testPaddingElement() { conform(PaddingElementFamily.self) }
    func testDividedElement() { conform(DividedElementFamily.self) }
    func testBorderElement1() { conform(BorderElementFamily.self, part: Conformance.Part(1, of: 2)) }
    func testBorderElement2() { conform(BorderElementFamily.self, part: Conformance.Part(2, of: 2)) }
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
    func testEnabledElement1() { conform(EnabledElementFamily.self, part: Conformance.Part(1, of: 2)) }
    func testEnabledElement2() { conform(EnabledElementFamily.self, part: Conformance.Part(2, of: 2)) }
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
    func testBottomBarElement() { conform(BottomBarElementFamily.self) }
    func testToolbar() { conform(ToolbarFamily.self) }
    func testActionElement() { conform(ActionElementFamily.self) }
    func testButtonMenuElement() { conform(ButtonMenuElementFamily.self) }
    func testTextAndIconElement() { conform(TextAndIconElementFamily.self) }
    func testIconPlacementElement() { conform(IconPlacementElementFamily.self) }
    func testPageElement() { conform(PageElementFamily.self) }
    func testOpenedLinkElement() { conform(OpenedLinkElementFamily.self) }
    func testWindowCloseElement() { conform(WindowCloseElementFamily.self) }

    /// Runs `family` - or `part` of it - on WinUI, and holds its verdicts to its file of WinUI's marks. A test runs
    /// in a process of its own, whose GDI objects - some forty left by every window a case shows - stay well below
    /// the ten thousand a process holds; a family past that runs in more parts.
    /// Design: docs/design/platforms/winui/conformance.md#a-process-a-test
    private func conform(_ family: any ConformanceFamily.Type, part: Conformance.Part = .whole) {
        let file = part == .whole ? family.name : "\(family.name)-\(part.number)"
        guard !WinUIExports.skips(family.name, at: "marks/winui/\(file).txt") else { return }
        let verdicts = onUIThread {
            Conformance.run(
                family, part: part, on: WinUIDriver(), report: { XCTFail($0.message, file: $0.file, line: $0.line) })
        }
        XCTAssertNoThrow(try WinUIExports.hold(
            HostVerdict.text(verdicts, revision: WinUIExports.revision(of: family.name)),
            at: "marks/winui/\(file).txt"))
        XCTAssertLessThan(GetGuiResources(GetCurrentProcess(), DWORD(GR_GDIOBJECTS)), 6_000,
                          "\(family.name) shows too many windows for one process: run it in more parts")
    }
}
