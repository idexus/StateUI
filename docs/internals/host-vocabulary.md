# Host vocabulary

Every name a contract declares, which a host may be handed: a change of a contract shows here
as a line added or gone. What each platform does with them is the [platform
contract](../platform-contract.md).

<!-- vocabulary:begin -->
### Controls and structural nodes

`Anchor`, `Application`, `Button`, `ButtonMenu`, `Canvas`, `Capsule`,
`ColorPicker`, `ContextMenu`, `ControlContent`, `DatePicker`, `Ellipse`, `Grid`,
`Image`, `ItemsView`, `Layout`, `Line`, `Map`, `MapMarker`, `Menu`, `MenuBar`,
`MenuHeading`, `MenuItem`, `MenuPicker`, `MenuSeparator`, `MenuToggle`,
`NavigationStack`, `Overlay`, `Page`, `Path`, `Picker`, `Polygon`, `Polyline`,
`Popover`, `ProgressBar`, `Rectangle`, `SafeAreaInset`, `Scene`, `ScrollEdge`,
`ScrollView`, `SearchField`, `Separator`, `Sheet`, `SidebarView`, `Slider`,
`Spacer`, `Spinner`, `SplitDivider`, `SplitView`, `Stack`, `Stepper`, `Surface`,
`TabView`, `Text`, `TextEditor`, `TextField`, `TextSpan`, `TextSpans`,
`TimePicker`, `Toggle`, `Toolbar`, `ToolbarButton`, `ToolbarGroup`,
`ToolbarLabel`, `ToolbarSearchField`, `ToolbarSpacer`, `ToolbarToggle`,
`WebView`, `Window`, `ZStack`.

### Properties

`accessibilityActions`, `accessibilityHeading`, `accessibilityHint`,
`accessibilityIdentifier`, `accessibilityLabel`, `accessibilityPresence`,
`accessibilityRole`, `accessibilityValue`, `address`, `adjustments`, `after`,
`allowsDrop`, `area`, `backButtonTitle`, `background`, `barBackground`,
`barEdge`, `barForegroundColor`, `barGroupSpacing`, `barItemLook`,
`bottomBarGroupSpacing`, `bottomBarItemLook`, `choosesOpacity`, `clipsContent`,
`collapses`, `color`, `columns`, `columnSpacing`, `contentMode`, `cornerRadius`,
`dash`, `dashPhase`, `data`, `date`, `dividerLook`, `dividerThickness`,
`dragText`, `drawing`, `droppedFileTypes`, `edge`, `edges`, `endReachedWithin`,
`fill`, `fillRule`, `floatsOnTop`, `fontAttributes`, `fontFamily`, `fontSize`,
`fontWeight`, `format`, `from`, `geometryTransform`, `gridColumn`,
`gridColumnSpan`, `gridRow`, `gridRowSpan`, `growsWithText`, `height`,
`hidesWhenInactive`, `hidesWithSidebar`, `horizontalAlignment`,
`horizontalScrollIndicator`, `horizontalTextAlignment`, `icon`, `icons`,
`iconSide`, `iconSides`, `iconSize`, `iconSpacing`, `ignoresInput`,
`ignoresSafeArea`, `imagery`, `inputPurpose`, `isAnimating`, `isDraggable`,
`isEnabled`, `isFontAutoScalingEnabled`, `isMaximizable`, `isMinimizable`,
`isOn`, `isOpen`, `isPassword`, `isPresented`, `isReadOnly`, `isRefreshEnabled`,
`isRefreshing`, `isScrollEnabled`, `isSelectable`, `isSpellCheckEnabled`,
`isTextPredictionEnabled`, `isVisible`, `isZoomEnabled`, `items`, `itemsLayout`,
`keyboardShortcut`, `keysTaken`, `kind`, `language`, `layoutBodies`,
`layoutBody`, `layoutDirection`, `layoutFrame`, `letsInputThrough`,
`letterSpacing`, `lineAlignment`, `lineBreak`, `lineCap`, `lineHeight`,
`lineJoin`, `lineSpacing`, `lineWidth`, `localDragScope`, `localDropRefused`,
`localDropScope`, `location`, `longPressDuration`, `margin`, `maximum`,
`maximumHeight`, `maximumLength`, `maximumLines`, `maximumWidth`, `meaning`,
`menuOpening`, `minimum`, `minimumHeight`, `minimumWidth`, `mirrorsRightToLeft`,
`miterLimit`, `opacity`, `optionNumbers`, `options`, `order`, `orientation`,
`orientations`, `padding`, `pane`, `panTouchCount`, `parameters`, `pivotX`,
`pivotY`, `placeholder`, `placeholderColor`, `points`, `position`,
`preferredHeight`, `preferredWidth`, `presentationFrame`, `progress`, `region`,
`role`, `rotation`, `rotationX`, `rotationY`, `rows`, `rowSpacing`, `scale`,
`scaleX`, `scaleY`, `scrollOffset`, `selectedIndex`, `selectedItems`,
`selectedTab`, `selection`, `selectionMode`, `shape`, `shows`,
`showsBackButton`, `showsClearButton`, `showsCloseButton`, `showsContent`,
`showsMenuArrow`, `showsNavigationBar`, `showsSidebar`, `showsSidebarToggle`,
`showsTitle`, `showsTraffic`, `showsUserLocation`, `sidebarBackground`,
`sidebarOverlayBackground`, `sidebarOverlays`, `source`, `spacing`,
`splitLength`, `standsAlone`, `step`, `stroke`, `style`, `submitLabel`,
`subtitle`, `swipeDirections`, `swipeThreshold`, `takesOneTapPerRun`,
`tapCount`, `text`, `textCase`, `textColor`, `textDecorations`, `textRole`,
`time`, `tint`, `title`, `titlePosition`, `to`, `tooltip`, `transition`,
`transitionID`, `transitionScope`, `translationX`, `translationY`, `treatment`,
`userAgent`, `value`, `verticalAlignment`, `verticalScrollIndicator`,
`verticalTextAlignment`, `width`, `windowKind`, `windowValue`, `wraps`, `x`,
`y`, `zIndex`.

