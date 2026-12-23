// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
import CStateUIAndroid
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance

/// What the Android driver reads of a member's value: from the view Android holds - a control's state, a view's
/// transform, its node's words as TalkBack reads them - never from what the host last wrote.
/// Design: docs/design/platforms/android/conformance.md#what-the-driver-reads
extension AndroidDriver {
    /// How the bar's search `element` stands: Android's bar shows its magnifier, whatever the search says.
    private func searchCollapses(_ element: MountedElement) throws -> SearchCollapse {
        let field = (element.native as? AndroidElement)?.view
        var root = element
        while let parent = root.parent { root = parent }
        guard let field, Self.bars(in: root).contains(where: { $0.search === field }) else {
            throw DriverCannot(reading: ToolbarSearchFieldContract.collapses.token, of: element)
        }
        return .always
    }

    /// Which bar shows the search `search`, read from what the toolkit holds: its field in a bar, or its magnifier.
    func bar(showing search: MountedElement) throws -> BarPlace? {
        guard let field = (search.native as? AndroidElement)?.view, let page = search.enclosing(type: .page) else { return nil }
        // Android's search action holds the field as its action view, folded or not.
        func shows(_ bar: AndroidBarView?) -> Bool {
            guard let bar else { return false }
            return Java.frame {
                let find = Java.method(Java.findClass("android/view/Menu"), "findItem", "(I)Landroid/view/MenuItem;")
                let view = Java.method(Java.findClass("android/view/MenuItem"), "getActionView", "()Landroid/view/View;")
                guard let menu = Java.callObject(bar.reference, TestMenus.getMenu),
                      let item = Java.callObject(menu, find, .int(Int32.max)), let held = Java.callObject(item, view)
                else { return false }
                return Java.jni.IsSameObject(Java.env, held, field.reference) != 0
            }
        }
        if shows((search.enclosing(type: .toolbar)?.native as? AndroidElement)?.view as? AndroidBarView) { return .content }
        if shows(((page.native as? AndroidElement)?.view as? AndroidPageView)?.toolbar) { return .foot }
        return shows(Self.bar(over: page)) ? .top : nil
    }

