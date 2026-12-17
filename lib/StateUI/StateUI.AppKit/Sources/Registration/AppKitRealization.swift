// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What this host realizes beyond its registry, whose export says the rest - the AppKit column of the control
/// dictionary; a member is recorded once a test of this package covers it.
/// Design: docs/design/contracts/dictionary.md#marks
enum AppKitRealization {
    /// The entries this host realizes none of: those it shows as unsupported, and the parts of one.
    static let unrealized: [any ElementContract.Type] = []

    /// The entries the Mac will not have; none.
    static let notPlanned: [(any ElementContract.Type, reason: String)] = []

    /// The form a toggle takes where it says none: the check box, which a Mac application's forms and settings tick.
    /// Design: docs/design/views/controls.md#a-toggles-form
    static let platformToggle = ToggleForm.checkbox

    /// Why a switch or a check box among views shows no picture.
    static let formsPicture = "A Mac's switch and check box in a view show their words alone: a toggle's picture "
        + "stands on its button, in a menu and on a bar."

    /// Why AppKit's search field takes no outline: it draws its own rounded field, which no outline replaces.
    static let searchFieldsOwnFrame = "AppKit's search field draws its own rounded field, which no outline replaces."

    /// Why a reader's steps reach no element AppKit shows through a view of its own.
    static let ownSteps = "VoiceOver meets AppKit's own view here - a control, a box, a scroller, a map, a page - "
        + "which steps as its own kind does, or not at all; a view StateUI draws takes a reader's steps."

    /// Why no element is pulled to refresh here.
    private static let noPull = "AppKit offers no pull to refresh: a Mac application refreshes by a command - a "
        + "menu item, a toolbar button, ⌘R."

    /// What the language of a branch reaches on AppKit.
    private static let partsStayMet = "Hidden with its contents, AppKit leaves out the control's cell; the parts it "
        + "presents - a slider's value indicator, a stepper's arrows, a picker's own stepper - stay where assistive "
        + "technology meets them."
    private static let wordsAlone = "A text's words carry it for VoiceOver; AppKit gives no other view a language of its own."

