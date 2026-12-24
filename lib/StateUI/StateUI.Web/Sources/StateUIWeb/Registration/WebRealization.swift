// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What this host realizes beyond its registry - the library's elements it makes none of, which it shows by name as
/// unsupported - and, member by member, what its records say: the Web column of the control dictionary.
/// Design: docs/design/contracts/dictionary.md#marks
enum WebRealization {
    /// The form a toggle takes where it says none: the check box, which a page's forms tick.
    /// Design: docs/design/views/controls.md#a-toggles-form
    static let platformToggle = ToggleForm.checkbox

    /// Why a menu shows no picture: the browser's own list of choices.
    static let selectsPicture = "The browser's `<select>` holds words alone, in its field and in its list."

    /// Why a switch or a check box among views shows no picture.
    static let formsPicture = "A check box and a switch in a page show their words alone: a toggle's picture stands "
        + "on its button, in a menu and on a bar."

    /// The elements the host makes itself, outside the registry: the pages, the arrangements they stand in, what a
    /// window lays over them, and a view's popover.
    static let madeByHost: Set<NodeType> = [.page, .navigationStack, .sidebarView, .tabView, .overlay, .popover]

    /// The entries this host leaves to the application, which registers its own control for each: the browser has
    /// no map of its own, and a map needs a provider and its key.
    static let byApplication: [any ElementContract.Type] = [MapContract.self, MapMarkerContract.self]

    /// Why no element is pulled to refresh here.
    private static let noPull = "The DOM offers no pull to refresh of a part of a page - a browser's own pull "
        + "reloads the whole page: a page refreshes by a command."


