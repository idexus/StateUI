// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance

/// What the AppKit driver reads of every view: its transform as its layer holds it, what assistive technology
/// meets, a control's font and words' color, and the color behind it - each from AppKit itself.
/// Design: docs/design/platforms/appkit/conformance.md#what-the-driver-reads
extension AppKitDriver {
    static func viewHolds(_ property: PropertyKey, _ view: NSView, _ native: AppKitElement?) throws -> MemberValue? {
        switch property {
        case .translationX, .translationY, .rotation, .rotationX, .rotationY, .scale, .scaleX, .scaleY, .pivotX,
             .pivotY:
            guard let drawn = native?.drawing?.heldTransformForTesting else {
                throw DriverCannot("read a transform: the view's layer holds another")
            }
            return transform(property, drawn)
        case .accessibilityLabel, .accessibilityHint, .accessibilityIdentifier, .accessibilityPresence,
             .accessibilityRole, .accessibilityValue:
            guard let native else { return nil }
            return accessibility(property, native.accessibilityTarget(of: view), view, native)
        case .accessibilityHeading:
            throw DriverCannot("read a heading's level", because: "AppKit marks a heading, not its level")
        case .tooltip: return view.toolTip.memberValue
        case .isSelectable where view is AppKitTextView: return (view as! AppKitTextView).isSelectable.memberValue
        case .shows where view is AppKitSwitchView:
            // A switch's words stand beside it; its control stands where a picture would.
            return TextAndIconReading.said(text: !(view as! AppKitSwitchView).caption.isHidden, icon: false)
        case .shows where view is AppKitCheckBoxView:
            // A check box's image is its box: it stands where a picture would.
            return TextAndIconReading.said(text: !(view as! NSButton).title.isEmpty, icon: false)
        case .shows where view is AppKitToggleButtonView:
            let button = view as! NSButton
            return TextAndIconReading.said(
                text: !button.title.isEmpty, icon: button.image != nil && button.imagePosition != .noImage)
        case .shows where view is NSButton:
            let button = view as! NSButton
            return TextAndIconReading.said(
                text: button.imagePosition != .imageOnly, icon: button.image != nil && button.imagePosition != .noImage)
        case .keyboardShortcut where view is NSButton:
            let button = view as! NSButton
            return AppKitShortcuts.shortcut(key: button.keyEquivalent, modifiers: button.keyEquivalentModifierMask)?.memberValue
        case .showsMenuArrow where view is AppKitButtonView:
            return (view as! AppKitButtonView).showsMenuMark.memberValue
        case ButtonContract.role.token where view is NSButton:
            // As AppKit holds it: the destructive mark, the main action's accent, the way out's Escape.
            let button = view as! NSButton
            if button.hasDestructiveAction { return ButtonRole.destructive.memberValue }
            if button.bezelColor == .controlAccentColor { return ButtonRole.primary.memberValue }
            return button.keyEquivalent == "\u{1b}" ? ButtonRole.cancel.memberValue : MemberValue.nothing
        case .fontSize, .fontWeight, .fontAttributes, .fontFamily, .textColor:
            return try words(property, view)
        case .background:
            // A layout's blur or glass is a view of its own; a field and an editor fill their own; every other view
            // is its layer's color.
            if let surface = (view as? AppKitTravelingLayout)?.box.surface { return material(surface)?.memberValue }
            let fill: NSColor? = switch view.standingControl {
            case let field as AppKitTextFieldView: field.fill
            case let search as AppKitSearchFieldView: search.fill
            case let editor as AppKitTextEditorView: editor.textView.backgroundColor
            default: view.layer?.backgroundColor.flatMap { NSColor(cgColor: $0) }
            }
            return fill.map { Material.color(color($0)).memberValue }
        default:
            return try controlHolds(property, view)
        }
    }

    /// What a sidebar view's sidebar pane stands on: its blur or glass, else its layer's color.
    static func ground(of split: AppKitSidebarView) -> MemberValue? {
        if let surface = split.sidebarGroundForTesting.surface { return material(surface)?.memberValue }
        return split.sidebarLayerColorForTesting.flatMap { NSColor(cgColor: $0) }.map { Material.color(color($0)).memberValue }
    }

