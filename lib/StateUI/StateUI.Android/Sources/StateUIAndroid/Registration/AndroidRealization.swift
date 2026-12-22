// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What this host realizes beyond its registry, whose export says the rest - the Android Views column of the control
/// dictionary; a member is recorded once a test of this package covers it.
/// Design: docs/design/contracts/dictionary.md#marks
enum AndroidRealization {
    /// The form a toggle takes where it says none: the switch, which Android's settings slide.
    /// Design: docs/design/views/controls.md#a-toggles-form
    static let platformToggle = ToggleForm.switch

    /// Why a switch or a check box among views shows no picture.
    static let formsPicture = "Android's switch and check box in a view show their words alone: a toggle's picture "
        + "stands on its button and on a bar."

    /// The entries this host realizes none of: those it shows as unsupported, and the parts of one.
    static let unrealized: [any ElementContract.Type] = []

    /// The entries this host leaves to the application, which registers its own control for each: the platform has
    /// no map of its own, and a map needs a provider and its key.
    static let byApplication: [any ElementContract.Type] = [MapContract.self, MapMarkerContract.self]

    /// What the running host realizes none of: what it never makes, and what it leaves to the application.
    static var unmade: [any ElementContract.Type] {
        unrealized + byApplication
    }

    /// The entries a phone will not have: what Android has no control of its own for.
    static let notPlanned: [(any ElementContract.Type, reason: String)] = [
        (ToolbarSpacerContract.self, reason: "Android's toolbar packs its actions at its end: it keeps no room among them."),
        (ColorPickerContract.self,
         reason: "Android has no color picker of its own: neither the platform nor its own libraries offer one."),
    ]

    /// What of an inset Android leaves out: one an arrangement holds as its own.
    private static let arrangementsInset = "An arrangement's own inset - one written on a stack, tabs or a sidebar "
        + "view - is kept the arrangement's and stands nowhere on the screen."

    /// Every record, the tiers' first.
    static let records: [HostRecord] = [
        .partial(SafeAreaInsetContract.edge, missing: arrangementsInset),
        .complete(SafeAreaInsetContract.spacing),
        .complete(BottomViewContract.scrollEdge),
        // MARK: Tiers - a member every wearer realizes alike
        .notPlanned(LanguageElementContract.language,
            reason: "Android gives a view no language of its own: TalkBack reads it in the system's."),
        .partial(FilledShapeContract.fill, missing: "Android blurs nothing behind a figure: a blur or glass shows the theme's color standing in, its tint over it."),
        .partial(BackgroundElementContract.background, on: VisualElementContract.self,
            missing: "Android blurs nothing behind a view: a blur or glass shows the theme's color standing in, its tint over it."),
        .partial(BarElementContract.barBackground, missing: Self.blursNothing),
        .complete(BarScrollEdgeElementContract.barScrollEdge),
        .notPlanned(BarElementContract.barButtonStyle, reason: "The toolbar's actions keep Android's own look."),
        .notPlanned(ZStackContract.localDropRefused,
            reason: "A drag on Android shows its shadow alone: the platform marks no drop as refused."),
        .partial(BarElementContract.barForegroundColor,
            missing: "The actions' words take the bar's light or dark theme, as Android's own bars do; the title, the navigation button and the pictures take the color itself - on a tab row, the selected tab's words."),
        .notPlanned(BarElementContract.barForegroundColor, on: ToolbarContract.self,
            reason: "A toolbar holds no title and no navigation button; its actions take the bar's light or dark theme."),
        .notPlanned(ViewContract.longPressed, on: ToolbarContract.self,
            reason: "Android's toolbar buttons take a held press for their own hint: the bar hears none of its own."),
        .complete(ShortcutElementContract.keyboardShortcut, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.menuOpening, on: ButtonContract.self),
        .partial(ButtonMenuElementContract.menuOpening, on: ToolbarButtonContract.self,
            missing: "An Android bar's split or long-press button stands as its action, its menu behind the overflow."),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ButtonContract.self),
        .notPlanned(ButtonMenuElementContract.showsMenuArrow, on: ToolbarButtonContract.self,
            reason: "An Android bar's action shows no arrow: its menu opens from its touch."),
        .partial(ButtonContract.role,
            missing: "Android draws the main action's colored button and a destructive action's words in the theme's "
                + "error color; the way out has no look of its own."),
        .partial(ButtonContract.kind,
            missing: "Android has no link of its own: a link is words a touch opens, which TalkBack names by its words, "
                + "never as a link."),
        .complete(ToggleElementContract.isOn, on: MenuToggleContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuItemContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuToggleContract.self),
        .complete(ToggleElementContract.toggled, on: MenuToggleContract.self),
        .complete(ClickElementContract.clicked, on: ActionElementContract.self),
        .complete(ActionElementContract.role),
        .complete(EnabledElementContract.isEnabled, on: MenuItemContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuToggleContract.self),
        .complete(ChoiceElementContract.options, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuPickerContract.self),
        .complete(MenuPickerContract.optionsVersion),
        .notPlanned(TextElementContract.text, on: MenuHeadingContract.self,
            reason: "Its toolkit's menus head no section: a heading stands as the line parting its section, its words left out."),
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
        .partial(VisualElementContract.accessibilityRole,
            missing: "A link: Android names no kind for one, and the view is said as what it is."),
        .partial(VisualElementContract.accessibilityValue,
            missing: "Before Android 11 a view says no value of its own words."),
        .partial(VisualElementContract.accessibilityHeading,
            missing: "Android marks a heading, not its level: every level is a heading."),
        .notPlanned(ViewContract.takesOneTapPerRun,
            reason: "A touch's tap starts its own run: every tap on the view is one, as Android clicks a list's item on every tap."),
        .partial(ViewContract.panTouchCount,
            missing: "The host layer hears a one-finger pan only; any other `panTouchCount` turns the pan off."),
        .notPlanned(ViewContract.longPressDuration,
            reason: "Android's long click comes after the system's long-press time: a view keeps no time of its own."),
        .notPlanned(ViewContract.longPressed, on: CanvasContract.self, reason: Self.ownPress),
        .notPlanned(ViewContract.longPressed, on: ItemsViewContract.self, reason: Self.ownPress),
        .notPlanned(ViewContract.longPressed, on: ScrollViewContract.self, reason: Self.ownPress),
        .notPlanned(ViewContract.longPressed, on: SliderContract.self, reason: Self.ownPress),
        .notPlanned(ViewContract.longPressed, on: StepperContract.self, reason: Self.ownPress),
        .complete(StyledElementContract.style, on: VisualElementContract.self),