    /// What the host's own records say, member by member, before what its registry says: what it realizes through
    /// the host layer's pages and chrome, outside the registry, and what a page never asks of the browser's window.
    static let records: [HostRecord] = [
        .notPlanned(ApplicationContract.replaceFile, reason: "A browser download exports a copy and grants no write access."),
        .notPlanned(TextFieldElementContract.showsClearButton, on: TextFieldContract.self,
            reason: "The browser's text field has no button of its own that empties it."),
        // MARK: Tiers - a member every wearer realizes alike
        .complete(LanguageElementContract.language),
        .notPlanned(RefreshElementContract.isRefreshEnabled, reason: Self.noPull),
        .notPlanned(RefreshElementContract.isRefreshing, reason: Self.noPull),
        .notPlanned(RefreshElementContract.refreshRequested, reason: Self.noPull),
        .notPlanned(VisualElementContract.accessibilityActionPerformed,
            reason: "ARIA offers no action of an application's own words."),
        .notPlanned(VisualElementContract.accessibilityActions,
            reason: "ARIA offers no action of an application's own words."),
        .notPlanned(VisualElementContract.accessibilityAdjusted,
            reason: "A browser's screen reader steps a slider by the keys it sends the page, not by a step of its own."),
        .partial(BarElementContract.barBackground,
            missing: "A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color."),
        .complete(BarElementContract.barButtonStyle),
        .complete(BarElementContract.barForegroundColor),
        .complete(MenuBarContract.order),
        .complete(EnabledElementContract.isEnabled, on: MenuContract.self),
        .complete(TextElementContract.text, on: MenuContract.self),
        .complete(IconElementContract.icon, on: MenuContract.self),
        .complete(ToggleElementContract.isOn, on: MenuToggleContract.self),
        .complete(ToggleElementContract.toggled, on: MenuToggleContract.self),
        .complete(ClickElementContract.clicked, on: ActionElementContract.self),
        .complete(IconElementContract.icon, on: MenuItemContract.self),
        .complete(IconElementContract.icon, on: MenuToggleContract.self),
        .complete(ToggleElementContract.offIcon, on: MenuToggleContract.self),
        .complete(IconElementContract.icon, on: ToolbarButtonContract.self),
        .complete(IconElementContract.icon, on: ToolbarToggleContract.self),
        .complete(ActionElementContract.role),
        .complete(EnabledElementContract.isEnabled, on: MenuItemContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuToggleContract.self),
        .complete(ChoiceElementContract.options, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.icons, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.selectedIndex, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.selectedIndexChanged, on: MenuPickerContract.self),
        .complete(EnabledElementContract.isEnabled, on: MenuPickerContract.self),
        .complete(ChoiceElementContract.optionsVersion, on: MenuPickerContract.self),
        .complete(TextElementContract.text, on: MenuHeadingContract.self),
        .complete(AutomationElementContract.accessibilityIdentifier, on: MenuPickerContract.self),
        .complete(EnabledElementContract.isEnabled, on: ToolbarButtonContract.self),
        .complete(EnabledElementContract.isEnabled, on: ToolbarToggleContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuItemContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuToggleContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarButtonContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarToggleContract.self),
        .complete(TextElementContract.text, on: MenuItemContract.self),
        .complete(TextElementContract.text, on: MenuToggleContract.self),
        .complete(TextElementContract.text, on: ToolbarButtonContract.self),
        .complete(TextElementContract.text, on: ToolbarToggleContract.self),
        .complete(IconElementContract.icon, on: PageElementContract.self),
        .complete(PageElementContract.title),
        .complete(StyledElementContract.style, on: VisualElementContract.self),
        .partial(FilledShapeContract.fill, missing: "A page has no glass: a figure of glass is drawn as the blur as clear as it is, a filter under its color."),
        .partial(BackgroundElementContract.background, on: VisualElementContract.self,
            missing: "A brush fills the view with its first color alone; a blur and glass are drawn by a layout, and elsewhere a blur's color stands in."),

        // MARK: Entries - a control's or a part's own
        .complete(ButtonMenuElementContract.menuOpening, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.menuOpening, on: ToolbarButtonContract.self),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ToolbarButtonContract.self),
        .complete(PresentedElementContract.isPresented, on: SheetContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: SheetContract.self),
        .complete(NavigationStackContract.popped),
        .complete(PageContract.appearing),
        .complete(PageContract.backButtonTitle),
        .complete(BackgroundElementContract.background, on: PageElementContract.self),
        .complete(BackgroundElementContract.background, on: SidebarViewContract.self),
        .complete(OpenedLinkElementContract.linkOpened),
        .complete(WindowCloseElementContract.windowCloseRequested),
        .complete(PageContract.disappearing),
        .complete(PageContract.navigatedFrom),
        .complete(PageContract.navigatedTo),
        .complete(PageContract.showsBackButton),
        .complete(PageContract.showsCloseButton),
        .complete(PageContract.showsNavigationBar),
        .complete(PageContract.showsTitle),
        .complete(PageContract.titlePosition),
        .complete(PresentedElementContract.isPresented, on: PopoverContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: PopoverContract.self),
        .complete(SidebarViewContract.showsSidebar),
        .complete(SidebarViewContract.showsSidebarChanged),
        .complete(SidebarViewContract.showsSidebarToggle),
        .partial(SidebarViewContract.sidebarBackground,
            missing: "A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color."),
        .partial(SidebarViewContract.sidebarOverlayBackground,
            missing: "A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color."),
        .complete(SidebarViewContract.sidebarOverlays),
        .notPlanned(BackgroundElementContract.background, on: SliderContract.self,
            reason: "The browser draws its slider over the whole box and paints no "
            + "background under it."),
        .complete(TabViewContract.selectedTab),
        .complete(TabViewContract.selectedTabChanged),
        .complete(TabViewContract.tabShownInstead),
        .complete(BackgroundElementContract.background, on: TextSpanContract.self),
        .complete(PickerContract.kind),
        .notPlanned(ChoiceElementContract.icons, where: PickerContract.kind, is: .menu, reason: Self.selectsPicture),
        .notPlanned(TextAndIconElementContract.shows, where: PickerContract.kind, is: .menu, reason: Self.selectsPicture),
        .notPlanned(PickerContract.iconSides, where: PickerContract.kind, is: .menu, reason: Self.selectsPicture),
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
        .complete(LetterSpacingElementContract.letterSpacing, on: TextSpanContract.self),
        .complete(TextAndIconElementContract.shows, on: ToolbarButtonContract.self),
        .complete(ToggleElementContract.isOn, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.offIcon, on: ToolbarToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.toggled, on: ToolbarToggleContract.self),
        .complete(ViewContract.layoutBody),
        .complete(ViewContract.transition),
        .complete(IconElementContract.icon, on: ToolbarLabelContract.self),
        .complete(TextElementContract.text, on: ToolbarLabelContract.self),
        .partial(ToolbarSpacerContract.width, missing:
            "The window's bar keeps no room between its parts, its title centered between them: room stands on the bar at a page's foot."),
        .complete(ToolbarGroupContract.barEdge),
        .complete(ToolbarSearchFieldContract.collapses),
        .complete(ToolbarGroupContract.order),
        .complete(ToolbarGroupContract.pane),
        .complete(ToolbarGroupContract.hidesWithSidebar),
        .complete(EnabledElementContract.isEnabled, on: ToolbarGroupContract.self),
        .complete(ToolbarGroupContract.position),
        .notPlanned(ToolbarGroupContract.standsAlone,
            reason: "The bar draws every group on a glass of its own, a lone item's too."),
        .complete(SessionElementContract.activated, on: SceneContract.self),
        .complete(SessionElementContract.deactivated, on: SceneContract.self),
        .complete(SessionElementContract.stopped, on: SceneContract.self),
        .notPlanned(SceneContract.windowClosed,
            reason: "A page's one window closes with its tab, which hears nothing after."),
        .notPlanned(WindowContract.windowKind, reason: "A page is one window: it opens none of a kind."),
        .notPlanned(WindowContract.windowValue, reason: "A page is one window: it opens none for a value."),
        .complete(SessionElementContract.activated, on: WindowContract.self),
        .notPlanned(WindowContract.closeRequested,
            reason: "A browser closes a page's tab without waiting for an answer: a page is asked by a program's close alone."),
        .complete(WindowContract.created),
        .complete(WindowContract.keyboardVisibilityChanged),
        .complete(SessionElementContract.deactivated, on: WindowContract.self),
        .complete(WindowContract.destroying),
        .complete(SessionElementContract.stopped, on: WindowContract.self),
        .notPlanned(WindowContract.floatsOnTop,
            reason: "A page keeps no browser window above the others: the system stacks them."),
        .notPlanned(WindowContract.height,
            reason: "A page sizes no browser window: the user does, and the page fills it."),
        .notPlanned(WindowContract.hidesWhenInactive,
            reason: "The browser shows a page whenever its tab shows, whichever other scene of the application is "
                + "in front."),
        .notPlanned(WindowContract.isMaximizable,
            reason: "A page asks nothing of how the browser's window is resized."),
        .notPlanned(WindowContract.isMinimizable,
            reason: "A page asks nothing of how the browser's window is put away."),
        .partial(BackgroundElementContract.background, on: GridContract.self,
            missing: "A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color."),
        .partial(BackgroundElementContract.background, on: StackContract.self,
            missing: "A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color."),
        .partial(BackgroundElementContract.background, on: ZStackContract.self,
            missing: "A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color."),
        .partial(BackgroundElementContract.background, on: SurfaceContract.self,
            missing: "A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color."),
        .partial(BackgroundElementContract.background, on: SpacerContract.self,
            missing: "A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color."),
        .partial(BackgroundElementContract.background, on: LayoutContract.self,
            missing: "A page has no glass: glass is drawn as the blur as clear as it is, a filter under its color."),
        .partial(ViewContract.interaction,
            missing: "Chrome and Firefox tell no trackpad's rotation: two fingers turn "
            + "a layout on a touch screen, and on a trackpad in Safari."),
        .complete(SafeAreaElementContract.ignoresSafeArea),
        .complete(LayoutContract.itemDismissed),
        .complete(LayoutContract.itemDragUpdated),
        .complete(LayoutContract.settled),
        .partial(BackgroundElementContract.background, on: WindowContract.self,
            missing: "A page draws its window opaque: a blur or glass shows its color."),
        .notPlanned(WindowContract.maximumHeight, reason: "A page bounds no browser window: the user sizes it."),
        .notPlanned(WindowContract.maximumWidth, reason: "A page bounds no browser window: the user sizes it."),
        .notPlanned(WindowContract.minimumHeight, reason: "A page bounds no browser window: the user sizes it."),
        .notPlanned(WindowContract.minimumWidth, reason: "A page bounds no browser window: the user sizes it."),
        .complete(WindowContract.title),
        .notPlanned(WindowContract.width,
            reason: "A page sizes no browser window: the user does, and the page fills it."),
        .notPlanned(WindowContract.x, reason: "A page places no browser window: the system does."),
        .notPlanned(WindowContract.y, reason: "A page places no browser window: the system does."),
        .partial(ApplicationContract.sendRequest,
            missing: "A page's fetch refuses the methods CONNECT, TRACE and TRACK: a request with one fails with that reason."),
        .notPlanned(ColorPickerContract.choosesOpacity,
            reason: "The browser's color input chooses no opacity: every color it gives is opaque."),
    ] + pickerOpening + dayFields + HostRecord.layout + HostRecord.layoutBodies + HostRecord.safeAreaInset
        + HostRecord.scrollEdge() + HostRecord.barItemLook
        + HostRecord.toggleButtonsOwn(notPlanned: "The page's switch and check box draw their own control: neither "
            + "stands in a box or beside a picture as a toggle's button does.")

    /// A day's and a time's field: left to right, whatever the direction around them.
    private static let dayFields: [HostRecord] = ([DatePickerContract.self, TimePickerContract.self] as [any ElementContract.Type]).map {
        picker -> HostRecord in
        .notPlanned(VisualElementContract.layoutDirection, on: picker, reason: "The browser lays a day's and a time's "
            + "field out left to right in every direction, over any the page gives it.")
    }

    /// A picker's list, a day's calendar and a time's clock: the browser's own, opened at the user's press.
    private static let pickerOpening: [HostRecord] = {
        let opens = "The browser opens a picker's list or calendar only at the user's press, and closes it at the "
            + "user's hand alone."
        let opened = "The browser says nothing as a picker's list or calendar opens."
        let closed = "The browser says nothing as a picker's list or calendar closes."
        let pressed = "The browser's select opens its list at the user's press, and the list keeps the pointer until "
            + "it closes: the page hears no long press, drag or swipe of it, and its release only where it was pressed."
        let pressing: [any ContractMember] = [
            ViewContract.tapped, ViewContract.longPressed, ViewContract.longPressDuration, ViewContract.panUpdated,
            ViewContract.panTouchCount, ViewContract.interaction, ViewContract.swiped,
            ViewContract.swipeDirections, ViewContract.swipeThreshold, ViewContract.pointerReleased,
        ]
        return pressing.map { .notPlanned($0, on: PickerContract.self, reason: pressed) } + [
        ] + ([DatePickerContract.self, PickerContract.self, TimePickerContract.self] as [any Contract.Type]).flatMap {
            picker -> [HostRecord] in [
            .notPlanned(PopupElementContract.isOpen, on: picker, reason: opens),
            .notPlanned(PopupElementContract.opened, on: picker, reason: opened),
            .notPlanned(PopupElementContract.closed, on: picker, reason: closed),
        ] }
    }()

    /// The acts this host performs: every host's (`HostActs.performed`), the files (`HostActs.files`), the requests
    /// (`HostActs.network`), a list scrolled to an item, and a web view's steps and scripts.
    static let acts: [any ContractMember] = HostActs.performed + HostActs.files + HostActs.network + [
        ItemsViewContract.scrollTo, WebViewContract.goBack, WebViewContract.goForward, WebViewContract.reload,
        WebViewContract.evaluateJavaScript,
    ]

    /// The library's elements this host makes none of: neither its registry nor itself, and none it shows with no
    /// view.
    @MainActor static var unmade: [any ElementContract.Type] {
        let made = WebRegistrations.registry.realization.elements.union(NodeType.viewlessTypes).union(madeByHost)
        return LibraryContracts.elements.filter { !made.contains($0.nodeType) }
    }

    /// What the Web realizes, member by member: these records before what its registry says.
    @MainActor static var register: HostRegister {
        let registry = WebRegistrations.registry
        return HostRegister(
            records: records,
            unrealized: unmade.filter { element in !byApplication.contains { $0.nodeType == element.nodeType } },
            byApplication: byApplication
        ).and(HostDeclaration(realization: registry.realization, shared: registry.sharedNames, acts: acts.map(\.name)))
    }
}
