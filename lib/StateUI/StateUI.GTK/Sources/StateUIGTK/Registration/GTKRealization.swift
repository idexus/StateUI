// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What this host realizes beyond its registry, whose export says the rest - the GTK 4 column of the control
/// dictionary; a member is recorded once a test of this package covers it.
/// Design: docs/design/contracts/dictionary.md#marks
enum GTKRealization {
    /// The form a toggle takes where it says none: the switch, which GNOME's settings slide.
    /// Design: docs/design/views/controls.md#a-toggles-form
    static let platformToggle = ToggleForm.switch

    /// Why a switch or a check box among views shows no picture.
    static let formsPicture = "GTK's switch and check button in a view show their words alone: a toggle's picture "
        + "stands on its button and on a bar."

    /// The entries this host realizes none of: those it shows as unsupported, and the parts of one.
    static let unrealized: [any ElementContract.Type] = []

    /// The entries this host leaves to the application, which registers its own control for each: the platform has
    /// no map of its own, and a map needs a provider and its key.
    static let byApplication: [any ElementContract.Type] = [MapContract.self, MapMarkerContract.self]

    /// The entries a backend realizes on this host - a package of its own, for a library GTK does not ship - which
    /// the application's head registers: WebKitGTK's web view. Realized none of until it is registered.
    static let backends: [any ElementContract.Type] = [WebViewContract.self]

    /// What the running host realizes none of: what it never makes, what it leaves to the application, and each
    /// backend no one registered.
    @MainActor static var unmade: [any ElementContract.Type] {
        unrealized + byApplication + unregistered
    }

    /// Each backend no one registered: realized none of until it is.
    @MainActor static var unregistered: [any ElementContract.Type] {
        backends.filter { !GTKRegistrations.registry.realization.elements.contains($0.nodeType) }
    }

    /// The entries GTK will not have; none.
    static let notPlanned: [(any ElementContract.Type, reason: String)] = [
        (ToolbarSpacerContract.self, reason: "GNOME's header bar and action bar pack their buttons at their edges: they keep no room among them."),
    ]

    /// Why no element is pulled to refresh here.
    private static let noPull = "GTK and libadwaita offer no pull to refresh: a GNOME application refreshes by a "
        + "command - a header bar button, Ctrl+R."

    /// What of a branch's language GTK sets.
    private static let wordsAlone = "Pango sets a text's words by it - their breaks, hyphens and the typeface a "
        + "script falls back to; GTK gives no other widget a language of its own."

    /// What of an inset GTK leaves out: one an arrangement holds as its own.
    private static let arrangementsInset = "An arrangement's own inset - one written on a stack, tabs or a sidebar "
        + "view - is kept the arrangement's and stands nowhere on the screen."