    func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? {
        if property == ToolbarSearchFieldContract.collapses.token { return try searchCollapses(element).memberValue }
        if element.type == .menuPicker { return try rowsHold(property, element) }
        if [.menuItem, .menuToggle, .toolbarButton, .toolbarToggle, .toolbarLabel].contains(element.type) { return try itemHolds(property, element) }
        if [.barBackground, .barForegroundColor].contains(property) {
            return Self.barHolds(property, of: element)
        }
        if element.type == .page,
           [.showsBackButton, .showsCloseButton, .showsNavigationBar, .showsTitle, .titlePosition].contains(property) {
            return Self.pageBarHolds(property, of: element)
        }
        if property == PageElementContract.title.token || property == .icon, let tabs = element.parent, tabs.type == .tabView {
            return try tabHolds(property, of: element, in: tabs)
        }
        if element.type == .window, property == WindowContract.title.token { return Self.activityTitle() }
        if element.type == .window, property == .background { return Self.windowBackground() }
        if element.type == .sheet, property == .background {
            guard let page = element.children.first, let runtime else { throw DriverCannot(reading: property, of: element) }
            return runtime.sheetsForTesting.groundForTesting(of: page).map { Self.material(argb: Int64($0)) }
        }
        if element.type == .textSpan { return try spanHolds(property, on: element) }
        let view = (element.native as? AndroidElement)?.view
        if let field = view as? AndroidDateFieldView, let held = try Self.dateFieldHolds(property, field) { return held }
        if let web = view as? AndroidWebView, let held = try Self.webHolds(property, web) { return held }
        switch (property, view) {
        case (.fill, let shape as AndroidShapeView):
            // The color the figure is drawn with - Android blurs nothing, so a blur's stand-in is that color.
            return shape.fillForTesting.flatMap(Color.init(memberValue:)).map { StandIns.material(painted: $0).memberValue }
        case (.isOn, let toggle as AndroidToggleView): return toggle.isOn.memberValue
        case (.shows, let button as AndroidToggleButtonView):
            return TextAndIconReading.said(text: !button.text.isEmpty, icon: button.showsPictureForTesting)
        // A Button's picture as it shows it; none shown - a button holding content, or one given none - is nothing.
        case (.icon, let button as AndroidButtonView):
            guard let shown = button.pictureForTesting else { return MemberValue.nothing }
            guard case .file(let name) = shown else { return nil }
            return .string(name)
        // A toggle's button shows the picture of the state it stands in: its off picture only while off.
        case (.icon, let button as AndroidToggleButtonView), (.offIcon, let button as AndroidToggleButtonView):
            if property == .offIcon, button.isOn { throw DriverCannot("read the off picture while it stands on") }
            guard case .file(let name)? = button.pictureForTesting else { return nil }
            return .string(name)
        case (.shows, let toggle as AndroidToggleView): return TextAndIconReading.said(text: !toggle.text.isEmpty, icon: false)
        case (ToggleContract.kind.token, is AndroidSwitchView): return ToggleForm.switch.kind.memberValue
        case (ToggleContract.kind.token, is AndroidCheckBoxView): return ToggleForm.checkbox.kind.memberValue
        case (ToggleContract.kind.token, is AndroidToggleButtonView): return ToggleForm.button.kind.memberValue
        // What the control is: Android's `Button`, or a link's text view, which is none.
        case (ButtonContract.kind.token, let button as AndroidButtonView):
            let plain = Java.jni.IsInstanceOf(Java.env, button.reference, JavaAPI.button) != 0
            return (plain ? ButtonKind.button : .link).memberValue
        case (LanguageElementContract.language.token, let words as AndroidTextualView): return Self.textLocale(of: words)
        case (.isPresented, let popover as AndroidPopoverView): return popover.windowShows.memberValue
        case (ButtonContract.role.token, let button as AndroidButtonView): return button.role.map(\.memberValue) ?? MemberValue.nothing
        case (.shows, let button as AndroidButtonView):
            return TextAndIconReading.said(text: !button.text.isEmpty, icon: button.showsPictureForTesting)
        // A button's picture, a Button's and a toggle's button's alike: alone, as its layer is laid out - its side,
        // the larger, in the driver's points; beside its words, the side its compound picture stands on and the gap.
        case (IconPlacementElementContract.iconSize.token, let button as AndroidTextualView) where Self.picturesAButton(button):
            return Java.frame { () -> MemberValue? in
                guard let layer = Java.callObject(button.reference, TestJava.getForeground) else { return nil }
                let side = max(Java.callInt(layer, TestJava.getLayerWidth, .int(0)),
                               Java.callInt(layer, TestJava.getLayerHeight, .int(0)))
                return (Double(side) / 2).memberValue
            }
        case (IconPlacementElementContract.iconSide.token, let button as AndroidTextualView) where Self.picturesAButton(button):
            return Java.frame { () -> MemberValue? in
                guard let drawables = Java.callObject(button.reference, TestJava.getCompoundDrawablesRelative) else { return nil }
                let sides: [IconSide] = [.start, .top, .end, .bottom]
                return sides.indices.first { index in
                    let drawable = Java.jni.GetObjectArrayElement(Java.env, drawables, jsize(index))
                    defer { Java.release(local: drawable) }
                    return drawable != nil
                }.map { sides[$0].memberValue }
            }
        case (IconPlacementElementContract.iconSpacing.token, let button as AndroidTextualView) where Self.picturesAButton(button):
            let gap = Java.callInt(button.reference, TestJava.getCompoundDrawablePadding)
            return (Double(gap) / AndroidRuntime.density).memberValue
        case (.showsMenuArrow, let button as AndroidButtonView):
            return Java.callStaticBool(Self.testMenus, Self.showsMenuArrow, .object(button.reference)).memberValue
        case (.value, let slider as AndroidSliderView): return slider.value.memberValue
        case (RangeElementContract.minimum.token, let slider as AndroidSliderView): return slider.minimum.memberValue
        case (RangeElementContract.maximum.token, let slider as AndroidSliderView): return slider.maximum.memberValue
        case (.value, let stepper as AndroidStepperView): return stepper.value.memberValue
        case (RangeElementContract.minimum.token, is AndroidStepperView), (RangeElementContract.maximum.token, is AndroidStepperView),
             (.step, is AndroidStepperView):
            throw DriverCannot(
                "read a stepper's range", because: "Android's stepper is two buttons, which hold none: an end turns one off")
        case (.isRefreshEnabled, let pulled as any AndroidRefreshing):
            return (pulled.refresh.map { Java.callBool($0.layout.reference, JavaAPI.isEnabled) } ?? false).memberValue
        case (.isRefreshing, let pulled as any AndroidRefreshing):
            return (pulled.refresh.map { Java.callBool($0.layout.reference, JavaAPI.isRefreshing) } ?? false).memberValue
        case (.scrollOffset, let scroll as AndroidScrollView):
            var offset = Point(x: 0, y: 0)
            for (scroller, across) in zip(scroll.scrollers, Self.ways(of: scroll)) {
                if across { offset.x = Double(Java.callInt(scroller.reference, JavaAPI.getScrollX)) / 2 }
                else { offset.y = Double(Java.callInt(scroller.reference, JavaAPI.getScrollY)) / 2 }
            }
            return offset.memberValue
        case (.selectedTab, let tabs as AndroidTabView): return Self.selectedTab(of: tabs)?.memberValue
        case (.progress, let bar as AndroidProgressBarView): return bar.progress.memberValue
        case (.showsSidebar, let split as AndroidSidebarView): return split.isPresented.memberValue
        case (.showsSidebarToggle, let split as AndroidSidebarView): return Self.sidebarBarOffersToggle(split).memberValue
        case (.sidebarOverlays, let split as AndroidSidebarView): return split.overlays.memberValue
        case (.sidebarBackground, let split as AndroidSidebarView):
            return split.grounds.beside.map { Self.material(argb: Int64(UInt32(bitPattern: $0))) }
        case (.sidebarOverlayBackground, let split as AndroidSidebarView):
            guard split.overlays, let drawer = split.heldViews().last else {
                throw DriverCannot("read the drawer's surface", because: "the sidebar stands beside the detail")
            }
            let argb = Java.callStaticLong(JavaAPI.views, Self.sidebarColor, .object(drawer.reference))
            return argb == Int64.min ? nil : Self.material(argb: argb)
        case (.selectedItems, let items as AndroidItemsView): return .strings(items.selectedForTesting)
        case (.selectionMode, let items as AndroidItemsView):
            // As the list's node tells TalkBack: Android's collection numbers its modes as StateUI does.
            return TestAccessibility.selectionMode(of: items).flatMap(SelectionMode.init(rawValue:))?.memberValue
        // A picture with frames runs them as its drawing says.
        case (ImageContract.isAnimating.token, let image as AndroidImageView): return image.running.memberValue
        case (SpinnerContract.isAnimating.token, let spinner as AndroidSpinnerView):
            // A spinner that runs is visible; one that stopped is invisible, and the host keeps no other trace.
            return (Java.callInt(spinner.reference, JavaAPI.getVisibility) == 0).memberValue
        case (.text, let text as AndroidTextualView): return text.text.memberValue
        // The return key as the field asks the keyboard for it: EditorInfo's actions, as the host writes them.
        case (.submitLabel, let field as AndroidTextInputView):
            let action = Java.callInt(field.reference, Self.getImeOptions) & 0xff
            let key: SubmitLabel = switch action {
            case 2: .go
            case 3: .search
            case 4: .send
            case 5: .next
            case 6: .done
            default: .automatic
            }
            return key.memberValue
        // Read only: the field offers a keyboard nothing to edit.
        case (.isReadOnly, let field as AndroidTextInputView):
            return (!Java.callBool(field.reference, Self.onCheckIsTextEditor)).memberValue
        case (.isSelectable, let text as AndroidTextView): return text.isSelectable.memberValue
        case (.fontSize, let text as AndroidTextualView):
            return Double(Java.callStaticFloat(Self.testText, Self.points, .object(text.reference))).rounded().memberValue
        case (.isFontAutoScalingEnabled, let text as AndroidTextualView):
            return try Self.scales(Java.callStaticInt(Self.testText, Self.scales, .object(text.reference)))
        case (.fontAttributes, let text as AndroidTextualView):
            return Self.attributes(of: text.reference).memberValue
        case (.fontWeight, let text as AndroidTextualView):
            return FontWeight(nearest: Double(Java.callStaticInt(Self.testText, Self.weight, .object(text.reference))))
                .memberValue
        case (.textColor, let text as AndroidTextualView):
            return Self.color(UInt32(bitPattern: Java.callInt(text.reference, Self.getCurrentTextColor))).memberValue
        case (.background, let view?):
            let held = Java.callStaticLong(Self.testPixels, Self.background, .object(view.reference))
            guard held >> 32 == 1 else { throw DriverCannot("read a background of no one color") }
            return StandIns.material(painted: Self.color(UInt32(truncatingIfNeeded: held))).memberValue
        case (.fontSize, let picker as AndroidPickerView), (.fontAttributes, let picker as AndroidPickerView),
             (.fontWeight, let picker as AndroidPickerView),
             (.isFontAutoScalingEnabled, let picker as AndroidPickerView),
             (.textColor, let picker as AndroidPickerView), (.horizontalTextAlignment, let picker as AndroidPickerView):
            return try Self.fieldHolds(property, of: picker)
        case (.fontFamily, is AndroidPickerView):
            throw DriverCannot("read a family", because: "Android's typeface keeps no family's name")
        case (.options, let picker as AndroidPickerView) where picker.kind != .menu:
            return Self.words(Self.choiceNames, of: picker).memberValue
        case (.icons, let picker as AndroidPickerView):
            return .values(Self.words(Self.shownWords, of: picker).indices.map { place in
                Self.pictures.first { name in
                    AndroidPictures.bitmap(.file(name)).map { Self.shows($0, at: place, of: picker) } ?? false
                }.map(MemberValue.string) ?? .nothing
            })
        case (.iconSides, let picker as AndroidPickerView):
            return Self.words(Self.shownWords, of: picker).indices.map { place in
                let side = Java.callStaticInt(Self.testPicker, Self.choiceSide, .object(picker.reference), .int(Int32(place)))
                return IconSide(rawValue: side) ?? .automatic
            }.memberValue
        case (.shows, let picker as AndroidPickerView):
            let words = Self.words(Self.shownWords, of: picker)
            return TextAndIconReading.said(
                text: words.contains { !$0.isEmpty }, icon: words.indices.contains { Self.shows(nil, at: $0, of: picker) })
        case (.selectedIndex, let picker as AndroidPickerView) where picker.kind != .menu:
            return Int(Java.callStaticInt(Self.testPicker, Self.chosenPlace, .object(picker.reference))).memberValue
        case (.options, let picker as AndroidPickerView): return Array(Self.rows(of: picker).dropFirst()).memberValue
        case (.placeholder, let picker as AndroidPickerView): return Self.rows(of: picker).first?.memberValue
        case (.selectedIndex, let picker as AndroidPickerView):
            // The title's row stands first: it is no choice.
            return (Int(Java.callInt(picker.reference, Self.getSelectedItemPosition)) - 1).memberValue
        case (.fontFamily, _ as AndroidTextualView):
            throw DriverCannot("read a family", because: "Android's typeface keeps no family's name")
        case (_, let view?):
            if let held = try Self.viewHolds(property, view) { return held }
            throw DriverCannot(reading: property, of: element)
        default: throw DriverCannot(reading: property, of: element)
        }
    }

