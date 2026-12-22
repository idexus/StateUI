// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Every contract the library declares, the tiers first - what the guards
/// holding the contracts read, and what the tables derived from them are
/// built out of.
/// Design: docs/design/contracts/README.md#the-contracts-of-the-library
@_spi(Host) public enum LibraryContracts {
    /// The tiers, in the dictionary's order.
    public static let tiers: [any Tier.Type] = [
        AutomationElementContract.self,
        VisualElementContract.self,
        ViewContract.self,
        LayoutElementContract.self,
        StackElementContract.self,
        TextInputContract.self,
        ShapeContract.self,
        FilledShapeContract.self,
        CorneredShapeContract.self,
        TextualElementContract.self,
        PointsShapeContract.self,
        LineBreakElementContract.self,
        PlaceholderElementContract.self,
        StyledElementContract.self,
        TextElementContract.self,
        ShortcutElementContract.self,
        IconElementContract.self,
        BackgroundElementContract.self,
        EnabledElementContract.self,
        ClickElementContract.self,
        RangeElementContract.self,
        SubmitElementContract.self,
        TextFieldElementContract.self,
        SessionElementContract.self,
        HoverElementContract.self,
        PressElementContract.self,
        ControlContentElementContract.self,
        PresentedElementContract.self,
        PopupElementContract.self,
        ToggleElementContract.self,
        ChoiceElementContract.self,
        TextColorElementContract.self,
        FontElementContract.self,
        TextAlignmentElementContract.self,
        LineHeightElementContract.self,
        LetterSpacingElementContract.self,
        TextDecorationsElementContract.self,
        PaddingElementContract.self,
        BorderElementContract.self,
        SafeAreaElementContract.self,
        DividedElementContract.self,
        ContentModeElementContract.self,
        TintElementContract.self,
        LanguageElementContract.self,
        KeyboardElementContract.self,
        FocusElementContract.self,
        RefreshElementContract.self,
        BarElementContract.self,
        BarScrollEdgeElementContract.self,
        ActionElementContract.self,
        ButtonMenuElementContract.self,
        TextAndIconElementContract.self,
        IconPlacementElementContract.self,
        PageElementContract.self,
        OpenedLinkElementContract.self,
        WindowCloseElementContract.self,
    ]

    /// Every element: one contract per node type the library declares.
    public static let elements: [any ElementContract.Type] = [
        SpinnerContract.self, AnchorContract.self, ApplicationContract.self, BottomViewContract.self,
        SafeAreaInsetContract.self, ScrollEdgeContract.self,
        ButtonContract.self, ButtonMenuContract.self, CanvasContract.self, CapsuleContract.self,
        ColorPickerContract.self, ContextMenuContract.self, DatePickerContract.self,
        EllipseContract.self, SurfaceContract.self, GridContract.self, ImageContract.self,
        ItemsViewContract.self,
        TextContract.self,
        LayoutContract.self, LineContract.self, MapContract.self, MenuBarContract.self,
        MenuContract.self, MenuItemContract.self, MenuToggleContract.self, MenuPickerContract.self, MenuHeadingContract.self, MenuSeparatorContract.self, SeparatorContract.self,
        NavigationStackContract.self, OverlayContract.self, PageContract.self, PathContract.self,
        PickerContract.self, PopoverContract.self, SheetContract.self, MapMarkerContract.self, PolygonContract.self,
        PolylineContract.self,
        ProgressBarContract.self,
        RectangleContract.self, SceneContract.self, ScrollViewContract.self,
        SearchFieldContract.self, SliderContract.self, SpacerContract.self, TextSpanContract.self,
        TextSpansContract.self, SidebarViewContract.self, StepperContract.self, ToggleContract.self,
        TabViewContract.self, TextEditorContract.self, TextFieldContract.self, TimePickerContract.self,
        ControlContentContract.self, ToolbarContract.self, ToolbarButtonContract.self, ToolbarGroupContract.self,
        ToolbarLabelContract.self,
        ToolbarSearchFieldContract.self, ToolbarSpacerContract.self, ToolbarToggleContract.self,
        SplitDividerContract.self, SplitViewContract.self, StackContract.self, WebViewContract.self,
        WindowContract.self, ZStackContract.self,
    ]

    /// Every contract.
    static let all: [any Contract.Type] = tiers + elements.map { $0 as any Contract.Type }

    /// Every property's facts, by the key it crosses under - what the differ
    /// asks of a property it holds only a token for.
    /// Design: docs/design/contracts/member-facts.md#one-key-one-set-of-facts
    static let facts: [PropertyKey: MemberFacts] = {
        var facts: [PropertyKey: MemberFacts] = [:]

        for contract in all {
            for case let member as any PropertyMember in contract.members {
                facts[PropertyKey(key: member.memberKey)] = member.facts
            }
        }

        return facts
    }()
}

extension LibraryContracts {
    /// The properties another value of which makes the element anew, in their names' order.
    /// Design: docs/design/core/identity-and-diffing.md#another-kind-of-view
    static let remaking: [PropertyKey] = facts.filter { $0.value.remakes }.keys.sorted()
}

extension PropertyKey {
    /// What the members of this name say: whether a change animates, whether a
    /// lost value is cleared, which of a view's values it is. A name no library
    /// contract declares - an application's own - animates, is cleared, and
    /// says nothing of its group.
    var facts: MemberFacts {
        LibraryContracts.facts[self] ?? .undeclared
    }
}