    /// The material a layout's box shows: its glass - how clear, its tint, whether it answers the user - or its
    /// blur, by the role standing for its thickness, in the color laid over it.
    static func material(_ surface: any AppKitBackdrop) -> Material? {
        if let glass = surface as? AppKitGlassView {
            var shown: Glass = glass.style == .clear ? .clear : .regular
            if let tint = glass.tint { shown = shown.tint(color(tint)) }
            return .glass(shown.isInteractive(glass.isInteractiveForTesting))
        }
        guard let view = surface as? AppKitMaterialView, let thickness = AppKitMaterialView.thickness(view.material)
        else { return nil }
        let blur = Blur(thickness)
        return .blur(view.wash.fill.color.map { blur.tint(color($0)) } ?? blur)
    }

    private static func transform(_ property: PropertyKey, _ drawn: HostDrawingTransform) -> MemberValue? {
        switch property {
        case .translationX: drawn.translationX.memberValue
        case .translationY: drawn.translationY.memberValue
        case .rotation: drawn.rotation.memberValue
        case .rotationX: drawn.rotationX.memberValue
        case .rotationY: drawn.rotationY.memberValue
        case .scale: (drawn.scaleX == drawn.scaleY ? drawn.scaleX : 1).memberValue
        case .scaleX: drawn.scaleX.memberValue
        case .scaleY: drawn.scaleY.memberValue
        case .pivotX: drawn.pivotX.memberValue
        case .pivotY: drawn.pivotY.memberValue
        default: nil
        }
    }

    /// What assistive technology meets of the view, as its accessibility object says it - left out with what it
    /// holds where a reader walking down from its parent meets nothing standing in it, but the parts the register
    /// records staying; a view the tree gives nothing to hold reads as it was said.
    private static func accessibility(
        _ property: PropertyKey, _ target: NSAccessibilityProtocol, _ view: NSView, _ native: AppKitElement
    ) -> MemberValue? {
        switch property {
        // A reader's server asks a control and its cell as one, through the control: its answer is what is said.
        case .accessibilityLabel: return ((target as? NSCell)?.controlView ?? target).accessibilityLabel().memberValue
        case .accessibilityHint: return target.accessibilityHelp().memberValue
        case .accessibilityRole:
            let role = target.accessibilityRole()
            if role == .splitter { return AccessibilityRole.adjustable.memberValue }
            return AccessibilityRole.allCases.first { AppKitElement.accessibilityRole($0) == role }?.memberValue
        case .accessibilityValue: return (target.accessibilityValue() as? String).memberValue
        case .accessibilityIdentifier: return target.accessibilityIdentifier().memberValue
        case .accessibilityPresence:
            guard !target.isAccessibilityElement() else { return AccessibilityPresence.element.memberValue }
            func met(_ node: Any) -> [NSAccessibilityProtocol] {
                guard let object = node as? NSAccessibilityProtocol else { return [] }
                let own = object.isAccessibilityElement() ? [object] : []
                return own + (object.accessibilityChildren() ?? []).flatMap(met)
            }
            // The view an element stands in: itself, a cell's control, else the view its parents lead to.
            func standing(_ object: Any?) -> NSView? {
                guard let object else { return nil }
                if let view = object as? NSView { return view }
                if let cell = object as? NSCell { return cell.controlView }
                return standing((object as? NSAccessibilityProtocol)?.accessibilityParent())
            }
            let inside = met(view.superview ?? view).filter { element in
                standing(element).map { $0 === view || $0.isDescendant(of: view) } == true
            }
            // Something met in it: left out alone. Nothing: left out with what it holds - read as it was said only
            // where the tree gives the view nothing to hold.
            let said = native.element.accessibilityDescription.presence == .hidden
            let alone = inside.isEmpty && native.element.children.isEmpty ? said : !inside.isEmpty
            return (alone ? AccessibilityPresence.hidden : .hiddenWithContents).memberValue
        default: return nil
        }
    }