    /// The slant and the digits a text view draws: its typeface's italic bit, and its font features.
    /// The language a view's words are set by, as Android holds it.
    static func textLocale(of words: AndroidTextualView) -> MemberValue? {
        guard let locale = Java.callObject(words.reference, JavaAPI.getTextLocale) else { return nil }
        let tag = Java.callObject(locale, JavaAPI.toLanguageTag)
        defer {
            Java.release(local: tag)
            Java.release(local: locale)
        }
        return LanguageTag(Java.text(tag)).memberValue
    }

    static func attributes(of view: jobject?) -> FontAttributes {
        var attributes = FontAttributes(rawValue: Java.callStaticInt(testText, style, .object(view)) & 2)
        if Java.callStaticBool(testText, digits, .object(view)) { attributes.insert(.monospacedDigits) }
        return attributes
    }

    /// The look of the words a picker's closed field shows: the row the spinner shows as selected.
    private static func fieldHolds(_ property: PropertyKey, of picker: AndroidPickerView) throws -> MemberValue? {
        let held: MemberValue?? = Java.frame {
            guard let row = Java.callObject(picker.reference, getSelectedView) else { return .none }
            switch property {
            case .fontSize: return Double(Java.callStaticFloat(testText, points, .object(row))).rounded().memberValue
            case .isFontAutoScalingEnabled:
                return try? Self.scales(Java.callStaticInt(testText, scales, .object(row)))
            case .fontAttributes: return attributes(of: row).memberValue
            case .fontWeight:
                return FontWeight(nearest: Double(Java.callStaticInt(testText, weight, .object(row)))).memberValue
            case .textColor: return color(UInt32(bitPattern: Java.callInt(row, getCurrentTextColor))).memberValue
            default:
                // Gravity's horizontal bits: center 1, start or left 3, end or right 5.
                guard let gravity = read(row, "gravity").flatMap(Int.init) else { return .some(nil) }
                return (gravity & 7 == 1 ? TextAlignment.center : gravity & 7 == 5 ? .end : .start).memberValue
            }
        }
        guard let held else { throw DriverCannot("read the field of a Picker showing no row") }
        return held
    }

