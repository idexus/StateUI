// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What this host realizes beyond its registry, whose export says the rest - the WinUI 3 column of the control
/// dictionary; a member is recorded once a test of this package covers it.
/// Design: docs/design/contracts/dictionary.md#marks
enum WinUIRealization {
    /// The form a toggle takes where it says none: the switch, which Windows' settings slide.
    /// Design: docs/design/views/controls.md#a-toggles-form
    static let platformToggle = ToggleForm.switch

    /// Where a SelectorBar's item stands its icon, a segment's and a tab's alike.
    static let selectorsPicture = "WinUI's `SelectorBar` stands an item's icon before its words."

    /// Why a switch or a check box among views shows no picture.
    static let formsPicture = "WinUI's toggle switch and check box in a view show their words alone: a toggle's "
        + "picture stands on its button, in a menu and on a bar."

    /// The entries this host realizes none of: those it shows as unsupported, and the parts of one.
    static let unrealized: [any ElementContract.Type] = []

    /// The entries this host leaves to the application, which registers its own control for each: the platform has
    /// no map of its own, and a map needs a provider and its key.
    static let byApplication: [any ElementContract.Type] = [MapContract.self, MapMarkerContract.self]

    /// The entries a backend realizes on this host - a package of its own, for a library WinUI does not ship - which
    /// the application's head registers: WebView2's web view. Realized none of until it is registered.
    static let backends: [any ElementContract.Type] = [WebViewContract.self]

    /// What the running host realizes none of: what it never makes, what it leaves to the application, and each
    /// backend no one registered.
    @MainActor static var unmade: [any ElementContract.Type] {
        unrealized + byApplication + unregistered
    }

    /// Each backend no one registered: realized none of until it is.
    @MainActor static var unregistered: [any ElementContract.Type] {
        backends.filter { !WinUIRegistrations.registry.realization.elements.contains($0.nodeType) }
    }

    /// The entries Windows will not have; none.
    static let notPlanned: [(any ElementContract.Type, reason: String)] = [
        (ToolbarSpacerContract.self, reason: "WinUI's command bar stands its commands one after another: it keeps no room among them."),
    ]

    /// Why a list is not pulled to refresh here.
    private static let noListPull = "WinUI's RefreshContainer pulls a ScrollViewer, and an ItemsView scrolls in a "
        + "ScrollView it does not pull."

    /// Every record, the tiers' first.
    static let records: [HostRecord] = tierRecords + entryRecords + pageRecords
        + HostRecord.canvas + HostRecord.layout + HostRecord.layoutBodies + HostRecord.safeAreaInset
        + HostRecord.scrollEdge()
        + HostRecord.barItemStyling(notPlanned: "A bar's commands stand in WinUI's own look.")
        + HostRecord.toggleButtonsOwn(notPlanned: "WinUI's switch and check box draw their own control: neither "
            + "stands in a box or beside a picture as a toggle's button does.")