    /// What `font` draws beyond its size, weight and family: its slant, and its digits of one width.
    static func attributes(of font: NSFont) -> FontAttributes {
        var attributes: FontAttributes = []
        if NSFontManager.shared.traits(of: font).contains(.italicFontMask) { attributes.insert(.italic) }
        let features = font.fontDescriptor.object(forKey: .featureSettings) as? [[NSFontDescriptor.FeatureKey: Int]]
        if features?.contains(where: {
            $0[.typeIdentifier] == kNumberSpacingType && $0[.selectorIdentifier] == kMonospacedNumbersSelector
        }) == true { attributes.insert(.monospacedDigits) }
        return attributes
    }

    /// A control's words as AppKit draws them: their font's size, weight, slant and family, and their color.
    private static func words(_ property: PropertyKey, _ view: NSView) throws -> MemberValue? {
        // A label draws its words in the attributes of its text; a control, in its own font and color; a view
        // wrapping one, in its control's.
        let label = (view as? AppKitTextView)?.attributedStringValue
        let attributes = label.flatMap { $0.length > 0 ? $0.attributes(at: 0, effectiveRange: nil) : nil }
        let presented: NSView = (view as? AppKitSwitchView)?.caption
            ?? (view as? AppKitAccessibilityPresenting)?.presentedControl ?? view
        let control = presented as? NSControl
        let text = presented as? NSTextView
        guard let font = attributes?[.font] as? NSFont ?? control?.font ?? text?.font else {
            throw DriverCannot("read the words of a \(type(of: view))")
        }
        switch property {
        case .fontSize: return Double(font.pointSize).memberValue
        case .fontFamily: return font.familyName.map { Name($0) }.memberValue
        case .fontWeight: return FontWeight(appKit: font.weight).memberValue
        case .fontAttributes: return Self.attributes(of: font).memberValue
        case .textColor:
            if let written = attributes?[.foregroundColor] as? NSColor { return color(written).memberValue }
            if let field = control as? NSTextField, let written = field.textColor { return color(written).memberValue }
            if let written = text?.textColor { return color(written).memberValue }
            if let picker = control as? NSDatePicker { return color(picker.textColor).memberValue }
            if let button = control as? NSButton, button.attributedTitle.length > 0,
               let written = button.attributedTitle.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor {
                return color(written).memberValue
            }
            return nil
        default: return nil
        }
    }

    /// The title of the tab the page or arrangement `element` stands on, as the window's row of tabs shows it.
    func tabTitle(of element: MountedElement, in tabs: MountedElement) throws -> MemberValue? {
        let control = try controller(of: element).tabRowForTesting.controlForTesting
        guard let place = tabs.children.firstIndex(where: { $0 === element }), place < control.segmentCount else {
            throw DriverCannot(reading: PageElementContract.title.token, of: element)
        }
        return control.label(forSegment: place)?.memberValue
    }

    /// The rows of a picker's group as its menu shows them now, in order.
    func shownRows(of picker: MountedElement) -> [NSMenuItem] {
        let items = (picker.native as? AppKitElement)?.platformOptionItems.values.map { $0 } ?? []
        return items.filter { $0.menu != nil }.sorted { $0.menu!.index(of: $0) < $1.menu!.index(of: $1) }
    }

    /// The row at `place` of a picker's group as its menu shows it now.
    func shownRow(_ place: Int, of picker: MountedElement) throws -> NSMenuItem {
        let rows = shownRows(of: picker)
        guard rows.indices.contains(place) else { throw DriverCannot(.choose(place), on: picker) }
        return rows[place]
    }

    /// What a picker's group in a menu holds, as its rows hold it: their words, the one whose state is on, whether
    /// they can be chosen.
    func rowsHold(_ property: PropertyKey, _ picker: MountedElement) throws -> MemberValue? {
        let rows = shownRows(of: picker)
        switch property {
        case .options: return .strings(rows.map(\.title))
        case .icons: return pictures(rows.map(\.image))
        case .selectedIndex: return (rows.firstIndex { $0.state == .on } ?? -1).memberValue
        case .isEnabled: return rows.allSatisfy(\.isEnabled).memberValue
        default: throw DriverCannot(reading: property, of: picker)
        }
    }