    /// Every record, the tiers' first.
    static let records: [HostRecord] = [
        .complete(BottomViewContract.scrollEdge),
        // MARK: Tiers - a member every wearer realizes alike
        .notPlanned(RefreshElementContract.isRefreshEnabled, reason: Self.noPull),
        .notPlanned(RefreshElementContract.isRefreshing, reason: Self.noPull),
        .notPlanned(RefreshElementContract.refreshRequested, reason: Self.noPull),
        .notPlanned(ApplicationContract.useAccentColor,
            reason: "The user's accent stands on the Mac: StateUI does not override it with the application's."),
        .partial(BarElementContract.barBackground,
            missing: "The bars' band is painted under the toolbar's own material: a blur or glass shows its color."),
        .partial(BarScrollEdgeElementContract.barScrollEdge,
                 missing: "No edge: AppKit's toolbar keeps macOS's own edge over what scrolls under it."),
        .notPlanned(BarElementContract.barButtonStyle, reason: "The toolbar's items keep the Mac's own look."),
        .partial(BarElementContract.barForegroundColor,
            missing: "Only the title takes it, over a band painted in a bar color; the toolbar's items keep the system's color."),
        .partial(BarElementContract.barBackground, on: ToolbarContract.self,
            missing: "Its strip's ground is painted: a blur or glass shows its color."),
        .notPlanned(BarElementContract.barForegroundColor, on: ToolbarContract.self,
            reason: "A toolbar holds no title, and its strip's controls keep the system's color."),
        .complete(TextDecorationsElementContract.textDecorations),
        .complete(LineHeightElementContract.lineHeight),
        .complete(ToggleElementContract.isOn, on: MenuToggleContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuItemContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuToggleContract.self),
        .complete(ToggleElementContract.toggled, on: MenuToggleContract.self),
        .complete(ClickElementContract.clicked, on: ActionElementContract.self),
        .complete(IconElementContract.icon, on: MenuItemContract.self),
        .complete(IconElementContract.icon, on: MenuToggleContract.self),
        .complete(ToggleElementContract.offIcon, on: MenuToggleContract.self),
        .complete(IconElementContract.icon, on: ToolbarButtonContract.self),
        .complete(IconElementContract.icon, on: ToolbarToggleContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuItemContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuToggleContract.self),
        .complete(EnabledElementContract.isEnabled, on: ToolbarButtonContract.self),
        .complete(EnabledElementContract.isEnabled, on: ToolbarToggleContract.self),
        .complete(TextElementContract.text, on: MenuItemContract.self),
        .complete(TextElementContract.text, on: MenuToggleContract.self),
        .complete(TextElementContract.text, on: ToolbarButtonContract.self),
        .complete(TextElementContract.text, on: ToolbarToggleContract.self),
        .complete(IconElementContract.icon, on: PageElementContract.self),
        .complete(PageElementContract.title),
        .complete(LayoutElementContract.clipsContent),
        .complete(LayoutElementContract.ignoresSafeArea),
        .partial(VisualElementContract.accessibilityHeading,
            missing: "AppKit marks a heading, not its level: every level is a heading."),
        .partial(VisualElementContract.accessibilityPresence, on: SliderContract.self, missing: Self.partsStayMet),
        .partial(VisualElementContract.accessibilityPresence, on: StepperContract.self, missing: Self.partsStayMet),
        .partial(VisualElementContract.accessibilityPresence, on: DatePickerContract.self, missing: Self.partsStayMet),
        .partial(VisualElementContract.accessibilityPresence, on: TimePickerContract.self, missing: Self.partsStayMet),
        .partial(VisualElementContract.accessibilityPresence, on: PickerContract.self,
            missing: "Hidden with its contents, a segmented picker leaves out its cell; its segments stay where "
            + "assistive technology meets them. A menu or a radio picker leaves everything out."),
        .partial(TextInputContract.inputPurpose,
            missing: "A Mac has no keyboard on the screen: a purpose sets capitals, spell checking, correction, "
            + "prediction and what macOS fills the words in with, no keys."),
        .partial(BackgroundElementContract.background, on: VisualElementContract.self,
            missing: "AppKit paints a color on this view; a brush, a blur and glass are drawn only by a layout, and elsewhere a blur's color stands in."),
        .partial(ViewContract.panTouchCount,
            missing: "The host layer hears a one-finger pan only; any other `panTouchCount` turns the pan off."),
        .complete(VisualElementContract.layoutDirection),
        .partial(LanguageElementContract.language, on: TextContract.self, missing: Self.wordsAlone),
        .partial(LanguageElementContract.language, on: WindowContract.self, missing: Self.wordsAlone),
        .notPlanned(LanguageElementContract.language, reason: "AppKit gives a view no language of its own: VoiceOver reads it in the system's."),
        .complete(StyledElementContract.style, on: VisualElementContract.self),
        .notPlanned(FontElementContract.isFontAutoScalingEnabled,
            reason: "macOS gives an application no text size of the user's to follow."),
        .notPlanned(FontElementContract.isFontAutoScalingEnabled, on: TextSpanContract.self,
            reason: "macOS gives an application no text size of the user's to follow."),

        // MARK: Entries - a control's or a part's own, and where it differs from its tier
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: SpinnerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ButtonContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ColorPickerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: DatePickerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: SeparatorContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ItemsViewContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: MapContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: PickerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ProgressBarContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ScrollViewContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: SearchFieldContract.self, reason: Self.ownSteps),
        .notPlanned(BorderElementContract.shape, on: SearchFieldContract.self, reason: Self.searchFieldsOwnFrame),
        .notPlanned(BorderElementContract.stroke, on: SearchFieldContract.self, reason: Self.searchFieldsOwnFrame),
        .notPlanned(BorderElementContract.lineWidth, on: SearchFieldContract.self, reason: Self.searchFieldsOwnFrame),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: SliderContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: StepperContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ToggleContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: ToolbarContract.self,
            reason: "A reader meets the strip's own controls, each stepping as its kind does: the strip takes no steps."),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: TextEditorContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: TextFieldContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: TimePickerContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityAdjusted, on: WebViewContract.self, reason: Self.ownSteps),
        .notPlanned(VisualElementContract.accessibilityValue, on: SliderContract.self,
            reason: "AppKit's slider says its own number to assistive technology, over any value given."),
        .notPlanned(VisualElementContract.accessibilityValue, on: DatePickerContract.self,
            reason: "AppKit's date picker says its own date to assistive technology, over any value given."),
        .notPlanned(VisualElementContract.accessibilityValue, on: TimePickerContract.self,
            reason: "AppKit's date picker says its own time to assistive technology, over any value given."),
        .partial(SubmitElementContract.submitLabel, on: TextFieldContract.self,
            missing: "The return key's word: a Mac has no keyboard on the screen whose return key says anything; Next "
            + "hands the keyboard on all the same."),
        .partial(SubmitElementContract.submitLabel, on: SearchFieldContract.self,
            missing: "The return key's word: a Mac has no keyboard on the screen whose return key says anything; Next "
            + "hands the keyboard on all the same."),
        .notPlanned(SubmitElementContract.submitLabel, on: ToolbarSearchFieldContract.self,
            reason: "A Mac has no keyboard on the screen whose return key says anything, and the bar's search hands it "
            + "to no next field."),
        .notPlanned(TextFieldElementContract.showsClearButton, on: TextFieldContract.self,
            reason: "AppKit's text field has no button of its own that empties it."),
        .partial(ContentModeElementContract.contentMode, on: ButtonContract.self,
            missing: "AppKit's button has no covering scale: `.fill` fits the icon, as `.fit` does."),
        .complete(ButtonMenuElementContract.menuOpening, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.menuOpening, on: ToolbarButtonContract.self),
        .complete(PaddingElementContract.padding, on: ButtonContract.self),
        .complete(PaddingElementContract.padding, on: ToggleContract.self),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ToolbarButtonContract.self),
        .complete(ButtonContract.role),
        .complete(AutomationElementContract.accessibilityIdentifier, on: TextContract.self),
        .complete(LetterSpacingElementContract.letterSpacing, on: TextContract.self),
        .complete(FontElementContract.fontAttributes, on: TextContract.self),
        .complete(FontElementContract.fontWeight, on: TextContract.self),
        .complete(FontElementContract.textRole, on: TextContract.self),
        .complete(FontElementContract.fontFamily, on: TextContract.self),
        .complete(FontElementContract.fontSize, on: TextContract.self),
        .complete(TextAlignmentElementContract.horizontalTextAlignment, on: TextContract.self),
        .complete(VisualElementContract.ignoresInput, on: TextContract.self),
        .complete(TextContract.isSelectable),
        .complete(LineBreakElementContract.lineBreak, on: TextContract.self),
        .complete(TextContract.maximumLines),
        .complete(PaddingElementContract.padding, on: TextContract.self),
        .complete(TextualElementContract.textCase, on: TextContract.self),
        .complete(TextColorElementContract.textColor, on: TextContract.self),
        .complete(TextContract.verticalTextAlignment),
        .complete(EnabledElementContract.isEnabled, on: MenuContract.self),
        .complete(ChoiceElementContract.options, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuPickerContract.self),
        .complete(MenuPickerContract.optionsVersion),
        .complete(TextElementContract.text, on: MenuHeadingContract.self),
        .partial(ToolbarSpacerContract.width, missing:
            "A window's toolbar keeps its fixed space at its own width; the strip at a page's foot stands it as wide as it says."),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, on: MenuPickerContract.self,
            reason: "A menu holds no group of its items here: each row of the picker is an item of its own, found by its words."),
        .complete(TextElementContract.text, on: MenuContract.self),
        .complete(IconElementContract.icon, on: MenuContract.self),
        .complete(MenuBarContract.order),
        .partial(AutomationElementContract.accessibilityIdentifier, on: MenuItemContract.self,
            missing: "Only an entry of a context menu carries it; an entry the page puts in the menu bar does not."),
        .partial(AutomationElementContract.accessibilityIdentifier, on: MenuToggleContract.self,
            missing: "Only an entry of a context menu carries it; an entry the page puts in the menu bar does not."),
        .complete(ActionElementContract.role, on: MenuItemContract.self),
        .complete(PresentedElementContract.isPresented, on: SheetContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: SheetContract.self),
        .complete(PresentedElementContract.isPresented, on: PopoverContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: PopoverContract.self),
        .complete(AutomationElementContract.accessibilityIdentifier, on: NavigationStackContract.self),
        .complete(NavigationStackContract.popped),
        .complete(PageContract.appearing),
        .complete(PageContract.backButtonTitle),
        .complete(PageContract.disappearing),
        .complete(PageContract.showsBackButton),
        .complete(PageContract.showsCloseButton),
        .complete(PageContract.showsNavigationBar),
        .complete(PageContract.showsTitle),
        .complete(PageContract.titlePosition),
        // A page is no `VisualElement`: it wears `PageElement` alone, so the
        // tier's record about a background does not reach it.
        .complete(BackgroundElementContract.background, on: PageElementContract.self),
        .complete(BackgroundElementContract.background, on: SidebarViewContract.self),
        .complete(OpenedLinkElementContract.linkOpened),
        .complete(WindowCloseElementContract.windowCloseRequested),
        .complete(IconElementContract.icon, on: PageContract.self),
        .complete(PageContract.navigatedFrom),
        .complete(PageContract.navigatedTo),
        .complete(PageContract.navigatingFrom),
        .complete(PageElementContract.title, on: PageContract.self),
        .complete(PickerContract.kind),
        .complete(ToggleContract.kind),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ToggleContract.self),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .switch, reason: Self.formsPicture),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .checkbox, reason: Self.formsPicture),
        .notPlanned(ToggleElementContract.offIcon, where: ToggleContract.kind, is: .switch, reason: Self.formsPicture),
        .notPlanned(ToggleElementContract.offIcon, where: ToggleContract.kind, is: .checkbox, reason: Self.formsPicture),
        .complete(SessionElementContract.activated, on: SceneContract.self),
        .complete(SessionElementContract.deactivated, on: SceneContract.self),
        .complete(SessionElementContract.stopped, on: SceneContract.self),
        .complete(SceneContract.windowClosed),
        .complete(ScrollViewContract.scrollStopped),
        .complete(BackgroundElementContract.background, on: TextSpanContract.self),
        .complete(FontElementContract.fontAttributes, on: TextSpanContract.self),
        .complete(FontElementContract.fontWeight, on: TextSpanContract.self),
        .complete(FontElementContract.textRole, on: TextSpanContract.self),
        .complete(FontElementContract.fontFamily, on: TextSpanContract.self),
        .complete(FontElementContract.fontSize, on: TextSpanContract.self),
        .complete(TextElementContract.text, on: TextSpanContract.self),
        .complete(TextualElementContract.textCase, on: TextSpanContract.self),
        .complete(TextColorElementContract.textColor, on: TextSpanContract.self),
        .complete(TextDecorationsElementContract.textDecorations, on: TextSpanContract.self),
        .complete(LetterSpacingElementContract.letterSpacing, on: TextSpanContract.self),
        .complete(SidebarViewContract.showsSidebarChanged),
        .complete(SidebarViewContract.showsSidebarToggle),
        .complete(SidebarViewContract.sidebarOverlays),
        .notPlanned(SidebarViewContract.sidebarOverlayBackground,
            reason: "A Mac sidebar always stands beside the detail: a window too narrow for both hides it."),
        .complete(AutomationElementContract.accessibilityIdentifier, on: TabViewContract.self),
        .complete(TabViewContract.selectedTab),
        .complete(TabViewContract.selectedTabChanged),
        .complete(TabViewContract.tabShownInstead),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarButtonContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarToggleContract.self),
        .partial(TextAndIconElementContract.shows, on: ToolbarButtonContract.self,
            missing: "A Mac shows a toolbar's words beside its pictures as its user sets the whole toolbar, not item by item."),
        .partial(TextAndIconElementContract.shows, on: ToolbarToggleContract.self,
            missing: "A Mac shows a toolbar's words beside its pictures as its user sets the whole toolbar, not item by item."),
        .complete(ToggleElementContract.isOn, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.offIcon, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.toggled, on: ToolbarToggleContract.self),
        .complete(ViewContract.layoutBody),
        .complete(IconElementContract.icon, on: ToolbarLabelContract.self),
        .complete(TextElementContract.text, on: ToolbarLabelContract.self),
        .unrealized(AutomationElementContract.accessibilityIdentifier, on: ToolbarButtonContract.self,
            why: "An NSToolbarItem holds no accessibility identifier."),
        .unrealized(AutomationElementContract.accessibilityIdentifier, on: ToolbarToggleContract.self,
            why: "An NSToolbarItem holds no accessibility identifier."),
        .unrealized(AutomationElementContract.accessibilityIdentifier, on: ToolbarLabelContract.self,
            why: "An NSToolbarItem holds no accessibility identifier."),
        .complete(ToolbarGroupContract.barEdge),
        .complete(ToolbarGroupContract.order),
        .complete(ToolbarGroupContract.pane),
        .complete(ToolbarGroupContract.hidesWithSidebar),
        .complete(EnabledElementContract.isEnabled, on: ToolbarGroupContract.self),
        .complete(ToolbarGroupContract.position),
        .notPlanned(ToolbarGroupContract.standsAlone,
            reason: "The Mac's toolbar draws every group on a glass of its own, a lone item's too."),
        .complete(SessionElementContract.activated, on: WindowContract.self),
        .partial(BackgroundElementContract.background, on: WindowContract.self, missing: "A window's glass is drawn as the blur as clear as it is."),
        .complete(WindowContract.closeRequested),
        .complete(WindowContract.created),
        .notPlanned(WindowContract.keyboardVisibilityChanged, reason: "This host does not receive on-screen keyboard occlusion for its windows."),
        .complete(SessionElementContract.deactivated, on: WindowContract.self),
        .complete(WindowContract.destroying),
        .complete(WindowContract.floatsOnTop),
        .complete(WindowContract.height),
        .complete(WindowContract.hidesWhenInactive),
        .complete(WindowContract.isMaximizable),
        .complete(WindowContract.isMinimizable),
        .complete(WindowContract.maximumHeight),
        .complete(WindowContract.maximumWidth),
        .complete(WindowContract.minimumHeight),
        .complete(WindowContract.minimumWidth),
        .complete(SessionElementContract.stopped, on: WindowContract.self),
        .complete(WindowContract.title),
        .complete(WindowContract.width),
        .complete(WindowContract.windowKind),
        .complete(WindowContract.windowValue),
        .complete(WindowContract.x),
        .complete(WindowContract.y),
        .complete(BackgroundElementContract.background, on: GridContract.self),
        .complete(BorderElementContract.shape, on: GridContract.self),
        .complete(BorderElementContract.lineWidth, on: GridContract.self),
        .complete(BorderElementContract.stroke, on: GridContract.self),
        .complete(BackgroundElementContract.background, on: SplitViewContract.self),
        .complete(BorderElementContract.shape, on: SplitViewContract.self),
        .complete(BorderElementContract.lineWidth, on: SplitViewContract.self),
        .complete(BorderElementContract.stroke, on: SplitViewContract.self),
        .complete(BackgroundElementContract.background, on: StackContract.self),
        .complete(BorderElementContract.shape, on: StackContract.self),
        .complete(BorderElementContract.lineWidth, on: StackContract.self),
        .complete(BorderElementContract.stroke, on: StackContract.self),
        .complete(BackgroundElementContract.background, on: ZStackContract.self),
        .complete(BorderElementContract.shape, on: ZStackContract.self),
        .complete(BorderElementContract.lineWidth, on: ZStackContract.self),
        .complete(BorderElementContract.stroke, on: ZStackContract.self),
        .partial(BorderElementContract.stroke, on: ScrollViewContract.self,
            missing: "AppKit outlines a scroller in one color: a gradient draws none."),
        .complete(AutomationElementContract.accessibilityIdentifier, on: ZStackContract.self),
        .complete(VisualElementContract.ignoresInput, on: ZStackContract.self),
        .complete(PaddingElementContract.padding, on: ZStackContract.self),
        .complete(ZStackContract.localDropScope),
        .complete(ZStackContract.localDropUpdated),
        .complete(BackgroundElementContract.background, on: SurfaceContract.self),
        .complete(BorderElementContract.shape, on: SurfaceContract.self),
        .complete(BorderElementContract.lineWidth, on: SurfaceContract.self),
        .complete(BorderElementContract.stroke, on: SurfaceContract.self),
        .complete(AutomationElementContract.accessibilityIdentifier, on: SurfaceContract.self),
        .complete(VisualElementContract.ignoresInput, on: SurfaceContract.self),
        .complete(BackgroundElementContract.background, on: SpacerContract.self),
        .complete(BorderElementContract.shape, on: SpacerContract.self),
        .complete(BorderElementContract.lineWidth, on: SpacerContract.self),
        .complete(BorderElementContract.stroke, on: SpacerContract.self),
        .complete(AutomationElementContract.accessibilityIdentifier, on: SpacerContract.self),
        .complete(VisualElementContract.ignoresInput, on: SpacerContract.self),
        .complete(BackgroundElementContract.background, on: LayoutContract.self),
        .complete(BorderElementContract.shape, on: LayoutContract.self),
        .complete(BorderElementContract.lineWidth, on: LayoutContract.self),
        .complete(BorderElementContract.stroke, on: LayoutContract.self),
        .complete(AutomationElementContract.accessibilityIdentifier, on: LayoutContract.self),
        .complete(VisualElementContract.ignoresInput, on: LayoutContract.self),
        .complete(LayoutContract.itemDismissed),
        .complete(LayoutContract.itemDragUpdated),
        .complete(LayoutContract.settled),
        .notPlanned(TintElementContract.tint, on: SpinnerContract.self, reason: accentColored),
        .notPlanned(TintElementContract.tint, on: ProgressBarContract.self, reason: accentColored),
        .notPlanned(TintElementContract.tint, where: ToggleContract.kind, is: .switch,
                    reason: "AppKit draws the switch in the accent color the user chooses; the check box takes a tint."),
        .notPlanned(IconPlacementElementContract.iconSpacing,
            reason: "AppKit's button stands its picture at its own gap from the words: it takes no other."),
    ] + dayPickers + HostRecord.layout + HostRecord.layoutBodies
        // A Mac's button takes no gap either: the tier's record speaks for every form, in one reason.
        + HostRecord.toggleButtonsOwn(notPlanned: "A Mac's switch and check box draw their own control: neither "
            + "stands in a box or beside a picture as a toggle's button does.")
            .filter { $0.member != IconPlacementElementContract.iconSpacing.name }
        + HostRecord.barItemLook(notPlanned: "The Mac's toolbar draws its items in the Mac's own look.")

    /// Why a spinner and a progress bar take no color of their own.
    private static let accentColored = "AppKit draws it in the accent color the user chooses: it takes none of its own."

    /// What a day's and a time's picker holds none of.
    private static let dayPickers: [HostRecord] = {
        let opens = "AppKit's date picker opens no calendar for the program, nor says when the user opens one."
        let opening: [any ContractMember] = [
            PopupElementContract.isOpen, PopupElementContract.opened, PopupElementContract.closed,
        ]
        let pickers: [any Contract.Type] = [DatePickerContract.self, TimePickerContract.self]
        let written = "AppKit's date picker writes its day and time in the user's own way, whatever form is asked."
        return pickers.flatMap { picker in
            opening.map { member -> HostRecord in .notPlanned(member, on: picker, reason: opens) }
        } + [
            .notPlanned(DatePickerContract.format, reason: written), .notPlanned(TimePickerContract.format, reason: written),
        ]
    }()

    /// What AppKit's registry says it realizes: the export's content.
    @MainActor static var declaration: HostDeclaration {
        let registry = AppKitRegistrations.registry
        return HostDeclaration(
            realization: registry.realization, shared: registry.sharedNames,
            acts: AppKitRegistrations.acts.map(\.name))
    }

    /// What AppKit realizes, member by member: these records before what its registry says.
    @MainActor static var register: HostRegister {
        HostRegister(records: records, unrealized: unrealized, notPlanned: notPlanned).and(declaration)
    }
}