        // MARK: Entries - a control's or a part's own
        .partial(ContentModeElementContract.contentMode, on: ButtonContract.self,
            missing: "Android's button has no covering scale: `.fill` fits the icon, as `.fit` does."),
        .notPlanned(VisualElementContract.zIndex, on: ButtonContract.self,
            reason: "Android draws a raised button over the flat views beside it whatever their depth: its elevation is the native button's own."),
        .complete(EnabledElementContract.isEnabled, on: MenuContract.self),
        .complete(TextElementContract.text, on: MenuContract.self),
        .complete(MenuBarContract.order),
        .complete(PresentedElementContract.isPresented, on: SheetContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: SheetContract.self),
        .complete(VisualElementContract.layoutDirection),
        .notPlanned(TextFieldElementContract.showsClearButton,
            reason: "Android's text field, which a field of either kind stands as, has no button of its own that "
            + "empties it."),
        .notPlanned(PageContract.backButtonTitle, reason: "Android's way back in the bar is an arrow, with no words."),
        .notPlanned(TextInputContract.isSpellCheckEnabled,
            reason: "Android has no switch for spell checking alone: its marks go with the suggestions, which `isTextPredictionEnabled` turns off."),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, on: MenuItemContract.self,
            reason: "An Android menu entry holds no identifier: automation finds it by its title."),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, on: MenuToggleContract.self,
            reason: "An Android menu entry holds no identifier: automation finds it by its title."),
        .notPlanned(IconElementContract.icon, on: MenuItemContract.self,
            reason: "Android's menus - a view's context menu, a bar's overflow and its submenus - draw their entries' words alone."),
        .notPlanned(IconElementContract.icon, on: MenuToggleContract.self,
            reason: "Android's menus - a view's context menu, a bar's overflow and its submenus - draw their entries' words alone."),
        .notPlanned(ToggleElementContract.offIcon, on: MenuToggleContract.self,
            reason: "Android's menus - a view's context menu, a bar's overflow and its submenus - draw their entries' words alone."),
        .notPlanned(IconElementContract.icon, on: MenuContract.self,
            reason: "Android's menus - a view's context menu, a bar's overflow and its submenus - draw their entries' words alone."),
        .complete(NavigationStackContract.popped),
        .complete(PageContract.appearing),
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
        .complete(PresentedElementContract.isPresented, on: PopoverContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: PopoverContract.self),
        .complete(PageContract.navigatedFrom),
        .complete(PageContract.navigatedTo),
        .complete(PageContract.navigatingFrom),
        .partial(PopupElementContract.isOpen, on: PickerContract.self,
            missing: "Android closes the list only when the user does: `false` does not close it."),
        .complete(SessionElementContract.activated, on: SceneContract.self),
        .complete(SessionElementContract.deactivated, on: SceneContract.self),
        .complete(SessionElementContract.stopped, on: SceneContract.self),
        .complete(BackgroundElementContract.background, on: TextSpanContract.self),
        .complete(ToggleContract.kind),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ToggleContract.self),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .switch, reason: Self.formsPicture),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .checkbox, reason: Self.formsPicture),
        .notPlanned(ToggleElementContract.offIcon, where: ToggleContract.kind, is: .switch, reason: Self.formsPicture),
        .notPlanned(ToggleElementContract.offIcon, where: ToggleContract.kind, is: .checkbox, reason: Self.formsPicture),
        .unrealized(TintElementContract.tint, where: ToggleContract.kind, is: .switch,
                    why: "The switch takes no tint yet; the check box takes one."),
        .notPlanned(VisualElementContract.zIndex, where: ToggleContract.kind, is: .button,
            reason: "Android draws a raised toggle button over the flat views beside it whatever their depth: its elevation is the native button's own."),
        .unrealized(TintElementContract.tint, where: ToggleContract.kind, is: .button,
                    why: "The toggle button takes no tint yet; the check box takes one."),
        .partial(PickerContract.kind,
            missing: "Android has no segmented control: `.segmented` is a radio group "
            + "in a row, one above another where the row does not fit."),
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
        .notPlanned(LetterSpacingElementContract.letterSpacing, on: TextSpanContract.self,
            reason: "Android spaces the letters of a whole text: no span spaces a run's own."),
        .complete(SidebarViewContract.showsSidebar),
        .complete(SidebarViewContract.showsSidebarChanged),
        .complete(SidebarViewContract.showsSidebarToggle),
        .partial(SidebarViewContract.sidebarBackground, missing: Self.blursNothing),
        .partial(SidebarViewContract.sidebarOverlayBackground, missing: Self.blursNothing),
        .complete(SidebarViewContract.sidebarOverlays),
        .complete(TabViewContract.selectedTab),
        .complete(TabViewContract.selectedTabChanged),
        .complete(TabViewContract.tabShownInstead),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, on: ToolbarButtonContract.self,
            reason: "An Android bar action is a menu entry, which holds no identifier: automation finds it by its title."),
        .complete(IconElementContract.icon, on: ToolbarButtonContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarButtonContract.self),
        .partial(TextAndIconElementContract.shows, on: ToolbarButtonContract.self,
            missing: "Android shows the words beside the picture only where the bar has room: an upright phone keeps the picture alone."),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, on: ToolbarToggleContract.self,
            reason: "An Android bar action is a menu entry, which holds no identifier: automation finds it by its title."),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, on: ToolbarLabelContract.self,
            reason: "An Android bar's words are a menu entry, which holds no identifier: automation finds it by its title."),
        .complete(IconElementContract.icon, on: ToolbarToggleContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarToggleContract.self),
        .partial(ToggleElementContract.isOn, on: ToolbarToggleContract.self,
            missing: "An Android bar shows a setting's state by its on picture alone; behind the overflow, by its check."),
        .complete(ToggleElementContract.offIcon, on: ToolbarToggleContract.self),
        .partial(TextAndIconElementContract.shows, on: ToolbarToggleContract.self,
            missing: "Android shows the words beside the picture only where the bar has room: an upright phone keeps the picture alone."),
        .complete(ToggleElementContract.toggled, on: ToolbarToggleContract.self),
        .complete(ViewContract.layoutBody),
        .complete(IconElementContract.icon, on: ToolbarLabelContract.self),
        .complete(TextElementContract.text, on: ToolbarLabelContract.self),
        .complete(ToolbarGroupContract.barEdge),
        .complete(ToolbarGroupContract.order),
        .complete(ToolbarGroupContract.pane),
        .complete(ToolbarGroupContract.hidesWithSidebar),
        .complete(EnabledElementContract.isEnabled, on: ToolbarGroupContract.self),
        .partial(ToolbarGroupContract.position,
            missing: "Android's bar has no leading edge beside its navigation button: a leading group stands first among the actions."),
        .notPlanned(ToolbarGroupContract.standsAlone,
            reason: "Android's bar draws its actions with no background behind a group."),
        .notPlanned(ApplicationContract.useAccentColor,
            reason: "Android draws its controls in the theme's accent, set before the activity starts - from 12 the user's."),
        .complete(ApplicationContract.useTheme),
        .partial(ApplicationContract.sendRequest,
            missing: "Android's HttpURLConnection sends OPTIONS, GET, HEAD, POST, PUT, DELETE, TRACE and PATCH only: a request with another method fails with that reason."),
        .complete(SessionElementContract.activated, on: WindowContract.self),
        .complete(WindowContract.closeRequested),
        .complete(WindowContract.created),
        .complete(WindowContract.keyboardVisibilityChanged),
        .complete(SessionElementContract.deactivated, on: WindowContract.self),
        .complete(WindowContract.destroying),
        .complete(SessionElementContract.stopped, on: WindowContract.self),
        .complete(WindowContract.title),
        .notPlanned(WindowContract.floatsOnTop,
            reason: "Android stacks windows itself: an activity keeps none above the others."),
        .notPlanned(WindowContract.hidesWhenInactive,
            reason: "Android shows an activity itself: it hides none while another scene of the application is in "
                + "front."),
        .notPlanned(WindowContract.isMaximizable,
            reason: "Any Android window may fill the screen: an activity keeps none from it."),
        .notPlanned(WindowContract.isMinimizable,
            reason: "Any Android window may be put away: an activity keeps none from it."),
        .partial(BackgroundElementContract.background, on: WindowContract.self,
            missing: "An activity is opaque by the theme it starts in: a blur or glass shows its color."),
        .complete(LayoutElementContract.ignoresSafeArea),
        .complete(LayoutContract.itemDismissed),
        .complete(LayoutContract.itemDragUpdated),
        .complete(LayoutContract.settled),
    ] + windowRoom + wordsInTheirLanguage + HostRecord.layout + HostRecord.layoutBodies
        + HostRecord.barItemLook(notPlanned: "A toolbar's actions stand in Android's own look.")
        + HostRecord.toggleButtonsOwn(notPlanned: "Android's switch and check box draw their own control: neither "
            + "stands in a box or beside a picture as a toggle's button does.")

    /// What Android leaves out of a blur.
    private static let ownPress = "The control takes its own press - a drawing, a scroll, a thumb, its buttons: "
        + "Android tells no long click of it."
    private static let blursNothing = "Android blurs nothing behind a view: a blur or glass shows its color."

    /// The elements showing words, which Android sets by the language they are written in.
    private static let wordsInTheirLanguage: [HostRecord] = {
        let missing = "Android sets the words by it - their breaks, hyphens and the typeface a script falls back to; "
            + "TalkBack and the keyboard keep the system's language."
        let showingWords: [any Contract.Type] = [
            TextContract.self, ButtonContract.self, TextFieldContract.self, SearchFieldContract.self,
            TextEditorContract.self, DatePickerContract.self, TimePickerContract.self, ToggleContract.self,
            WindowContract.self,
        ]
        return showingWords.map { .partial(LanguageElementContract.language, on: $0, missing: missing) }
    }()

    /// The window's place and size, which Android gives an activity itself.
    private static let windowRoom: [HostRecord] = {
        let placed = "Android places an activity's window itself: an activity asks for no place."
        let sized = "Android sizes an activity's window itself - the user drags its edge: an activity asks for no size."
        let bounded = "Android bounds an activity's window itself: an activity sets it no bound at run time."
        return [
            .notPlanned(WindowContract.x, reason: placed), .notPlanned(WindowContract.y, reason: placed),
            .notPlanned(WindowContract.width, reason: sized), .notPlanned(WindowContract.height, reason: sized),
            .notPlanned(WindowContract.minimumWidth,
                reason: bounded), .notPlanned(WindowContract.minimumHeight, reason: bounded),
            .notPlanned(WindowContract.maximumWidth,
                reason: bounded), .notPlanned(WindowContract.maximumHeight, reason: bounded),
        ]
    }()

    /// What Android's registry says it realizes: the export's content.
    @MainActor static var declaration: HostDeclaration {
        let registry = AndroidRegistrations.registry
        return HostDeclaration(
            realization: registry.realization, shared: registry.sharedNames,
            acts: AndroidRegistrations.acts.map(\.name))
    }

    /// What Android realizes, member by member: these records before what its registry says.
    @MainActor static var register: HostRegister {
        HostRegister(
            records: records, unrealized: unrealized, notPlanned: notPlanned,
            byApplication: byApplication
        ).and(declaration)
    }
}