    /// What a menu's entry or a toolbar's item holds, as its NSMenuItem or NSToolbarItem holds it.
    func itemHolds(_ property: PropertyKey, _ element: MountedElement) throws -> MemberValue? {
        if [.menuItem, .menuToggle, .menu, .menuHeading].contains(element.type), let item = (element.native as? AppKitElement)?.platformMenuItem {
            switch property {
            case .text: return item.title.memberValue
            case .isEnabled: return item.isEnabled.memberValue
            case .isOn: return (item.state == .on).memberValue
            case .keyboardShortcut:
                return AppKitShortcuts.shortcut(key: item.keyEquivalent, modifiers: item.keyEquivalentModifierMask)?.memberValue
            case .accessibilityIdentifier: return item.accessibilityIdentifier().memberValue
            case .icon: return pictureName(item.image)
            case ActionElementContract.role.token:
                let words = item.attributedTitle
                let red = words.flatMap { $0.length > 0 ? $0.attribute(.foregroundColor, at: 0, effectiveRange: nil) : nil }
                let destructive = (red as? NSColor) == .systemRed
                return (destructive ? ActionRole.destructive : .normal).memberValue
            default: break
            }
        }
        // Words on a bar: the label its toolbar item or its foot's strip shows.
        if element.type == .toolbarLabel {
            let identifier = "StateUI.action.\(element.mount)"
            let item = try controller(of: element).toolbarForTesting.itemForTesting(NSToolbarItem.Identifier(identifier))
            let foot = strip(holding: element)?.controlForTesting(identifier)
            if let label = item?.view as? AppKitBarLabel ?? foot as? AppKitBarLabel {
                switch property {
                case .text: return label.words.stringValue.memberValue
                case .icon: return pictureName(label.picture.image)
                default: break
                }
            }
        }
        // A setting on the strip at a page's foot: its two-state button, or its item behind More.
        if element.type == .toolbarToggle, property == .isOn,
           let foot = strip(holding: element)?.controlForTesting("StateUI.action.\(element.mount)") {
            if let button = foot as? NSButton { return (button.state == .on).memberValue }
            if let item = foot as? NSMenuItem { return (item.state == .on).memberValue }
        }
        if [.toolbarButton, .toolbarToggle].contains(element.type),
           let item = try controller(of: element).toolbarForTesting
               .itemForTesting(NSToolbarItem.Identifier("StateUI.action.\(element.mount)")) {
            switch property {
            case .text: return item.label.memberValue
            case .isEnabled: return item.isEnabled.memberValue
            case .icon: return pictureName(item.image)
            case .keyboardShortcut: return element.value(.keyboardShortcut)
            case .isOn: return item.menuFormRepresentation.map { ($0.state == .on).memberValue }
            case .showsMenuArrow: return ((item as? NSMenuToolbarItem)?.showsIndicator == true).memberValue
            case .shows:
                // Words beside its picture: a Mac's toolbar shows them as its user sets the whole toolbar.
                if element.value(.shows).flatMap(TextAndIconShown.init(memberValue:)) == .textAndIcon {
                    throw DriverCannot(
                        "show an item's words beside its picture",
                        because: "a Mac shows a toolbar's words beside its pictures as its user sets the whole toolbar")
                }
                return TextAndIconReading.said(text: item.image == nil && !item.title.isEmpty, icon: item.image != nil)
            default: break
            }
        }
        throw DriverCannot(reading: property, of: element)
    }

    /// A color AppKit holds, in sRGB, as StateUI's.
    static func color(_ native: NSColor) -> Color {
        let rgb = native.usingColorSpace(.sRGB) ?? native
        func channel(_ value: CGFloat) -> Int { Int((value * 255).rounded()) }
        return Color(
            red: channel(rgb.redComponent), green: channel(rgb.greenComponent), blue: channel(rgb.blueComponent),
            opacity: Double(rgb.alphaComponent))
    }
}

#endif