### Events

`accessibilityActionPerformed`, `accessibilityAdjusted`, `activated`,
`appearing`, `canGoBackChanged`, `canGoForwardChanged`, `clicked`, `closed`,
`closeRequested`, `colorChanged`, `contextChanged`, `created`, `dateChanged`,
`deactivated`, `destroying`, `detailsClicked`, `disappearing`, `dismissed`,
`dragEnded`, `dragEntered`, `dragExited`, `dragStarting`, `endReached`,
`filesDropped`, `focusWithinChanged`, `heldChanged`, `isFocusedChanged`,
`isPresentedChanged`, `itemActivated`, `itemDismissed`, `itemDragUpdated`,
`itemsReachChanged`, `keyboardVisibilityChanged`, `keyPressed`, `linkOpened`,
`localDropUpdated`, `locationClicked`, `longPressed`, `navigated`,
`navigatedFrom`, `navigatedTo`, `navigating`, `opened`, `panUpdated`,
`pinchUpdated`, `pointerEntered`, `pointerExited`, `pointerMoved`,
`pointerPressed`, `pointerReleased`, `popped`, `pressed`, `processTerminated`,
`refreshRequested`, `released`, `resized`, `rotationUpdated`, `scrollStopped`,
`selected`, `selectedIndexChanged`, `selectedItemsChanged`,
`selectedTabChanged`, `selectionChanged`, `settled`, `showsSidebarChanged`,
`stopped`, `submitted`, `swiped`, `tabShownInstead`, `tapped`, `textChanged`,
`textDropped`, `timeChanged`, `toggled`, `valueChanged`, `windowClosed`,
`windowCloseRequested`.

### Acts

`alert`, `announce`, `cancelCall`, `chooseAction`, `confirm`, `currentTime`,
`evaluateJavaScript`, `focus`, `goBack`, `goForward`, `handlerFailed`,
`hideOnScreenKeyboard`, `launchAddress`, `launchFile`, `moveToRegion`,
`openFiles`, `persistSceneValue`, `persistValue`, `presentationSample`,
`prompt`, `readClipboard`, `readFile`, `reload`, `replaceFile`, `saveFile`,
`scrollTo`, `sendRequest`, `share`, `unfocus`, `useAccentColor`, `useTheme`,
`utcOffset`, `writeClipboard`.
<!-- vocabulary:end -->
