// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple

/// What this host realizes beyond its registry, whose export says the rest - the UIKit column of the control
/// dictionary; a member is recorded once a test of this package covers it.
/// Design: docs/design/contracts/dictionary.md#marks
enum UIKitRealization {
    /// The entries this host realizes none of yet: it shows each one's name in red where it belongs.
    static let unrealized: [any ElementContract.Type] = []

    /// The entries an iPhone and an iPad will not have; none.
    static let notPlanned: [(any ElementContract.Type, reason: String)] = []

    /// Why a reader's steps reach no element UIKit shows through a view of its own.
    static let ownSteps = "VoiceOver meets UIKit's own view here - a control, a list, a map, a page - which steps "
        + "as its own kind does, or not at all; a view StateUI draws takes a reader's steps."

    /// What UIKit's glass cannot be, as it is shaped by its corners alone.
    private static let ovalGlass = "UIKit's glass is shaped by its corners alone: an oval of two lengths stands on "
        + "the blur as clear as the glass is."

    /// Why a switch or a check box among views shows no picture.
    static let formsPicture = "UIKit's switch and check box in a view show their words alone: a toggle's picture "
        + "stands on its button, in a menu and on a bar."

    /// The form a toggle takes where it says none: the switch, which iOS's settings slide.
    /// Design: docs/design/views/controls.md#a-toggles-form
    static let platformToggle = ToggleForm.switch


    /// Why a picker's popup is not realized: the system opens it.
    private static let opensByItself = "The system opens a picker's popup under the finger; the host neither opens it nor hears it."