    /// A tier's member every wearer realizes alike.
    private static let tierRecords: [HostRecord] = [
        .complete(LanguageElementContract.language),
        .notPlanned(ApplicationContract.useAccentColor,
            reason: "The user's accent stands on Windows: StateUI does not override it with the application's."),
        .notPlanned(RefreshElementContract.isRefreshEnabled, on: ItemsViewContract.self, reason: Self.noListPull),
        .notPlanned(RefreshElementContract.isRefreshing, on: ItemsViewContract.self, reason: Self.noListPull),
        .notPlanned(RefreshElementContract.refreshRequested, on: ItemsViewContract.self, reason: Self.noListPull),
        .complete(SafeAreaElementContract.ignoresSafeArea),
        .notPlanned(VisualElementContract.accessibilityActionPerformed,
            reason: "UI Automation offers no action of an application's own words."),
        .notPlanned(VisualElementContract.accessibilityActions,
            reason: "UI Automation offers no action of an application's own words."),
        .notPlanned(VisualElementContract.accessibilityAdjusted,
            reason: "UI Automation steps a range by its numbers, which a view made of parts does not say."),
        .notPlanned(VisualElementContract.accessibilityRole,
            reason: "A WinUI control is its own kind to assistive technology; a stack or a grid StateUI draws says another."),
        .notPlanned(VisualElementContract.accessibilityValue,
            reason: "A WinUI control says its own value to assistive technology; a stack or a grid StateUI draws says another."),
        .partial(FilledShapeContract.fill, missing: glassAsAcrylic),
        .partial(ViewContract.longPressed, missing: "WinUI tells a long press of a finger or a pen: a mouse button held is no long press."),
        .notPlanned(ViewContract.longPressDuration,
            reason: "WinUI's long press comes after the system's own time: a view keeps no time of its own."),
        .partial(BackgroundElementContract.background, on: VisualElementContract.self,
            missing: "An element's acrylic is not drawn yet: a blur or glass shows the theme's color standing in, its tint over it."),
        .partial(BackgroundElementContract.background, on: StackContract.self, missing: glassAsAcrylic),
        .partial(BackgroundElementContract.background, on: ZStackContract.self, missing: glassAsAcrylic),
        .partial(BackgroundElementContract.background, on: GridContract.self, missing: glassAsAcrylic),
        .partial(BackgroundElementContract.background, on: SplitViewContract.self, missing: glassAsAcrylic),
        .partial(BackgroundElementContract.background, on: LayoutContract.self, missing: glassAsAcrylic),
        .partial(BackgroundElementContract.background, on: SurfaceContract.self, missing: glassAsAcrylic),
        .partial(BackgroundElementContract.background, on: SpacerContract.self, missing: glassAsAcrylic),
        .partial(BackgroundElementContract.background, on: ScrollViewContract.self, missing: glassAsAcrylic),
        .partial(BarElementContract.barBackground,
            missing: "WinUI has no glass: a bar of glass shows the in-app acrylic at its fallback thickness. A gradient "
                + "out from a point is drawn over the bar's box as an ellipse."),
        .notPlanned(BarElementContract.barItemLook, reason: "The bar's buttons keep WinUI's own look."),
        .notPlanned(BottomBarElementContract.bottomBarItemLook, reason: "The bar's buttons keep WinUI's own look."),
        .complete(BarElementContract.barForegroundColor),
        .complete(ToggleElementContract.isOn, on: MenuToggleContract.self),
        .complete(ToggleElementContract.toggled, on: MenuToggleContract.self),
        .complete(ClickElementContract.clicked, on: ActionElementContract.self),
        .complete(IconElementContract.icon, on: MenuItemContract.self),
        .complete(IconElementContract.icon, on: MenuToggleContract.self),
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
        .complete(ChoiceElementContract.optionNumbers, on: MenuPickerContract.self),
        .notPlanned(TextElementContract.text, on: MenuHeadingContract.self,
            reason: "Its toolkit's menus head no section: a heading stands as the line parting its section, its words left out."),
        .notPlanned(AutomationElementContract.accessibilityIdentifier, on: MenuPickerContract.self,
            reason: "A menu holds no group of its items here: each row of the picker is an item of its own, found by its words."),
        .complete(EnabledElementContract.isEnabled, on: ToolbarButtonContract.self),
        .complete(EnabledElementContract.isEnabled, on: ToolbarToggleContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuItemContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: MenuToggleContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarButtonContract.self),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToolbarToggleContract.self),
        .complete(ButtonMenuElementContract.menuOpening, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.menuOpening, on: ToolbarButtonContract.self),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ButtonContract.self),
        .complete(ControlContentElementContract.showsContent, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ButtonContract.self),
        .complete(ButtonMenuElementContract.showsMenuArrow, on: ToolbarButtonContract.self),
        .complete(ButtonContract.role),
        .complete(TextElementContract.text, on: MenuItemContract.self),
        .complete(TextElementContract.text, on: MenuToggleContract.self),
        .complete(TextElementContract.text, on: ToolbarButtonContract.self),
        .complete(TextElementContract.text, on: ToolbarToggleContract.self),
        .complete(IconElementContract.icon, on: PageElementContract.self),
        .complete(PageElementContract.title),
        .complete(VisualElementContract.ignoresInput),
        .complete(VisualElementContract.layoutDirection),
        .complete(StyledElementContract.style, on: VisualElementContract.self),

    ]


    /// A control's or a part's own.
    private static let entryRecords: [HostRecord] = [
        .notPlanned(PageContract.backButtonTitle, reason: "WinUI's way back is an arrow, with no words."),
        .notPlanned(TextInputContract.selection, on: SearchFieldContract.self, reason: searchCaret),
        .notPlanned(TextInputContract.selectionChanged, on: SearchFieldContract.self, reason: searchCaret),
        .complete(VisualElementContract.accessibilityRole, on: StackContract.self),
        .complete(VisualElementContract.accessibilityRole, on: ZStackContract.self),
        .complete(VisualElementContract.accessibilityRole, on: SurfaceContract.self),
        .complete(VisualElementContract.accessibilityRole, on: SpacerContract.self),
        .complete(VisualElementContract.accessibilityRole, on: GridContract.self),
        .complete(VisualElementContract.accessibilityValue, on: StackContract.self),
        .complete(VisualElementContract.accessibilityValue, on: ZStackContract.self),
        .complete(VisualElementContract.accessibilityValue, on: SurfaceContract.self),
        .complete(VisualElementContract.accessibilityValue, on: SpacerContract.self),
        .complete(VisualElementContract.accessibilityValue, on: GridContract.self),
        .partial(TextInputContract.inputPurpose,
            missing: "Filling in: WinUI's text box keeps no saved names, passwords or codes to fill it in from; a "
            + "name, a password and a code get their keys and checking all the same."),
        .notPlanned(SubmitElementContract.submitLabel, on: ToolbarSearchFieldContract.self,
            reason: "WinUI gives a search box no word for the return key of the keyboard on the screen, and the bar's "
            + "search hands it to no next field."),
        .partial(SubmitElementContract.submitLabel, on: SearchFieldContract.self,
            missing: "The return key's word: WinUI gives a text box no word for the return key of the keyboard on the screen; Next "
            + "hands the keyboard on all the same."),
        .partial(SubmitElementContract.submitLabel, on: TextFieldContract.self,
            missing: "The return key's word: WinUI gives a text box no word for the return key of the keyboard on the screen; Next "
            + "hands the keyboard on all the same."),
        .notPlanned(BackgroundElementContract.background, on: SpinnerContract.self,
            reason: "WinUI's progress ring paints its Background as its "
            + "track, no ground under its frame."),
        .partial(BackgroundElementContract.background, on: CanvasContract.self,
            missing: "A brush fills the canvas with its first color alone."),
        .partial(VisualElementContract.accessibilityPresence, on: SpinnerContract.self,
            missing: Self.partsStayMet),
        .partial(VisualElementContract.accessibilityPresence, on: DatePickerContract.self,
            missing: Self.partsStayMet),
        .partial(VisualElementContract.accessibilityPresence, on: SearchFieldContract.self,
            missing: Self.partsStayMet),
        .partial(VisualElementContract.accessibilityPresence, on: StepperContract.self,
            missing: Self.partsStayMet),
        .partial(VisualElementContract.accessibilityPresence, on: TimePickerContract.self,
            missing: Self.partsStayMet),
        .notPlanned(BackgroundElementContract.background, on: CapsuleContract.self, reason: figurePaintsNoGround),
        .notPlanned(BackgroundElementContract.background, on: EllipseContract.self, reason: figurePaintsNoGround),
        .notPlanned(BackgroundElementContract.background, on: ImageContract.self,
            reason: "WinUI's picture paints the picture alone, no ground around it."),
        .notPlanned(BackgroundElementContract.background, on: LineContract.self, reason: figurePaintsNoGround),
        .notPlanned(BackgroundElementContract.background, on: PathContract.self, reason: figurePaintsNoGround),
        .notPlanned(BackgroundElementContract.background, on: PolygonContract.self, reason: figurePaintsNoGround),
        .notPlanned(BackgroundElementContract.background, on: PolylineContract.self, reason: figurePaintsNoGround),
        .notPlanned(BackgroundElementContract.background, on: ProgressBarContract.self,
            reason: "WinUI's progress bar paints its Background as its track, no "
            + "ground under its frame."),
        .notPlanned(BackgroundElementContract.background, on: RectangleContract.self, reason: figurePaintsNoGround),
        .unrealized(BackgroundElementContract.background, on: WebViewContract.self,
            why: "WebView2 is no control and takes no Background: what shows "
            + "where its page paints nothing is its DefaultBackgroundColor, which the backend does not set yet."),
        .unrealized(VisualElementContract.ignoresInput, on: SpinnerContract.self, why: hitOnlyWherePainted),
        .partial(DatePickerContract.format,
            missing: "WinUI writes the long and the short day in the user's own way, and the medium as the short."),
        .partial(ViewContract.interaction,
            missing: "A wheel's notch steps nothing: a wheel reaches the layout as WinUI's own scroller takes it, "
            + "its tracker's - a notch goes as far as the platform scrolls for it, and the tracker tells no notch."),
        .complete(LayoutContract.itemDismissed),
        .complete(LayoutContract.itemDragUpdated),
        .complete(LayoutContract.settled),
        .complete(EnabledElementContract.isEnabled, on: MenuContract.self),
        .complete(TextElementContract.text, on: MenuContract.self),
        .complete(IconElementContract.icon, on: MenuContract.self),
        .complete(MenuBarContract.order),
        .complete(PresentedElementContract.isPresented, on: SheetContract.self),
        .complete(PresentedElementContract.isPresentedChanged, on: SheetContract.self),
        .complete(NavigationStackContract.popped),
    ]

    /// A page's, a presentation's, a scene's and the rest, in order.
    private static let pageRecords: [HostRecord] = [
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
        .partial(TextAlignmentElementContract.horizontalTextAlignment, on: SearchFieldContract.self,
            missing: "The placeholder stands at the start: "
            + "AutoSuggestBox's text box template aligns only the words typed."),
        .complete(SessionElementContract.activated, on: SceneContract.self),
        .complete(SessionElementContract.deactivated, on: SceneContract.self),
        .complete(SessionElementContract.stopped, on: SceneContract.self),
        .complete(SceneContract.windowClosed),
        .complete(BackgroundElementContract.background, on: TextSpanContract.self),
        .complete(LetterSpacingElementContract.letterSpacing, on: TextSpanContract.self),
        .complete(PickerContract.kind),
        .notPlanned(PickerContract.iconSides, where: PickerContract.kind, is: .segmented, reason: Self.selectorsPicture),
        .notPlanned(PickerContract.iconSides, where: PickerContract.kind, is: .tabBar, reason: Self.selectorsPicture),
        .complete(ToggleContract.kind),
        .complete(ShortcutElementContract.keyboardShortcut, on: ToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ToggleContract.self),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .switch, reason: Self.formsPicture),
        .notPlanned(IconElementContract.icon, where: ToggleContract.kind, is: .checkbox, reason: Self.formsPicture),
        .complete(FontElementContract.fontAttributes, on: TextSpanContract.self),
        .complete(FontElementContract.fontWeight, on: TextSpanContract.self),
        .complete(FontElementContract.textRole, on: TextSpanContract.self),
        .complete(FontElementContract.fontFamily, on: TextSpanContract.self),
        .complete(FontElementContract.fontSize, on: TextSpanContract.self),
        .notPlanned(FontElementContract.isFontAutoScalingEnabled, on: TextSpanContract.self,
            reason: "WinUI scales a text's runs with the text: a run has no text scaling of its own."),
        .complete(TextElementContract.text, on: TextSpanContract.self),
        .complete(TextualElementContract.textCase, on: TextSpanContract.self),
        .complete(TextColorElementContract.textColor, on: TextSpanContract.self),
        .complete(TextDecorationsElementContract.textDecorations, on: TextSpanContract.self),
        .complete(SidebarViewContract.showsSidebar),
        .complete(SidebarViewContract.showsSidebarChanged),
        .complete(SidebarViewContract.showsSidebarToggle),
        .partial(SidebarViewContract.sidebarBackground, missing: Self.paneHasNoGlass),
        .partial(SidebarViewContract.sidebarOverlayBackground, missing: Self.paneHasNoGlass),
        .complete(SidebarViewContract.sidebarOverlays),
        .complete(TabViewContract.selectedTab),
        .complete(TabViewContract.selectedTabChanged),
        .complete(TabViewContract.tabShownInstead),
        .partial(TextFieldContract.isPassword,
            missing: "A PasswordBox has no read-only state, alignment, case, caret or selection: a password field keeps "
            + "none of these."),
        .notPlanned(TextFieldElementContract.showsClearButton, on: TextFieldContract.self,
            reason: "WinUI's text box shows its own button that empties it while the user types in it, and no property of "
            + "it says when."),
        .notPlanned(TextFieldElementContract.showsClearButton, on: SearchFieldContract.self,
            reason: "WinUI's search box shows its own button that empties it while it holds words, and no property of "
            + "it takes the button away."),
        .partial(TimePickerContract.format,
            missing: "WinUI's time picker writes hours and minutes as the user's clock does, whatever the style asks: no seconds."),
        .complete(ToolbarGroupContract.barEdge),
        .complete(ToolbarSearchFieldContract.collapses),
        .complete(ToolbarGroupContract.order),
        .complete(ToolbarGroupContract.pane),
        .complete(ToolbarGroupContract.hidesWithSidebar),
        .complete(EnabledElementContract.isEnabled, on: ToolbarGroupContract.self),
        .complete(ToolbarGroupContract.position),
        .complete(ToolbarGroupContract.standsAlone),
        .complete(TextAndIconElementContract.shows, on: ToolbarButtonContract.self),
        .complete(ToggleElementContract.isOn, on: ToolbarToggleContract.self),
        .complete(TextAndIconElementContract.shows, on: ToolbarToggleContract.self),
        .complete(ToggleElementContract.toggled, on: ToolbarToggleContract.self),
        .complete(ViewContract.layoutBody),
        .complete(IconElementContract.icon, on: ToolbarLabelContract.self),
        .complete(TextElementContract.text, on: ToolbarLabelContract.self),
        .notPlanned(EnabledElementContract.isEnabled, on: WebViewContract.self,
            reason: "WinUI's WebView2 is no control: it keeps no enabled state, and "
            + "its page takes the user's hand whatever the tree says."),
        .notPlanned(ViewContract.panTouchCount, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.longPressed, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.panUpdated, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.interaction, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.pinchUpdated, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(HoverElementContract.pointerEntered, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(HoverElementContract.pointerExited, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.pointerMoved, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.pointerPressed, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.pointerReleased, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.rotationUpdated, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.swipeDirections, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.swipeThreshold, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.swiped, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.tapCount, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.takesOneTapPerRun, on: WebViewContract.self, reason: webViewTakesTheHand),
        .notPlanned(ViewContract.tapped, on: WebViewContract.self, reason: webViewTakesTheHand),
        .complete(SessionElementContract.activated, on: WindowContract.self),
        .partial(BackgroundElementContract.background, on: WindowContract.self, missing: "WinUI has no glass: a window of glass shows the desktop acrylic "
            + "at the glass's fallback thickness."),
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
    ]

    /// What a sidebar view's pane leaves out of a material.
    static let glassAsAcrylic = "WinUI uses in-app acrylic at the fallback thickness for glass."
    static let paneHasNoGlass = "WinUI has no glass: a pane of glass shows the in-app acrylic at its fallback thickness."

    /// Why a figure takes no background on WinUI.
    static let figurePaintsNoGround = "A WinUI shape is its figure alone: it paints no ground around it."

    /// Why an activity ring's press is not let through as the tree says.
    static let hitOnlyWherePainted = "WinUI hands the activity ring only the presses on its turning arc: the "
        + "ring's middle, where a press is read, is never pressed, so there is nothing to let through."

    /// Why a search box's caret is not the program's.
    static let searchCaret = "WinUI's search box keeps its caret in the text box of its template, and offers no "
        + "caret or selection of its own."

    /// Why a web view hears none of the user's hand as a view does.
    static let webViewTakesTheHand = "WebView2 gives the user's hand to its page: listened to by WinUI, it ends the "
        + "process (fail-fast in Microsoft.UI.Xaml.Controls)."

    /// What WinUI's registry says it realizes: the export's content.
    @MainActor static var declaration: HostDeclaration {
        let registry = WinUIRegistrations.registry
        return HostDeclaration(
            realization: registry.realization, shared: registry.sharedNames,
            acts: (HostActs.performed + HostActs.files + HostActs.network + [ItemsViewContract.scrollTo]).map(\.name))
    }

    /// Why a control left out with its children is left out alone: WinUI has no property that leaves out a
    /// subtree, and the host reaches into no template's parts.
    private static let partsStayMet =
        "Hidden with its contents, WinUI leaves out the control itself; the parts its template draws stay where "
        + "assistive technology meets them."

    /// What WinUI realizes, member by member: these records before what its registry says.
    @MainActor static var register: HostRegister {
        HostRegister(
            records: records,
            unrealized: unrealized + unregistered, notPlanned: notPlanned, byApplication: byApplication
        ).and(declaration)
    }
}