    /// What every view holds: whether it shows, how opaque it is, whether it takes input, how it is moved, and what
    /// assistive technology meets - its node's words, as TalkBack reads them.
    private static func viewHolds(_ property: PropertyKey, _ view: AndroidView) throws -> MemberValue? {
        let reference = view.reference
        // How it shows and moves is the view's its parent holds - a list's pull to refresh.
        let float = { (method: jmethodID) in Double(Java.callFloat(view.outermost, method)) }
        switch property {
        // Shown: attached to a window, and neither it nor any view it stands in hidden.
        case .isVisible: return Java.callBool(view.outermost, isShown).memberValue
        case .opacity: return float(getAlpha).memberValue
        case .isEnabled: return Java.callBool(reference, isEnabled).memberValue
        // The direction Android resolved for the view: LAYOUT_DIRECTION_RTL is 1.
        case .layoutDirection:
            return (Java.callInt(reference, getLayoutDirection) == 1 ? LayoutDirection.rightToLeft : .leftToRight).memberValue
        case .translationX: return (float(getTranslationX) / 2).memberValue
        case .translationY: return (float(getTranslationY) / 2).memberValue
        case .rotation: return float(getRotation).memberValue
        case .rotationX: return float(getRotationX).memberValue
        case .rotationY: return float(getRotationY).memberValue
        case .scaleX: return float(getScaleX).memberValue
        case .scaleY: return float(getScaleY).memberValue
        case .scale:
            let (across, down) = (float(getScaleX), float(getScaleY))
            return (across == down ? across : 1).memberValue
        case .pivotX:
            // A share of the view's size, which Android keeps in pixels.
            let width = Double(view.frame.width)
            return (width > 0 ? float(getPivotX) / width : 0.5).memberValue
        case .pivotY:
            let height = Double(view.frame.height)
            return (height > 0 ? float(getPivotY) / height : 0.5).memberValue
        case .accessibilityLabel: return TestAccessibility.word("label", of: view).memberValue
        case .accessibilityHint: return TestAccessibility.word("hint", of: view).memberValue
        case .accessibilityIdentifier: return TestAccessibility.word("id", of: view).memberValue
        case .accessibilityRole:
            let kind = TestAccessibility.word("kind", of: view)
            return AccessibilityRole.allCases.first { AndroidView.accessibilityClass($0) == kind }?.memberValue
        case .accessibilityValue: return TestAccessibility.word("value", of: view).memberValue
        case .accessibilityPresence:
            // Android numbers a view's presence: met 1, hidden 2, hidden with everything in it 4.
            return switch Java.callInt(reference, JavaAPI.getImportantForAccessibility) {
            case 4: AccessibilityPresence.hiddenWithContents.memberValue
            case 2: AccessibilityPresence.hidden.memberValue
            default: AccessibilityPresence.element.memberValue
            }
        case .accessibilityHeading:
            throw DriverCannot("read a heading's level", because: "Android marks a heading, not its level")
        case .tooltip:
            return Java.frame {
                Java.callObject(reference, JavaAPI.getTooltipText).flatMap { Java.callObject($0, JavaAPI.toString) }
                    .map { Java.text($0) }
            }.memberValue
        default: return controlHolds(property, view)
        }
    }