    /// Every record, beside what the registry's export says.
    static let records: [HostRecord] = [
        // MARK: Tiers - a member every wearer realizes alike
        .complete(BarElementContract.barBackground),
        .notPlanned(BarElementContract.barButtonStyle, reason: "The bar's buttons keep iOS's own look."),
        .partial(BarElementContract.barButtonStyle, on: ToolbarContract.self, supporting: [.automatic, .plain, .glass],
            missing: "Inline toolbars support plain and shared glass. The rounded style uses UIKit’s standard appearance."),
        .complete(BarElementContract.barForegroundColor),
        .unrealized(PopupElementContract.isOpen, on: DatePickerContract.self, why: opensByItself),
        .unrealized(PopupElementContract.opened, on: DatePickerContract.self, why: opensByItself),
        .unrealized(PopupElementContract.closed, on: DatePickerContract.self, why: opensByItself),
        .unrealized(PopupElementContract.isOpen, on: TimePickerContract.self, why: opensByItself),
        .unrealized(PopupElementContract.opened, on: TimePickerContract.self, why: opensByItself),
        .unrealized(PopupElementContract.closed, on: TimePickerContract.self, why: opensByItself),
        .unrealized(PopupElementContract.isOpen, on: PickerContract.self, why: opensByItself),
        .unrealized(PopupElementContract.opened, on: PickerContract.self, why: opensByItself),
        .unrealized(PopupElementContract.closed, on: PickerContract.self, why: opensByItself),
        .complete(ShortcutElementContract.keyboardShortcut, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.menuOpening, on: ButtonContract.self),
        .partial(ButtonMenuElementContract.menuOpening, on: ToolbarButtonContract.self,
            missing: "UIKit's bar offers no arrow part: a split bar button opens its menu on a long press."),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ButtonContract.self),
        .notPlanned(ButtonMenuElementContract.showsMenuArrow, on: ToolbarButtonContract.self,
            reason: "A UIKit bar button shows no arrow: its menu opens from its tap or its long press."),
        .complete(ButtonContract.role),
        .complete(ToggleElementContract.isOn, on: MenuToggleContract.self),
        .partial(ShortcutElementContract.keyboardShortcut, on: MenuItemContract.self,
            missing: "UIKit shows a shortcut in the main menu alone, none in a context menu."),
        .partial(ShortcutElementContract.keyboardShortcut, on: MenuToggleContract.self,
            missing: "UIKit shows a shortcut in the main menu alone, none in a context menu."),
        .complete(ToggleElementContract.toggled, on: MenuToggleContract.self),
        .complete(ClickElementContract.clicked, on: ActionElementContract.self),
        .complete(IconElementContract.icon, on: MenuItemContract.self),
        .complete(IconElementContract.icon, on: MenuToggleContract.self),
        .complete(ToggleElementContract.offIcon, on: MenuToggleContract.self),
        .complete(IconElementContract.icon, on: ToolbarButtonContract.self),
        .complete(IconElementContract.icon, on: ToolbarToggleContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuItemContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuToggleContract.self),
        .complete(ChoiceElementContract.options, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.icons, on: MenuPickerContract.self),
        .notPlanned(PickerContract.iconSides, where: PickerContract.kind, is: .segmented,
            reason: "UIKit's segment draws words or a picture, never both."),
        .notPlanned(PickerContract.iconSides, where: PickerContract.kind, is: .tabBar,
            reason: "UIKit's tab bar places a tab's picture itself: over its words, and before them where the bar is wide."),
        .complete(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.optionsVersion, on: MenuPickerContract.self),
        .partial(ToolbarSpacerContract.width, missing:
            "A navigation bar keeps its own room between its items: room stands on the bar at a page's foot."),
        .partial(TextElementContract.text, on: MenuHeadingContract.self,
            missing: "The iPad's menu bar shows no section's words - iPadOS draws no inline menu's title there - so a heading stands as its section's line; a context menu and a button's show them."),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, on: MenuPickerContract.self,
            reason: "A menu holds no group of its items here: each row of the picker is an item of its own, found by its words."),
        .complete(EnabledElementContract.isEnabled, on: ToolbarButtonContract.self),
        .complete(EnabledElementContract.isEnabled, on: ToolbarToggleContract.self),
        .complete(TextElementContract.text, on: MenuItemContract.self),
        .complete(TextElementContract.text, on: MenuToggleContract.self),
        .complete(TextElementContract.text, on: ToolbarButtonContract.self),
        .complete(TextElementContract.text, on: ToolbarToggleContract.self),
        .complete(IconElementContract.icon, on: PageElementContract.self),
        .complete(PageElementContract.title),
        .partial(VisualElementContract.accessibilityHeading,
            missing: "UIKit marks a heading, not its level: every level is a heading."),
        .partial(FilledShapeContract.fill, missing: "UIKit's glass is shaped by its corners alone: an oval of two "
            + "lengths, a figure of its own and a turned one are made of the blur as clear as the glass is."),
        .partial(BackgroundElementContract.background, on: VisualElementContract.self,
            missing: "UIKit paints a color on this view; a brush, a blur and glass are drawn only by a layout, and elsewhere a blur's color stands in."),
        .complete(VisualElementContract.ignoresInput),
        .complete(VisualElementContract.layoutDirection),
        .complete(StyledElementContract.style, on: VisualElementContract.self),

        // MARK: Entries - a control's or a part's own
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: SpinnerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ToolbarContract.self,
            reason: "A reader meets the bar's own buttons, each stepping as its kind does: the bar takes no steps."),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ButtonContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ColorPickerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: DatePickerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: SeparatorContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ItemsViewContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: MapContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: PickerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ProgressBarContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: SearchFieldContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: SliderContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: StepperContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ToggleContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: TextEditorContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: TextFieldContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: TimePickerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: WebViewContract.self, reason: Self.ownSteps),
        .complete(PresentedElementContract.isPresented, on: PopoverContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: PopoverContract.self),
        .complete(BackgroundElementContract.background, on: ButtonContract.self),
        .notPlanned(BackgroundElementContract.background, on: DatePickerContract.self,
            reason: "UIKit's date picker keeps no background color: one written reads back as none."),
        .partial(BackgroundElementContract.background, on: GridContract.self, missing: Self.ovalGlass),
        .partial(BackgroundElementContract.background, on: StackContract.self, missing: Self.ovalGlass),
        .partial(BackgroundElementContract.background, on: ScrollViewContract.self, missing: Self.ovalGlass),
        .complete(BackgroundElementContract.background, on: TextContract.self),
        .notPlanned(BackgroundElementContract.background, on: TimePickerContract.self,
            reason: "UIKit's time picker keeps no background color: one written reads back as none."),
        .partial(BackgroundElementContract.background, on: ZStackContract.self, missing: Self.ovalGlass),
        .partial(BackgroundElementContract.background, on: SurfaceContract.self, missing: Self.ovalGlass),
        .partial(BackgroundElementContract.background, on: SpacerContract.self, missing: Self.ovalGlass),
        .partial(BackgroundElementContract.background, on: LayoutContract.self, missing: Self.ovalGlass),
        .complete(LayoutContract.itemDismissed),
        .complete(LayoutContract.itemDragUpdated),
        .complete(LayoutContract.settled),
        .partial(EnabledElementContract.isEnabled, on: MenuContract.self, missing: "UIKit holds no menu out of reach itself: each of its entries is."),
        .complete(SafeAreaElementContract.ignoresSafeArea),
        .notPlanned(ViewContract.takesOneTapPerRun,
            reason: "A touch's tap starts its own run: every tap on the view is one, as UIKit performs a list item's action on every tap."),
        .partial(ViewContract.panTouchCount,
            missing: "The host layer hears a one-finger pan only; any other `panTouchCount` turns the pan off."),
        .complete(TextElementContract.text, on: MenuContract.self),
        .complete(IconElementContract.icon, on: MenuContract.self),
        .complete(MenuBarContract.order),
        .complete(PresentedElementContract.isPresented, on: SheetContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: SheetContract.self),
        .complete(ActionElementContract.role, on: MenuItemContract.self),
        .complete(NavigationStackContract.popped),
        .complete(PageContract.appearing),
        .complete(PageContract.backButtonTitle),
        .complete(LanguageElementContract.language),
        .complete(BackgroundElementContract.background, on: PageElementContract.self),
        .complete(BackgroundElementContract.background, on: SidebarViewContract.self),
        .complete(OpenedLinkElementContract.linkOpened),
        .complete(WindowCloseElementContract.windowCloseRequested),
        .complete(PageContract.disappearing),
        .complete(PageContract.showsBackButton),
        .complete(PageContract.showsCloseButton),
        .complete(PageContract.showsNavigationBar),
        .complete(PageContract.showsTitle),
        .complete(PageContract.titlePosition),
        .complete(IconElementContract.icon, on: PageContract.self),
        .complete(PageContract.navigatedFrom),
        .complete(PageContract.navigatedTo),
        .complete(PageElementContract.title, on: PageContract.self),
        .complete(ToggleContract.kind),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ToggleContract.self),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .switch, reason: Self.formsPicture),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .checkbox, reason: Self.formsPicture),
        .notPlanned(ToggleElementContract.offIcon, where: ToggleContract.kind, is: .switch, reason: Self.formsPicture),
        .notPlanned(ToggleElementContract.offIcon, where: ToggleContract.kind, is: .checkbox, reason: Self.formsPicture),
        .partial(PickerContract.kind,
            missing: "UIKit has no radio buttons: `.radio` is a column of its buttons, "
            + "each marked by a filled or an empty circle."),
        .partial(TextAndIconElementContract.shows, on: PickerContract.self,
            missing: "UIKit's segment draws words or a picture, never both: asked for both, `.segmented` shows the words."),
        .complete(SessionElementContract.activated, on: SceneContract.self),
        .complete(SessionElementContract.deactivated, on: SceneContract.self),
        .complete(SessionElementContract.stopped, on: SceneContract.self),
        .complete(SceneContract.windowClosed),
        .complete(TextContract.isSelectable),
        .complete(BackgroundElementContract.background, on: TextSpanContract.self),
        .complete(FontElementContract.fontAttributes, on: TextSpanContract.self),
        .complete(FontElementContract.fontWeight, on: TextSpanContract.self),
        .complete(FontElementContract.textRole, on: TextSpanContract.self),
        .complete(FontElementContract.fontFamily, on: TextSpanContract.self),
        .complete(FontElementContract.fontSize, on: TextSpanContract.self),
        .complete(FontElementContract.isFontAutoScalingEnabled, on: TextSpanContract.self),
        .complete(TextElementContract.text, on: TextSpanContract.self),
        .complete(TextualElementContract.textCase, on: TextSpanContract.self),
        .complete(TextColorElementContract.textColor, on: TextSpanContract.self),
        .complete(TextDecorationsElementContract.textDecorations, on: TextSpanContract.self),
        .complete(LetterSpacingElementContract.letterSpacing, on: TextSpanContract.self),
        .complete(SidebarViewContract.showsSidebar),
        .complete(SidebarViewContract.showsSidebarChanged),
        .complete(SidebarViewContract.showsSidebarToggle),
        .complete(SidebarViewContract.sidebarBackground),
        .complete(SidebarViewContract.sidebarOverlayBackground),
        .complete(SidebarViewContract.sidebarOverlays),
        .complete(TabViewContract.selectedTab),
        .complete(TabViewContract.selectedTabChanged),
        .complete(TabViewContract.tabShownInstead),
        .complete(ActionElementContract.role, on: ToolbarButtonContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarButtonContract.self),
        .partial(TextAndIconElementContract.shows, on: ToolbarButtonContract.self,
            missing: "A UIKit bar button shows its picture or its words, never both."),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.isOn, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.offIcon, on: ToolbarToggleContract.self),
        .partial(TextAndIconElementContract.shows, on: ToolbarToggleContract.self,
            missing: "A UIKit bar button shows its picture or its words, never both."),
        .complete(ToggleElementContract.toggled, on: ToolbarToggleContract.self),
        .complete(ViewContract.layoutBody),
        .complete(IconElementContract.icon, on: ToolbarLabelContract.self),
        .complete(TextElementContract.text, on: ToolbarLabelContract.self),
        .complete(ToolbarGroupContract.barEdge),
        .complete(ToolbarSearchFieldContract.collapses),
        .complete(ToolbarGroupContract.order),
        .complete(ToolbarGroupContract.pane),
        .complete(ToolbarGroupContract.hidesWithSidebar),
        .complete(EnabledElementContract.isEnabled, on: ToolbarGroupContract.self),
        .complete(ToolbarGroupContract.position),
        .notPlanned(ToolbarGroupContract.standsAlone,
            reason: "UIKit's bar draws every group on a glass of its own, a lone item's too."),
        .notPlanned(VisualElementContract.tooltip,
            reason: "UIKit shows a tool tip on the Mac and on visionOS only: an iPhone and an iPad show none."),
        .complete(SessionElementContract.activated, on: WindowContract.self),
        .notPlanned(WindowContract.closeRequested,
            reason: "UIKit says a window's scene was closed only once it is gone, with no way to keep it: a page is asked by a program's close alone."),
        .complete(WindowContract.created),
        .complete(WindowContract.keyboardVisibilityChanged),
        .complete(SessionElementContract.deactivated, on: WindowContract.self),
        .complete(WindowContract.destroying),
        .notPlanned(WindowContract.floatsOnTop,
            reason: "iPadOS stacks its windows itself: UIKit keeps none above the others."),
        .notPlanned(WindowContract.height, reason: Self.sizedBySystem),
        .notPlanned(WindowContract.hidesWhenInactive,
            reason: "iPadOS shows an application's windows itself: UIKit hides none while another is in front."),
        .notPlanned(WindowContract.isMaximizable,
            reason: "Any iPadOS window may fill the screen: UIKit keeps none from it."),
        .notPlanned(WindowContract.isMinimizable,
            reason: "Any iPadOS window may be put away: UIKit keeps none from it."),
        .partial(BackgroundElementContract.background, on: WindowContract.self,
            missing: "iPadOS draws an application's window opaque: a blur or glass shows its color."),
        .complete(SessionElementContract.stopped, on: WindowContract.self),
        .complete(WindowContract.title),
        .notPlanned(WindowContract.width, reason: Self.sizedBySystem),
        .notPlanned(WindowContract.x, reason: Self.placedBySystem),
        .notPlanned(WindowContract.y, reason: Self.placedBySystem),
    ] + pickerWords + HostRecord.layout + HostRecord.layoutBodies + HostRecord.safeAreaInset
        + HostRecord.scrollEdge()
        + HostRecord.barItemLook(notPlanned: "A bar's items stand in the system's own look.")
        + HostRecord.toggleButtonsOwn(notPlanned: "UIKit's switch and check box draw their own control: neither "
            + "stands in a box or beside a picture as a toggle's button does.")

    /// Why a window takes no size: the user's hand gives it, and a scene asks only for orientations.
    private static let sizedBySystem =
        "iPadOS sizes its windows itself - the user drags a corner: a UIKit scene asks for no size."

    /// Why a window takes no place.
    private static let placedBySystem = "iPadOS places its windows itself: a UIKit scene asks for no place."

    /// The words of a day's and a time's picker, which UIKit draws in its own look.
    private static let pickerWords: [HostRecord] = {
        let pickers: [any ElementContract.Type] = [DatePickerContract.self, TimePickerContract.self]
        let words: [any ContractMember] = [
            FontElementContract.fontAttributes, FontElementContract.fontFamily, FontElementContract.fontSize,
            FontElementContract.fontWeight, TextColorElementContract.textColor, FontElementContract.textRole,
        ]
        return pickers.flatMap { picker -> [HostRecord] in
            words.map { member -> HostRecord in
                .notPlanned(member, on: picker,
                    reason: "UIKit's date picker draws its words in its own font and color: it takes neither.")
            } + [
                .notPlanned(FontElementContract.isFontAutoScalingEnabled, on: picker,
                    reason: "UIKit's date picker draws its words in its own font, which follows the user's text size always."),
            ]
        }
    }()

    /// What UIKit's registry says it realizes: the export's content.
    @MainActor static var declaration: HostDeclaration {
        let registry = UIKitRegistrations.registry
        return HostDeclaration(
            realization: registry.realization, shared: registry.sharedNames,
            acts: (HostActs.performed + HostActs.files + HostActs.network + WebKitView.acts
                + UIKitRegistrations.itemsActs + [MapContract.moveToRegion]).map(\.name))
    }

    /// What UIKit realizes, member by member: these records before what its registry says.
    @MainActor static var register: HostRegister {
        HostRegister(records: records, unrealized: unrealized, notPlanned: notPlanned).and(declaration)
    }
}
#endif