    /// Every record, the tiers' first.
    static let records: [HostRecord] = [
        .partial(SafeAreaInsetContract.edge, missing: arrangementsInset),
        .complete(SafeAreaInsetContract.spacing),
        .partial(BottomViewContract.scrollEdge, missing: "No edge: GNOME's flat bottom bar shows its shadow while the "
            + "content scrolls, whatever the edge says."),
        // MARK: Tiers - a member every wearer realizes alike
        .partial(LanguageElementContract.language, on: TextContract.self, missing: Self.wordsAlone),
        .partial(LanguageElementContract.language, on: WindowContract.self, missing: Self.wordsAlone),
        .notPlanned(LanguageElementContract.language,
            reason: "GTK gives a widget no language of its own: Orca reads it in the system's."),
        .notPlanned(RefreshElementContract.isRefreshEnabled, reason: Self.noPull),
        .notPlanned(RefreshElementContract.isRefreshing, reason: Self.noPull),
        .notPlanned(RefreshElementContract.refreshRequested, reason: Self.noPull),
        .complete(LayoutElementContract.ignoresSafeArea),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, reason: "GTK 4 tells assistive technology no "
            + "identifier before 4.22, and from 4.22 only a GtkBuilder file's id, which no public call sets on a widget "
            + "made in code."),
        .partial(BarElementContract.barBackground,
            missing: "GNOME blurs nothing inside a window: a blur or glass shows its color. A gradient across a corner "
                + "or out from a point keeps the header bar's proportions as it was painted, not as the window resizes."),
        .partial(BarElementContract.barBackground, on: ToolbarContract.self,
            missing: "GNOME blurs nothing inside a window: a blur or glass shows its color."),
        .partial(BarScrollEdgeElementContract.barScrollEdge,
                 missing: "No edge: GNOME's flat header bar shows its shadow while the content scrolls."),
        .notPlanned(BarElementContract.barButtonStyle, reason: "A bar's buttons keep libadwaita's own look."),
        .complete(BarElementContract.barForegroundColor),
        .complete(MenuBarContract.order),
        .complete(EnabledElementContract.isEnabled, on: MenuContract.self),
        .complete(TextElementContract.text, on: MenuContract.self),
        .complete(ToggleElementContract.isOn, on: MenuToggleContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuItemContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuToggleContract.self),
        .complete(ToggleElementContract.toggled, on: MenuToggleContract.self),
        .complete(ClickElementContract.clicked, on: ActionElementContract.self),
        .complete(IconElementContract.icon, on: ToolbarButtonContract.self),
        .complete(IconElementContract.icon, on: ToolbarToggleContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuItemContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuToggleContract.self),
        .complete(ChoiceElementContract.options, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuPickerContract.self),
        .complete(MenuPickerContract.optionsVersion),
        .complete(TextElementContract.text, on: MenuHeadingContract.self),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, on: MenuPickerContract.self,
            reason: "A menu holds no group of its items here: each row of the picker is an item of its own, found by its words."),
        .complete(EnabledElementContract.isEnabled, on: ToolbarButtonContract.self),
        .complete(EnabledElementContract.isEnabled, on: ToolbarToggleContract.self),
        .complete(TextElementContract.text, on: MenuItemContract.self),
        .complete(TextElementContract.text, on: MenuToggleContract.self),
        .complete(TextElementContract.text, on: ToolbarButtonContract.self),
        .complete(TextElementContract.text, on: ToolbarToggleContract.self),
        .notPlanned(IconElementContract.icon, on: PageElementContract.self,
            reason: "GTK's tab switcher shows a tab's picture in place of its caption, not beside it: the tabs show their captions."),
        .complete(PageElementContract.title),
        .notPlanned(VisualElementContract.accessibilityActionPerformed,
            reason: "GTK's accessibility offers no action of an application's own words."),
        .notPlanned(VisualElementContract.accessibilityActions,
            reason: "GTK's accessibility offers no action of an application's own words."),
        .notPlanned(VisualElementContract.accessibilityAdjusted,
            reason: "GTK steps only a range, a role a widget takes as it is made."),
        .notPlanned(ApplicationContract.share, reason: "GNOME offers an application no share sheet."),
        .notPlanned(VisualElementContract.accessibilityRole,
            reason: "GTK fixes a widget's role as it is made, and a widget is the kind its class says."),
        .notPlanned(VisualElementContract.accessibilityValue,
            reason: "GTK says a value only of a range, a role a widget takes as it is made."),
        .partial(ViewContract.longPressDuration,
            missing: "GTK waits from half to twice its long-press time: a time beyond either stands at that end."),
        .partial(VisualElementContract.accessibilityPresence,
            missing: "GTK leaves an accessible out with everything in it: `.hidden` leaves what the view holds out too."),
        .partial(FilledShapeContract.fill, missing: "GTK blurs nothing behind a figure: a blur or glass shows the theme's color standing in, its tint over it."),
        .partial(BackgroundElementContract.background, on: VisualElementContract.self,
            missing: "A brush fills the view with its first color alone; GTK blurs nothing behind a widget, so a blur or glass shows the theme's color standing in, its tint over it."),
        .complete(VisualElementContract.layoutDirection),
        .complete(StyledElementContract.style, on: VisualElementContract.self),

        // MARK: Entries - a control's or a part's own
        .complete(ButtonMenuElementContract.menuOpening, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.menuOpening, on: ToolbarButtonContract.self),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ToolbarButtonContract.self),
        .notPlanned(PageContract.backButtonTitle, reason: "GNOME's way back in the bar is an arrow, with no words."),
        .partial(SubmitElementContract.submitLabel, on: SearchFieldContract.self,
            missing: "The return key's word: GTK gives an entry no word for the return key of a keyboard on the screen; Next "
            + "hands the keyboard on all the same."),
        .notPlanned(TextFieldElementContract.showsClearButton, on: TextFieldContract.self,
            reason: "GTK's entry has no button of its own that empties it."),
        .notPlanned(SubmitElementContract.submitLabel, on: ToolbarSearchFieldContract.self,
            reason: "GTK gives an entry no word for the return key of a keyboard on the screen, and the bar's search "
            + "hands it to no next field."),
        .notPlanned(TextFieldElementContract.showsClearButton, on: SearchFieldContract.self,
            reason: "GTK's search entry shows its own button that empties it while it holds words, and no property "
            + "of it takes the button away."),
        .partial(TextInputContract.inputPurpose,
            missing: "Filling in: GNOME keeps no saved names, passwords or codes to fill a field in from; a name, a "
            + "password and a code get their keys and checking all the same."),
        .partial(SubmitElementContract.submitLabel, on: TextFieldContract.self,
            missing: "The return key's word: GTK gives an entry no word for the return key of a keyboard on the screen; Next "
            + "hands the keyboard on all the same."),
        .complete(BackgroundElementContract.background, on: GridContract.self),
        .complete(BackgroundElementContract.background, on: StackContract.self),
        .complete(BackgroundElementContract.background, on: ScrollViewContract.self),
        .notPlanned(BackgroundElementContract.background, where: ToggleContract.kind, is: .switch,
            reason: "GTK's switch paints its own box as its track: a color there would recolor the track, not lie "
            + "under it; the check box takes one."),
        .complete(BackgroundElementContract.background, on: ZStackContract.self),
        .complete(BackgroundElementContract.background, on: SurfaceContract.self),
        .complete(BackgroundElementContract.background, on: SpacerContract.self),
        .complete(BackgroundElementContract.background, on: LayoutContract.self),
        .complete(LayoutContract.itemDismissed),
        .complete(LayoutContract.itemDragUpdated),
        .complete(LayoutContract.settled),
        .partial(DatePickerContract.format,
            missing: "GTK writes the long and the short day in the user's own way, and the medium as the short."),
        .partial(DatePickerContract.maximum,
            missing: "GtkCalendar offers every day: one the user picks past the range stands at its end."),
        .partial(DatePickerContract.minimum,
            missing: "GtkCalendar offers every day: one the user picks past the range stands at its end."),
        .notPlanned(IconElementContract.icon, on: MenuItemContract.self,
            reason: "GNOME's menus show words alone, no picture beside them."),
        .notPlanned(IconElementContract.icon, on: MenuToggleContract.self,
            reason: "GNOME's menus show words alone, no picture beside them."),
        .notPlanned(ToggleElementContract.offIcon, on: MenuToggleContract.self,
            reason: "GNOME's menus show words alone, no picture beside them."),
        .notPlanned(IconElementContract.icon, on: MenuContract.self,
            reason: "GNOME's menus show words alone, no picture beside them."),
        .notPlanned(ActionElementContract.role, on: MenuItemContract.self,
            reason: "GNOME's menus mark no entry as destroying something."),
        .complete(PresentedElementContract.isPresented, on: SheetContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: SheetContract.self),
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
        .notPlanned(PopupElementContract.closed, on: PickerContract.self, reason: "GTK's drop-down tells no one its list opened or closed."),
        .notPlanned(TextAlignmentElementContract.horizontalTextAlignment, on: PickerContract.self,
            reason: "GTK's drop-down draws its selected option with the factory "
            + "that draws its list: the selected option alone takes no alignment without redrawing GNOME's list."),
        .notPlanned(PopupElementContract.isOpen, on: PickerContract.self, reason: "GTK's drop-down tells no one its list opened or closed."),
        .notPlanned(PopupElementContract.opened, on: PickerContract.self, reason: "GTK's drop-down tells no one its list opened or closed."),
        .notPlanned(TintElementContract.tint, on: PickerContract.self,
            reason: "A GNOME drop-down wears no accent: a check in its words' color marks the selected one."),
        .notPlanned(PlaceholderElementContract.placeholder, on: PickerContract.self,
            reason: "GTK's drop-down shows a choice or nothing: it has no words standing for none."),
        .complete(SessionElementContract.activated, on: SceneContract.self),
        .complete(SessionElementContract.deactivated, on: SceneContract.self),
        .complete(SessionElementContract.stopped, on: SceneContract.self),
        .complete(SceneContract.windowClosed),
        .notPlanned(PressElementContract.released, on: SliderContract.self, reason: "GTK's scale tells no one it is held: its range claims the "
            + "press, and GTK denies every other gesture on it."),
        .notPlanned(PressElementContract.pressed, on: SliderContract.self, reason: "GTK's scale tells no one it is held: its range claims the "
            + "press, and GTK denies every other gesture on it."),
        .complete(BackgroundElementContract.background, on: TextSpanContract.self),
        .complete(LetterSpacingElementContract.letterSpacing, on: TextSpanContract.self),
        .complete(PickerContract.kind),
        .complete(ToggleContract.kind),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ToggleContract.self),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .switch, reason: Self.formsPicture),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .checkbox, reason: Self.formsPicture),
        .notPlanned(ToggleElementContract.offIcon, where: ToggleContract.kind, is: .switch, reason: Self.formsPicture),
        .notPlanned(ToggleElementContract.offIcon, where: ToggleContract.kind, is: .checkbox, reason: Self.formsPicture),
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
        .complete(SidebarViewContract.showsSidebar),
        .complete(SidebarViewContract.showsSidebarChanged),
        .complete(SidebarViewContract.showsSidebarToggle),
        .partial(SidebarViewContract.sidebarBackground,
            missing: "GTK blurs nothing inside a window: a blur or glass shows its color."),
        .partial(SidebarViewContract.sidebarOverlayBackground,
            missing: "GTK blurs nothing inside a window: a blur or glass shows its color."),
        .complete(SidebarViewContract.sidebarOverlays),
        .complete(TabViewContract.selectedTab),
        .complete(TabViewContract.selectedTabChanged),
        .complete(TabViewContract.tabShownInstead),
        .partial(VisualElementContract.layoutDirection, on: TextEditorContract.self,
            missing: "Its placeholder stands at the left edge whichever way the words are written."),
        .partial(TimePickerContract.format,
            missing: "GTK writes hours and minutes in the user's own clock, whatever the style asks: no seconds."),
        .complete(ActionElementContract.role, on: ToolbarButtonContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarButtonContract.self),
        .complete(TextAndIconElementContract.shows, on: ToolbarButtonContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.isOn, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.offIcon, on: ToolbarToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.toggled, on: ToolbarToggleContract.self),
        .complete(ViewContract.layoutBody),
        .complete(IconElementContract.icon, on: ToolbarLabelContract.self),
        .complete(TextElementContract.text, on: ToolbarLabelContract.self),
        .complete(ToolbarGroupContract.barEdge),
        .complete(ToolbarGroupContract.order),
        .complete(ToolbarGroupContract.pane),
        .complete(ToolbarGroupContract.hidesWithSidebar),
        .complete(EnabledElementContract.isEnabled, on: ToolbarGroupContract.self),
        .complete(ToolbarGroupContract.position),
        .complete(ToolbarGroupContract.standsAlone),
        .complete(SessionElementContract.activated, on: WindowContract.self),
        .complete(WindowContract.closeRequested),
        .complete(WindowContract.created),
        .notPlanned(WindowContract.keyboardVisibilityChanged, reason: "This host does not receive on-screen keyboard occlusion for its windows."),
        .complete(SessionElementContract.deactivated, on: WindowContract.self),
        .complete(WindowContract.destroying),
        .notPlanned(WindowContract.floatsOnTop,
            reason: "GTK 4 keeps no window above the others: the desktop stacks them."),
        .complete(WindowContract.height),
        .complete(WindowContract.hidesWhenInactive),
        .notPlanned(WindowContract.isMaximizable,
            reason: "The desktop fills the screen with any GTK 4 window it can resize: none forbids that alone."),
        .notPlanned(WindowContract.isMinimizable,
            reason: "GTK 4 asks the desktop to keep no window from being put away."),
        .partial(BackgroundElementContract.background, on: WindowContract.self,
            missing: "GNOME draws its windows opaque: a blur or glass shows its color."),
        .notPlanned(WindowContract.maximumHeight, reason: "GTK 4 bounds no window from above."),
        .notPlanned(WindowContract.maximumWidth, reason: "GTK 4 bounds no window from above."),
        .complete(WindowContract.minimumHeight),
        .complete(WindowContract.minimumWidth),
        .partial(SessionElementContract.stopped, on: WindowContract.self,
            missing: "A Wayland desktop tells no window it was minimized, nor brought back."),
        .complete(WindowContract.title),
        .complete(WindowContract.width),
        .complete(WindowContract.windowKind),
        .complete(WindowContract.windowValue),
        .notPlanned(WindowContract.x, reason: "GNOME places its windows itself: GTK 4 asks no place of the desktop."),
        .notPlanned(WindowContract.y, reason: "GNOME places its windows itself: GTK 4 asks no place of the desktop."),
    ] + HostRecord.layout + HostRecord.layoutBodies
        + HostRecord.barItemLook(notPlanned: "A bar's buttons stand in libadwaita's own look.")
        + HostRecord.toggleButtonsOwn(notPlanned: "GTK's switch and check button draw their own control: neither "
            + "stands in a box or beside a picture as a toggle's button does.")

    /// What GTK's registry says it realizes: the export's content.
    @MainActor static var declaration: HostDeclaration {
        let registry = GTKRegistrations.registry
        return HostDeclaration(
            realization: registry.realization, shared: registry.sharedNames, acts: GTKRegistrations.acts.map(\.name))
    }

    /// What GTK realizes, member by member: these records before what its registry says.
    @MainActor static var register: HostRegister {
        HostRegister(
            records: records,
            unrealized: unrealized + unregistered, notPlanned: notPlanned, byApplication: byApplication
        ).and(declaration)
    }
}