    /// The plain color the activity's window shows behind its pages; nil where it shows none.
    static func windowBackground() -> MemberValue? {
        let argb = Java.callStaticLong(JavaAPI.environment, readWindowBackground, .object(TestContext.window.reference))
        guard argb != Int64.min else { return nil }
        let packed = UInt32(truncatingIfNeeded: argb)
        return StandIns.material(painted: Color(
            red: Int(packed >> 16 & 255), green: Int(packed >> 8 & 255), blue: Int(packed & 255),
            opacity: Double(packed >> 24 & 255) / 255)).memberValue
    }

    /// The color `argb` as a material.
    static func material(argb: Int64) -> MemberValue {
        let packed = UInt32(truncatingIfNeeded: argb)
        return Material.color(Color(
            red: Int(packed >> 16 & 255), green: Int(packed >> 8 & 255), blue: Int(packed & 255),
            opacity: Double(packed >> 24 & 255) / 255)).memberValue
    }

    static let sidebarColor = Java.staticMethod(JavaAPI.views, "sidebarColor", "(Landroid/view/View;)J")

    static let readWindowBackground = Java.staticMethod(
        JavaAPI.environment, "windowBackground", "(Landroid/app/Activity;)J")
    static let night = Java.staticMethod(JavaAPI.environment, "night", "(Landroid/content/Context;)Z")

    /// The activity's title, as the system's recent tasks show it.
    static func activityTitle() -> MemberValue? {
        Java.frame {
            Java.callObject(TestContext.window.reference, getTitle).flatMap { Java.callObject($0, JavaAPI.toString) }
                .map { .string(Java.text($0)) }
        }
    }

    static let getSelectedView = Java.method(
        Java.findClass("android/widget/AdapterView"), "getSelectedView", "()Landroid/view/View;")
    static let getTitle = Java.method(Java.findClass("android/app/Activity"), "getTitle", "()Ljava/lang/CharSequence;")
    static let isShown = Java.method(JavaAPI.view, "isShown", "()Z")
    static let getLayoutDirection = Java.method(JavaAPI.view, "getLayoutDirection", "()I")
    static let onCheckIsTextEditor = Java.method(JavaAPI.view, "onCheckIsTextEditor", "()Z")
    static let getImeOptions = Java.method(JavaAPI.textView, "getImeOptions", "()I")
    static let getTranslationX = Java.method(JavaAPI.view, "getTranslationX", "()F")
    static let getTranslationY = Java.method(JavaAPI.view, "getTranslationY", "()F")
    static let getRotation = Java.method(JavaAPI.view, "getRotation", "()F")
    static let getRotationX = Java.method(JavaAPI.view, "getRotationX", "()F")
    static let getRotationY = Java.method(JavaAPI.view, "getRotationY", "()F")
    static let getScaleX = Java.method(JavaAPI.view, "getScaleX", "()F")
    static let getScaleY = Java.method(JavaAPI.view, "getScaleY", "()F")
    static let getPivotX = Java.method(JavaAPI.view, "getPivotX", "()F")
    static let getPivotY = Java.method(JavaAPI.view, "getPivotY", "()F")
    static let testText = Java.findClass("stateui/android/test/TestText")
    static let points = Java.staticMethod(testText, "points", "(Landroid/widget/TextView;)F")
    static let style = Java.staticMethod(testText, "style", "(Landroid/widget/TextView;)I")
    static let digits = Java.staticMethod(testText, "digits", "(Landroid/widget/TextView;)Z")
    static let weight = Java.staticMethod(testText, "weight", "(Landroid/widget/TextView;)I")
    static let scales = Java.staticMethod(testText, "scales", "(Landroid/widget/TextView;)I")
    static let primaryWords = Java.staticMethod(testText, "primaryWords", "(Landroid/content/Context;)I")

    /// Whether a size follows the user's font scale, as the test reads it: 1, 0, or -1 where Android cannot say.
    static func scales(_ held: Int32) throws -> MemberValue? {
        guard held >= 0 else { throw DriverCannot("read a size's unit", because: "Android says it from API 30") }
        return (held == 1).memberValue
    }
    static let getCurrentTextColor = Java.method(JavaAPI.textView, "getCurrentTextColor", "()I")

    /// A picker's rows' words as its spinner shows them, the title's first.
    private static func rows(of picker: AndroidPickerView) -> [String] {
        Java.frame {
            guard let rows = Java.callStaticObject(testPicker, pickerRows, .object(picker.reference)) else { return [] }
            return (0..<Java.jni.GetArrayLength(Java.env, rows)).map { index in
                Java.jni.GetObjectArrayElement(Java.env, rows, index).map { Java.text($0) } ?? ""
            }
        }
    }

    /// The words `read` answers for each option of `picker`.
    private static func words(_ read: jmethodID, of picker: AndroidPickerView) -> [String] {
        Java.frame {
            let words = Java.callStaticObject(testPicker, read, .object(picker.reference))
            defer { Java.release(local: words) }
            return Java.texts(words)
        }
    }

    /// Whether the option at `place` of `picker` shows `picture`, or any where it is nil.
    private static func shows(_ picture: JavaObject?, at place: Int, of picker: AndroidPickerView) -> Bool {
        Java.callStaticBool(
            testPicker, choiceShows, .object(picker.reference), .int(Int32(place)), .object(picture?.reference))
    }

    /// A color Android holds as 0xAARRGGBB.
    static func color(_ argb: UInt32) -> Color {
        Color(red: Int(argb >> 16 & 0xFF), green: Int(argb >> 8 & 0xFF), blue: Int(argb & 0xFF), opacity: Double(argb >> 24) / 255)
    }

    static let testPixels = Java.findClass("stateui/android/test/TestPixels")
    static let background = Java.staticMethod(testPixels, "background", "(Landroid/view/View;)J")
    static let pixels = Java.staticMethod(testPixels, "colors", "(Landroid/view/View;[I)[I")
    static let paintNothing = Java.staticMethod(testPixels, "paintNothing", "(Landroid/app/Activity;)V")

    /// Forgets every value the host keeps, before a case writes its own.
    func forgetWhatIsKept() {
        Java.callStatic(Self.testStore, Self.forget, .object(TestContext.window.reference))
    }

    static let testStore = Java.findClass("stateui/android/test/TestStore")
    static let forget = Java.staticMethod(testStore, "forget", "(Landroid/content/Context;)V")

    /// The words the host keeps under `key` for the next launch: a value of the application's from the
    /// preferences, one of the first scene's from the scenes kept beside them.
    func kept(_ key: String, inScene: Bool) throws -> String? {
        let context = TestContext.window.reference
        if inScene { return AndroidKeptValues.readScenes(context: context).scenes.first?.values[key]?.string }
        return AndroidKeptValues.word(key, context: context)
    }

    /// Whether `view` is a button standing a picture as a button does: a `Button`'s or a toggle's button.
    private static func picturesAButton(_ view: AndroidTextualView) -> Bool {
        view is AndroidButtonView || view is AndroidToggleButtonView
    }
}
