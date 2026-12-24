// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIWinUI
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@_spi(Host) import StateUIConformance

/// What the WinUI driver reads of a member: from the control WinUI holds, by the relay's reader - else from what the
/// host keeps, which `byHost` says read by read, and what a window keeps for the next start, read where the host
/// keeps it.
/// Design: docs/design/platforms/winui/conformance.md#what-the-driver-reads
extension WinUIDriver {
    /// How the bar's search `element` stands: always collapsed while its bar shows its magnifier, else as its box.
    private func searchCollapses(_ element: MountedElement) throws -> SearchCollapse {
        let field = (element.native as? WinUIElement)?.view
        if let bar = ((element.enclosing(type: .toolbar)?.native as? WinUIElement)?.view as? WinUIToolbarView)?.bar {
            return bar.standing == .folded ? .always : .automatic
        }
        guard let field, let page = element.enclosing(type: .page) else {
            throw DriverCannot(reading: ToolbarSearchFieldContract.collapses.token, of: element)
        }
        if let foot = ((page.native as? WinUIElement)?.view as? WinUIPageView)?.toolbar, foot.search === field {
            return foot.standing == .folded ? .always : .automatic
        }
        return stateui_winui_title_bar_middle_holds(try window(of: page).titleBar.handle, field.handle) ? .automatic : .always
    }

    /// Which bar shows the search `search`, read from what the toolkit holds: its field in a bar, or its magnifier.
    func bar(showing search: MountedElement) throws -> BarPlace? {
        guard let box = (search.native as? WinUIElement)?.view as? WinUISearchFieldView, let page = search.enclosing(type: .page)
        else { return nil }
        let words = CoreLink().chromeWords.search
        let shows = { (bar: WinUIBottomToolbarView) in
            bar.search === box && (stateui_winui_is_loaded(box.handle) || bar.drawn.contains { $0.title == words })
        }
        if let bar = ((search.enclosing(type: .toolbar)?.native as? WinUIElement)?.view as? WinUIToolbarView)?.bar {
            return shows(bar) ? .content : nil
        }
        if let foot = ((page.native as? WinUIElement)?.view as? WinUIPageView)?.toolbar, shows(foot) { return .foot }
        let bar = try window(of: page).titleBar
        let stands = stateui_winui_title_bar_middle_holds(bar.handle, box.handle) || bar.drawn.contains { $0.title == words }
        return stands ? .top : nil
    }

    func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? {
        if property == ToolbarSearchFieldContract.collapses.token { return try searchCollapses(element).memberValue }
        // What WinUI holds nothing of is not read: the case does not apply here.
        if platformHasNone["read \(property.memberName) of \(element.type.name)"] != nil {
            throw DriverCannot(reading: property, of: element)
        }
        if let value = backendHolds(property, on: element) { return value }
        if property == ZStackContract.localDropRefused.token, let surface = (element.native as? WinUIElement)?.view {
            return stateui_winui_refuses_parts(surface.handle).memberValue
        }
        let view = (element.native as? WinUIElement)?.view
        let cannot = DriverCannot(reading: property, of: element)
        switch element.type {
        case .textSpan:
            if let held = try spanHolds(property.memberName, element) { return held }
            throw cannot
        case .menuItem, .menuToggle, .menu:
            if let held = try menuHolds(property.memberName, element) { return held }
            throw cannot
        case .menuPicker:
            return try rowsHold(property.memberName, element)
        case .toolbarToggle where property == .isOn && footPlace(of: element) != nil:
            guard let foot = footPlace(of: element) else { throw cannot }
            let checked = stateui_winui_bar_action_checked(foot.bar.handle, Int32(foot.place))
            guard checked >= 0 else { throw cannot }
            return (checked == 1).memberValue
        case .toolbarButton, .toolbarToggle, .toolbarLabel:
            if let held = try actionHolds(property.memberName, element) { return held }
            throw cannot
        case .toolbarGroup where property.memberName == "standsAlone":
            // A lone item's own stands bare on its bar - the window's, or the one at its page's foot; a group its
            // author declared, on a capsule.
            guard let first = element.children.first else { throw cannot }
            if let place = try actionPlace(of: first) {
                return (try read(window(of: first).titleBar, "action \(place) capsule") == "bare").memberValue
            }
            guard let foot = footPlace(of: first) else { throw cannot }
            return (try read(foot.bar, "action \(foot.place) capsule") == "bare").memberValue
        case .window:
            if let held = try windowHolds(property.memberName, element) { return held }
            throw cannot
        case .sheet where property.memberName == "background":
            return Self.ground(try read(sheet(of: element), "ground"))
        case .page, .navigationStack, .sidebarView, .tabView:
            if let held = try pageHolds(property.memberName, element, view) { return held }
        // A toolbar standing in content wears a bar's look itself, on the row its panel holds: its ground, and the
        // color its actions' words draw in - the first's, as each one that can be chosen takes the bar's.
        case .toolbar where property == .barBackground:
            guard let toolbar = view as? WinUIToolbarView else { throw cannot }
            return Self.ground(try read(toolbar.bar, "toolbarBackground"))
        case .toolbar where property == .barForegroundColor:
            guard let toolbar = view as? WinUIToolbarView else { throw cannot }
            let words = try read(toolbar.bar, "actionWords").split(separator: ";").first.map(String.init)
            return words.flatMap(Self.color).map { $0.memberValue }
        case .popover where property.memberName == "isPresented":
            guard let popover = view as? WinUIPopoverView else { throw cannot }
            return popover.flyoutShows.memberValue
        case .button where property.memberName == "icon":
            guard let view else { throw cannot }
            // No picture shown is none: a button holding content, or one given none - as a toggle's button reads.
            let shown = try read(view, "icon")
            return shown.isEmpty ? nil : Self.picture(shown, named: element)
        // A toggle's button shows the picture of the state it stands in: its off picture only while off.
        case .toggle where ["icon", "offIcon"].contains(property.memberName) && view is WinUIToggleButtonView:
            let button = view as! WinUIToggleButtonView
            if property.memberName == "offIcon", button.isOn { throw DriverCannot("read the off picture while it stands on") }
            let shown = try read(button, "icon")
            guard !shown.isEmpty else { return nil }
            let names = [element.value(.icon), element.value(.offIcon)].compactMap { $0?.string }
            return .string(names.first { PictureArithmetic.files(for: $0).contains(shown) } ?? shown)
        default: break
        }
        guard let view else { throw cannot }
        if property.memberName == "layoutDirection" { return try direction(of: view, element) }
        if property.memberName == "accessibilityPresence" { return presence(view, element) }
        if let held = try viewHolds(property.memberName, view) { return held }
        if let held = try wordsHold(property.memberName, view) { return held }
        if let held = try boxHolds(property.memberName, view) { return held }
        if let held = try shapeHolds(property.memberName, view) { return held }
        if let held = try fieldHolds(property.memberName, view) { return held }
        if let held = try controlHolds(property.memberName, view, element) { return held }
        throw cannot
    }

    /// A window's: the name the system shows, its place and size, their bounds, its buttons, its material, whether it
    /// floats and stands shown, and the kind and value the host keeps it by for the next start.
    private func windowHolds(_ name: String, _ element: MountedElement) throws -> MemberValue? {
        let window = try window(of: element)
        if name == "windowKind" || name == "windowValue" {
            let kept = try keptWindow(element)
            return name == "windowKind" ? kept.kind.map { .name($0) } : kept.value.map { .string($0) }
        }
        if name == "background" {
            // The desktop acrylic WinUI shows, at the thickness its kind and opacity are, its color the tint; else
            // the window's color.
            var (thin, opacity): (Bool, Float) = (false, 0)
            let acrylic = stateui_winui_window_acrylic(window.handle, &thin, &opacity)
            var argb: UInt32 = 0
            let painted = stateui_winui_window_background(window.handle, &argb)
                ? Color(red: Int(argb >> 16 & 255), green: Int(argb >> 8 & 255), blue: Int(argb & 255),
                        opacity: Double(argb >> 24 & 255) / 255)
                : nil
            if acrylic {
                guard let thickness = Blur.Thickness.allCases.first(where: {
                    WinUIWindow.acrylic($0).thin == thin && abs(WinUIWindow.acrylic($0).opacity - opacity) < 0.005
                }) else { return .string("an acrylic of no blur's thickness: \(thin ? "thin" : "base"), \(opacity)") }
                let blur = Blur(thickness)
                return Material.blur(painted.map(blur.tint) ?? blur).memberValue
            }
            return painted.map { Material.color($0).memberValue }
        }
        if name == "title" {
            let length = stateui_winui_window_system_title(window.handle, nil, 0)
            var bytes = [CChar](repeating: 0, count: Int(length) + 1)
            _ = stateui_winui_window_system_title(window.handle, &bytes, Int32(bytes.count))
            return .string(String(decoding: bytes.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self))
        }
        let names = [
            "x", "y", "width", "height", "minimumWidth", "minimumHeight", "maximumWidth", "maximumHeight",
            "isMaximizable", "isMinimizable", "isAcrylic", "floatsOnTop", "isVisible",
        ]
        guard let place = names.firstIndex(of: name) else { return nil }
        var values = [Double](repeating: 0, count: names.count)
        stateui_winui_window_frame(window.handle, &values)
        // A size in pixels is a DIP's fraction off; a request is a whole number of DIPs.
        return place < 8 ? .number(values[place].rounded()) : .bool(values[place] == 1)
    }

    /// A pane's ground as the relay reads it: a color, or an acrylic - the blur its luminosity stands for; nil for
    /// WinUI's own.
    private static func ground(_ read: String) -> MemberValue? {
        let words = read.split(separator: " ")
        // A line's gradient: its two points, then each stop's color at its offset.
        if words.first == "linear", words.count > 5 {
            let points = words[1...4].compactMap { Double($0) }
            let stops = words.dropFirst(5).compactMap { stop -> GradientStop? in
                let halves = stop.split(separator: "@")
                guard halves.count == 2, let color = Color(parsing: String(halves[0])), let offset = Double(halves[1])
                else { return nil }
                return GradientStop(color, offset)
            }
            guard points.count == 4, stops.count == words.count - 5 else { return nil }
            return Material.gradient(.linearGradient(
                stops, from: Point(x: points[0], y: points[1]), to: Point(x: points[2], y: points[3]))).memberValue
        }
        if words.first == "acrylic", words.count == 3, let opacity = Float(words[2]),
           let thickness = Blur.Thickness.allCases.first(where: { abs(WinUIWindow.acrylic($0).opacity - opacity) < 0.005 }) {
            return Material.blur(Blur(thickness)).memberValue
        }
        return words.count == 1 ? Color(parsing: String(words[0])).map { Material.color($0).memberValue } : nil
    }

    /// The window `element` is, as the host keeps it for the next start.
    private func keptWindow(_ element: MountedElement) throws -> KeptScenes.SceneWindow {
        let scenes = element.enclosing(type: .application)?.children.filter { $0.type == .scene } ?? []
        guard let scene = element.enclosing(type: .scene), let sceneIndex = scenes.firstIndex(where: { $0 === scene }),
              let index = scene.windows.firstIndex(where: { $0 === element })
        else { throw DriverCannot("find the scene holding the window") }
        let kept = WinUIKeptValues.readScenes().scenes
        guard kept.indices.contains(sceneIndex), kept[sceneIndex].windows.indices.contains(index) else {
            throw DriverCannot("find the window among the scenes kept")
        }
        return kept[sceneIndex].windows[index]
    }

    /// What WinUI holds of `view`'s property named `what`, by the relay's reader.
    func read(_ view: WinUIView, _ what: String) throws -> String {
        let length = stateui_winui_read(view.handle, what, nil, 0)
        guard length >= 0 else { throw DriverCannot("read \(what) of a \(type(of: view))") }
        var bytes = [CChar](repeating: 0, count: Int(length) + 1)
        _ = stateui_winui_read(view.handle, what, &bytes, Int32(bytes.count))
        return String(decoding: bytes.prefix(Int(length)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// Whether WinUI holds the tip `laid`, which it keeps at a float's precision; neither for none.
    private static func holds(_ held: HostMatrix?, _ laid: HostMatrix?) -> Bool {
        guard let held, let laid else { return held == nil && laid == nil }
        let pairs = [
            (held.m11, laid.m11), (held.m12, laid.m12), (held.m13, laid.m13), (held.m14, laid.m14),
            (held.m21, laid.m21), (held.m22, laid.m22), (held.m23, laid.m23), (held.m24, laid.m24),
            (held.m31, laid.m31), (held.m32, laid.m32), (held.m33, laid.m33), (held.m34, laid.m34),
            (held.m41, laid.m41), (held.m42, laid.m42), (held.m43, laid.m43), (held.m44, laid.m44),
        ]
        return pairs.allSatisfy { abs($0 - $1) <= 1e-5 * max(1, abs($1)) }
    }

    /// The direction a control writes in, as WinUI holds it; a layout's and a drawing's, which stand left to right in
    /// WinUI, as the host lays them out (`byHost`).
    private func direction(of view: WinUIView, _ element: MountedElement) throws -> MemberValue {
        guard let holder = view.directionHolder else {
            return ((view as? WinUILayoutView)?.direction ?? element.layoutDirection).memberValue
        }
        return (try read(holder, "flowDirection") == "1" ? LayoutDirection.rightToLeft : .leftToRight).memberValue
    }

    /// Whether assistive technology meets the view, and what it holds: met as a control or content; left out with
    /// its contents where nothing it holds is met - but the parts a control's template draws, where the register
    /// records them staying - else alone. A view the tree gives nothing to hold is left out alone or with its
    /// contents alike, as it was said; one that holds something and shows none of it is left out with it.
    private func presence(_ view: WinUIView, _ element: MountedElement) -> MemberValue? {
        let facts = view.automationFacts
        guard !facts.isControl, !facts.isContent else { return AccessibilityPresence.element.memberValue }
        let judgment = WinUIRealization.register.judgment(
            of: "accessibilityPresence", on: element.type.name, from: "VisualElement")
        let partsStay = if case .partial? = judgment { true } else { false }
        // Parts the register records staying, or nothing met where the tree gives nothing to hold: read as said.
        let said = element.accessibilityDescription.presence == .hidden
        let alone = partsStay || (facts.children == 0 && element.children.isEmpty) ? said : facts.children > 0
        return (alone ? AccessibilityPresence.hidden : .hiddenWithContents).memberValue
    }

    /// The kind Narrator meets `element` as: the control type UI Automation gives its peer, in StateUI's names; nil
    /// for a type none of them names - a group.
    func metRole(_ element: MountedElement) throws -> AccessibilityRole? {
        guard let view = (element.native as? WinUIElement)?.view else { throw DriverCannot("read the kind \(element.type.name) is met as") }
        let type = stateui_winui_automation_control_type(view.handle)
        return AccessibilityRole.allCases.first { WinUILayoutView.controlType($0) == type }
    }

    /// Every element: shown, how opaque, taking input, what assistive technology meets, how it is moved.
    private func viewHolds(_ name: String, _ view: WinUIView) throws -> MemberValue? {
        switch name {
        case "isVisible": return stateui_winui_is_shown(view.handle).memberValue
        case "opacity": return stateui_winui_opacity(view.handle).memberValue
        case "isEnabled": return stateui_winui_is_enabled(view.answering.handle).memberValue
        case "accessibilityLabel" where view is WinUISpinnerView:
            // A running ring's peer says it is busy before the name its element holds.
            return .string(try read(view, "automationName"))
        case "accessibilityLabel": return .string(view.automationWords.name)
        case "accessibilityHint": return .string(view.automationWords.help)
        case "accessibilityRole":
            let type = stateui_winui_automation_control_type(view.handle)
            if view is WinUISplitDividerView, type == 27 { return AccessibilityRole.adjustable.memberValue }
            return AccessibilityRole.allCases.first { WinUILayoutView.controlType($0) == type }?.memberValue
        case "accessibilityValue":
            let value = view.automationWords.value
            return value.isEmpty ? nil : .string(value)
        case "role" where view is WinUIButtonView:
            // The accent WinUI holds for the main action; the host's own record for the roles it draws no look for.
            let button = view as! WinUIButtonView
            if stateui_winui_button_accent(button.handle) { return ButtonRole.primary.memberValue }
            return button.role.flatMap { $0 == .primary ? nil : $0.memberValue } ?? MemberValue.nothing
        case "keyboardShortcut":
            var key: Int32 = 0, modifiers: Int32 = 0
            guard stateui_winui_shortcut(view.answering.handle, &key, &modifiers) else { return nil }
            return WinUIShortcuts.shortcut(key: key, modifiers: modifiers)?.memberValue
        case "language":
            let tag = try read(view, "language")
            return tag.isEmpty ? nil : LanguageTag(tag).memberValue
        case "tooltip":
            let words = WinUIStrings.read { stateui_winui_tooltip(view.handle, $0, $1) }
            return words.isEmpty ? nil : .string(words)
        case "accessibilityIdentifier": return .string(view.automationWords.identifier)
        case "accessibilityHeading": return (AccessibilityHeadingLevel(rawValue: view.automationFacts.heading) ?? AccessibilityHeadingLevel.none).memberValue
        case "translationX": return view.drawnTransform.translationX.memberValue
        case "translationY": return view.drawnTransform.translationY.memberValue
        case "rotation": return view.drawnTransform.rotation.memberValue
        case "rotationX", "rotationY":
            // The host's own tip, held where WinUI draws the projection the host composed of it, else none (`byHost`).
            let drawing = view.drawing
            let size = view.placedFrame
            let drawn = Self.holds(view.drawnTip, drawing.tip(width: size.width, height: size.height))
            return (drawn ? (name == "rotationX" ? drawing.rotationX : drawing.rotationY) : 0).memberValue
        case "scale":
            let drawn = view.drawnTransform
            return (drawn.scaleX == drawn.scaleY ? drawn.scaleX : 1).memberValue
        case "scaleX": return view.drawnTransform.scaleX.memberValue
        case "scaleY": return view.drawnTransform.scaleY.memberValue
        case "pivotX":
            // A part of the frame StateUI placed the view in, which a control WinUI keeps larger does not change.
            let size = view.placedFrame.width
            return (size > 0 ? view.drawnTransform.centerX / size : 0.5).memberValue
        case "pivotY":
            let size = view.placedFrame.height
            return (size > 0 ? view.drawnTransform.centerY / size : 0.5).memberValue
        case "ignoresInput": return (try read(view, "hitTestable") == "0").memberValue
        case "clipsContent" where view is WinUILayoutView: return (try read(view, "clipped") == "1").memberValue
        case "letsInputThrough" where view is WinUILayoutView: return (try read(view, "takesEmptySpace") == "0").memberValue
        default: return nil
        }
    }

    /// Words, as a text block or a control shows them.
    private func wordsHold(_ name: String, _ view: WinUIView) throws -> MemberValue? {
        switch name {
        case "text":
            switch view {
            case let text as WinUITextualView: return .string(text.text)
            case let field as WinUITextInputView: return .string(field.text)
            case let button as WinUIButtonView: return .string(button.text)
            case let toggle as WinUIToggleView: return .string(toggle.text)
            default: return nil
            }
        case "textColor": return try Self.color(read(view, "foreground")).map { $0.memberValue }
        case "fontSize": return Double(try read(view, "fontSize"))?.memberValue
        case "fontFamily": return Name(try read(view, "fontFamily")).memberValue
        case "isFontAutoScalingEnabled": return (try read(view, "textScales") == "1").memberValue
        case "fontWeight": return FontWeight(nearest: Double(try read(view, "fontWeight")) ?? 400).memberValue
        case "fontAttributes":
            var attributes: FontAttributes = []
            if try read(view, "italic") == "1" { attributes.insert(.italic) }
            if try read(view, "tabularDigits") == "1" { attributes.insert(.monospacedDigits) }
            return attributes.memberValue
        case "letterSpacing":
            // Thousandths of an em on WinUI: back in DIPs, to the tenth WinUI keeps.
            let size = Double(try read(view, "fontSize")) ?? 14
            let spacing = (Double(try read(view, "letterSpacing")) ?? 0) * size / 1000
            return ((spacing * 10).rounded() / 10).memberValue
        case "lineHeight":
            // DIPs on WinUI: back to a multiple of the font's own line, as the host writes it.
            let size = Double(try read(view, "fontSize")) ?? 14
            return ((Double(try read(view, "lineHeight")) ?? 0) / (size * WinUITextualView.lineHeightOfFont)).memberValue
        case "textDecorations": return TextDecorations(rawValue: Int32(try read(view, "decorations")) ?? 0).memberValue
        case "maximumLines": return Int(try read(view, "maxLines"))?.memberValue
        case "lineBreak":
            let wrapping = Int(try read(view, "wrapping")) ?? 2
            let trimming = Int(try read(view, "trimming")) ?? 0
            let broken: LineBreak = trimming != 0 ? .tailTruncation : wrapping == 1 ? .noWrap : .wordWrap
            return broken.memberValue
        case "horizontalTextAlignment":
            if view is WinUIPickerView {
                let across = Int(try read(view, "contentAlignment")) ?? 0
                return (across == 1 ? TextAlignment.center : across == 2 ? .end : .start).memberValue
            }
            let across = Int(try read(view, "textAlignment")) ?? 1
            return (across == 0 ? TextAlignment.center : across == 2 ? .end : .start).memberValue
        case "isSelectable" where view is WinUITextView: return (try read(view, "selectable") == "1").memberValue
        case "verticalTextAlignment" where view is WinUITextView:
            // WinUI's VerticalAlignment: top 0, center 1, bottom 2, stretched 3 - the words at its top.
            let down = Int(try read(view, "verticalAlignment")) ?? 3
            return (down == 1 ? VerticalTextAlignment.center : down == 2 ? .bottom : .top).memberValue
        case "padding" where !(view is WinUILayoutView): return try Self.insets(read(view, "padding"))?.memberValue
        default: return nil
        }
    }

    /// A layout's own box, or a button's and a toggle's look.
    private func boxHolds(_ name: String, _ view: WinUIView) throws -> MemberValue? {
        if view is WinUILayoutView {
            switch name {
            // A color stands in for a blur: the blur whose color the box paints, else the color.
            case "background": return try Self.color(read(view, "box.fill")).map { StandIns.material(painted: $0).memberValue }
            case "stroke": return try Self.color(read(view, "box.stroke")).map { Brush.solidColor($0).memberValue }
            case "lineWidth": return Double(try read(view, "box.strokeThickness"))?.memberValue
            case "shape":
                if try read(view, "box.ellipse") == "1" { return BoxShape.ellipse.memberValue }
                let radius = Double(try read(view, "box.radius")) ?? 0
                return (radius > 0 ? BoxShape.roundedRectangle(radius) : .rectangle).memberValue
            case "padding": return nil
            default: return nil
            }
        }
        switch name {
        case "background" where view is WinUICanvasView:
            let ground = stateui_winui_canvas_ground(view.handle)
            return ground == 0 ? nil : Material.color(Self.color(ground)).memberValue
        case "background": return try Self.color(read(view, "background")).map { StandIns.material(painted: $0).memberValue }
        case "stroke" where Self.framed(view):
            return try Self.color(read(view, "borderBrush")).map { Brush.solidColor($0).memberValue }
        case "lineWidth" where Self.framed(view):
            return try Self.insets(read(view, "borderThickness"))?.start.memberValue
        case "shape" where Self.framed(view):
            let radius = try Self.insets(read(view, "cornerRadius"))?.start ?? 0
            return (radius > 0 ? BoxShape.roundedRectangle(radius) : .rectangle).memberValue
        default: return nil
        }
    }

    /// Whether `view` is a control whose own frame its box is: a button, a toggle's button or a field.
    private static func framed(_ view: WinUIView) -> Bool {
        view is WinUIButtonView || view is WinUIToggleButtonView || view is WinUITextInputView
    }

    /// A shape's paint: its fill, its outline and how the outline is drawn.
    private func shapeHolds(_ name: String, _ view: WinUIView) throws -> MemberValue? {
        guard view is WinUIShapeView else { return nil }
        switch name {
        case "fill": return try Self.color(read(view, "fill")).map { StandIns.material(painted: $0).memberValue }
        case "stroke": return try Self.color(read(view, "stroke")).map { Brush.solidColor($0).memberValue }
        case "lineWidth": return Double(try read(view, "strokeThickness"))?.memberValue
        case "dash":
            let dashes = try read(view, "dashes")
            return (dashes.isEmpty ? [] : dashes.split(separator: ";").compactMap { Double($0) }).memberValue
        case "dashPhase": return Double(try read(view, "dashOffset"))?.memberValue
        case "lineCap":
            let cap = Int(try read(view, "cap")) ?? 0
            return (cap == 2 ? LineCap.round : cap == 1 ? .square : .flat).memberValue
        case "lineJoin": return LineJoin(rawValue: Int32(try read(view, "join")) ?? 0)?.memberValue
        case "miterLimit": return (Double(try read(view, "miter")) ?? 0).memberValue
        default: return nil
        }
    }

    /// A field's and an editor's words and how it takes them.
    private func fieldHolds(_ name: String, _ view: WinUIView) throws -> MemberValue? {
        guard view is WinUITextInputView else { return nil }
        switch name {
        case "placeholder": return .string(try read(view, "placeholder"))
        case "placeholderColor": return try Self.color(read(view, "placeholderForeground")).map { $0.memberValue }
        case "isPassword": return (try read(view, "password") == "1").memberValue
        default: break
        }
        var facts = [Int32](repeating: 0, count: 9)
        stateui_winui_field_facts(view.handle, &facts)
        // A search box keeps its caret in its template's text box, which offers none of its own.
        if view is WinUISearchFieldView, name == "selection" { return nil }
        switch name {
        case "isReadOnly": return (facts[0] != 0).memberValue
        case "isSpellCheckEnabled": return (facts[1] != 0).memberValue
        case "isTextPredictionEnabled": return (facts[2] != 0).memberValue
        case "inputPurpose":
            return WinUIInputScope(rawValue: Int32(try read(view, "scope")) ?? 0).map(Self.purpose)?.memberValue
        // WinUI counts in UTF-16 units; the characters they cover are read back.
        case "selection":
            let words = (view as? WinUITextInputView)?.text ?? ""
            let selection = InputWordsArithmetic.characterSelection(utf16Start: Int(facts[5]), length: Int(facts[6]),
                in: words)
            return TextSelection(start: selection.start, count: selection.length).memberValue
        default: return nil
        }
    }

    /// What each control holds of its own purpose.
    private func controlHolds(_ name: String, _ view: WinUIView, _ element: MountedElement) throws -> MemberValue? {
        switch (name, view) {
        case ("selectedItems", let items as WinUIItemsView): return .strings(items.selectedForTesting)
        case ("selectionMode", let items as WinUIItemsView): return items.modeForTesting.memberValue
        case ("isOn", let toggle as WinUIToggleView): return toggle.isOn.memberValue
        case ("shows", let button as WinUIToggleButtonView):
            return TextAndIconReading.said(text: !button.text.isEmpty, icon: !(try read(button, "icon")).isEmpty)
        case ("shows", let toggle as WinUIToggleView): return TextAndIconReading.said(text: !toggle.text.isEmpty, icon: false)
        case ("kind", is WinUISwitchView): return ToggleForm.switch.kind.memberValue
        case ("kind", is WinUICheckBoxView): return ToggleForm.checkbox.kind.memberValue
        case ("kind", is WinUIToggleButtonView): return ToggleForm.button.kind.memberValue
        // What the control is: WinUI's HyperlinkButton, or any other button.
        case ("kind", let button as WinUIButtonView):
            let link = try read(button, "class") == "Microsoft.UI.Xaml.Controls.HyperlinkButton"
            return (link ? ButtonKind.link : .button).memberValue
        case ("showsMenuArrow", let button as WinUIButtonView): return (try read(button, "showsMenuArrow") == "1").memberValue
        case ("shows", let button as WinUIButtonView):
            return TextAndIconReading.said(text: !button.text.isEmpty, icon: !(try read(button, "icon")).isEmpty)
        case ("value", let slider as WinUISliderView): return slider.value.memberValue
        case ("minimum", let slider as WinUISliderView): return slider.minimum.memberValue
        case ("maximum", let slider as WinUISliderView): return slider.maximum.memberValue
        case ("value", let stepper as WinUIStepperView): return stepper.value.memberValue
        case ("minimum", let stepper as WinUIStepperView): return Double(try read(stepper, "minimum"))?.memberValue
        case ("maximum", let stepper as WinUIStepperView): return Double(try read(stepper, "maximum"))?.memberValue
        case ("step", let stepper as WinUIStepperView): return Double(try read(stepper, "step"))?.memberValue
        case ("progress", let bar as WinUIProgressBarView): return bar.progress.memberValue
        case ("isAnimating", let spinner as WinUISpinnerView): return spinner.isAnimating.memberValue
        case ("isAnimating", let image as WinUIImageView): return image.playing.memberValue
        case ("tint", _): return try Self.color(read(view, "tint")).map { $0.memberValue }
        case ("selectedIndex", let picker as WinUIPickerView): return picker.selectedIndex.memberValue
        case ("options", let picker as WinUIPickerView): return picker.options.memberValue
        case ("icons", let picker as WinUIPickerView):
            return ShownPictures.named(picker.eachOption("icon"), as: element.value(.icons))
        case ("iconSides", let picker as WinUIPickerView):
            return picker.eachOption("side").map { Int32($0).flatMap(IconSide.init(rawValue:)) ?? .automatic }.memberValue
        case ("shows", let picker as WinUIPickerView):
            return TextAndIconReading.said(
                text: picker.eachOption("words").contains { !$0.isEmpty },
                icon: picker.eachOption("icon").contains { !$0.isEmpty })
        case ("placeholder", let picker as WinUIPickerView): return .string(try read(picker, "placeholder"))
        case ("isOpen", let picker as WinUIPickerView): return picker.isOpen.memberValue
        case ("isOpen", let picker as WinUIDatePickerView): return picker.isOpen.memberValue
        case ("date", let picker as WinUIDatePickerView): return picker.date?.memberValue
        case ("color", let picker as WinUIColorPickerView): return picker.color.memberValue
        case ("choosesOpacity", let picker as WinUIColorPickerView): return picker.choosesOpacity.memberValue
        case ("minimum", let picker as WinUIDatePickerView): return Self.day(try read(picker, "minimum"))?.memberValue
        case ("maximum", let picker as WinUIDatePickerView): return Self.day(try read(picker, "maximum"))?.memberValue
        case ("format", let picker as WinUIDatePickerView):
            return (try read(picker, "longDate") == "1" ? DateFormat.long : .short).memberValue
        case ("time", let picker as WinUITimePickerView): return picker.time?.memberValue
        case ("source", let image as WinUIImageView): return .string(try read(image, "source"))
        // A button's picture, a Button's and a toggle's button's alike.
        case ("iconSide", _) where view is WinUIButtonView || view is WinUIToggleButtonView:
            return IconSide(rawValue: Int32(try read(view, "iconSide")) ?? 0)?.memberValue
        case ("iconSpacing", _) where view is WinUIButtonView || view is WinUIToggleButtonView:
            return Double(try read(view, "iconSpacing"))?.memberValue
        case ("iconSize", _) where view is WinUIButtonView || view is WinUIToggleButtonView:
            return Double(try read(view, "iconSize"))?.memberValue
        case ("contentMode", _) where view is WinUIImageView || view is WinUIButtonView:
            let stretch = Int(try read(view, "stretch")) ?? 2
            let aspect: ContentMode = stretch == 3 ? .fill : stretch == 1 ? .stretch : stretch == 0 ? .center : .fit
            return aspect.memberValue
        case ("scrollOffset", let scroll as WinUIScrollView): return scroll.offset.memberValue
        case ("isRefreshEnabled", let scroll as WinUIScrollView):
            return (scroll.refresh.map { stateui_winui_refresh_holds($0.handle) } ?? false).memberValue
        case ("isRefreshing", let scroll as WinUIScrollView):
            return (scroll.refresh.map { stateui_winui_refresh_refreshing($0.handle) } ?? false).memberValue
        case ("verticalScrollIndicator", let scroll as WinUIScrollView):
            return Self.bar(try read(scroll.scroller, "verticalBar")).memberValue
        case ("horizontalScrollIndicator", let scroll as WinUIScrollView):
            return Self.bar(try read(scroll.scroller, "horizontalBar")).memberValue
        case ("orientations", let scroll as WinUIScrollView):
            var orientations: Orientations = []
            if try read(scroll.scroller, "horizontalMode") != "0" { orientations.insert(.horizontal) }
            if try read(scroll.scroller, "verticalMode") != "0" { orientations.insert(.vertical) }
            return orientations.memberValue
        default: return nil
        }
    }

    /// A page's and an arrangement's: the title the window or its tab shows, its bar, its tab, its sidebar.
    private func pageHolds(_ name: String, _ element: MountedElement, _ view: WinUIView?) throws -> MemberValue? {
        switch (name, view) {
        case ("title", _): return .string(try title(of: element))
        case ("icon", _): return try tabIcon(of: element).map { Self.picture($0, named: element) }
        case ("showsNavigationBar", _):
            let bar = try window(of: element).titleBar
            let back = try read(bar, "back") == "1"
            let actions = try read(bar, "actions") != "||"
            return (back || actions).memberValue
        // The window's title bar shows the page's title in its place, else the page's heading does - in its own window.
        case ("showsTitle", _):
            let shown = element.enclosing(type: .window) ?? element
            let heading = WinUIRuntime.views(WinUILayoutView.self, in: shown).contains { $0.heading != nil }
            return try (heading || !read(window(of: element).titleBar, "title").isEmpty).memberValue
        // WinUI's title bar has one place for a title, its start after the way back and the pane's button, and a
        // page's heading stands at its content's start: a title shown stands at the start.
        case ("titlePosition", _):
            let shown = element.enclosing(type: .window) ?? element
            let heading = WinUIRuntime.views(WinUILayoutView.self, in: shown).contains { $0.heading != nil }
            let titled = try heading || !read(window(of: element).titleBar, "title").isEmpty
            return titled ? TitlePosition.start.memberValue : nil
        // The window's title bar offers the way back of the page it shows.
        case ("showsBackButton", _): return (try read(window(of: element).titleBar, "back") == "1").memberValue
        // The head of the card of the sheet its stack stands in offers the close button.
        case ("showsCloseButton", _): return (try read(sheet(of: element), "close") == "1").memberValue
        // The bar an element stands under: its sheet's head, in one, else the window's title bar.
        case ("barBackground", _), ("barForegroundColor", _):
            let bar: WinUIView = element.enclosing(type: .sheet) != nil ? try sheet(of: element) : try window(of: element).titleBar
            // The bar's ground: a color, or the in-app acrylic a blur is.
            if name == "barBackground" { return Self.ground(try read(bar, "background")) }
            return try Self.color(read(bar, "foreground")).map { $0.memberValue }
        case ("showsSidebar", let split as WinUISidebarView): return (try read(split.sidebar, "paneOpen") == "1").memberValue
        case ("showsSidebarToggle", _): return (try read(window(of: element).titleBar, "paneToggle") == "1").memberValue
        case ("sidebarOverlays", let split as WinUISidebarView):
            return (try read(split.sidebar, "paneBeside") == "0").memberValue
        case ("sidebarBackground", let split as WinUISidebarView): return Self.ground(try read(split.sidebar, "paneBackground"))
        case ("sidebarOverlayBackground", let split as WinUISidebarView):
            return Self.ground(try read(split.sidebar, "overlayPaneBackground"))
        case ("background", let page?) where element.type == .page:
            return try Self.color(read(page, "box.fill")).map { $0.memberValue }
        case ("selectedTab", let tabs as WinUITabView):
            let row: WinUIView = try tabs.showsOwnRow ? tabs.row : window(of: element).tabRow
            return Int(try read(row, "selected"))?.memberValue
        default: return nil
        }
    }

    /// The title shown for a page or an arrangement: its tab's, where a tabbed view presents it, else the window's.
    private func title(of element: MountedElement) throws -> String {
        guard let (row, index) = try tab(of: element) else { return try read(window(of: element).titleBar, "title") }
        let titles = try read(row, "tabs").split(separator: ";", omittingEmptySubsequences: false)
        return titles.indices.contains(index) ? String(titles[index]) : ""
    }

    /// The file the picture on a page's or an arrangement's tab shows; nil where no tabbed view presents it.
    private func tabIcon(of element: MountedElement) throws -> String? {
        guard let (row, index) = try tab(of: element) else { return nil }
        let files = try read(row, "tabIcons").split(separator: ";", omittingEmptySubsequences: false)
        return files.indices.contains(index) ? String(files[index]) : ""
    }

    /// The row showing the tab a tabbed view presents a page or an arrangement on, and the tab's place in it; nil
    /// where no tabbed view presents it.
    private func tab(of element: MountedElement) throws -> (row: WinUIView, index: Int)? {
        var page = element
        while let parent = page.parent, parent.type != .tabView, parent.type != .window { page = parent }
        guard let tabbed = page.parent, tabbed.type == .tabView,
              let index = tabbed.children.firstIndex(where: { $0 === page }),
              let tabs = (tabbed.native as? WinUIElement)?.view as? WinUITabView
        else { return nil }
        return (try tabs.showsOwnRow ? tabs.row : window(of: element).tabRow, index)
    }

    /// A span's run of its text's words.
    private func spanHolds(_ name: String, _ element: MountedElement) throws -> MemberValue? {
        guard let spans = element.parent, let index = spans.children.firstIndex(where: { $0 === element }),
              let label = (spans.parent?.native as? WinUIElement)?.view as? WinUITextView
        else { return nil }
        var values = [Double](repeating: 0, count: 6 * 16)
        let count = Int(stateui_winui_text_runs(label.handle, &values, Int32(values.count)))
        guard index < min(count, 16) else { return nil }
        let run = Array(values[6 * index..<6 * index + 6])
        switch name {
        case "text":
            let words = try read(label, "runs").split(separator: "\u{1F}", omittingEmptySubsequences: false)
            return words.indices.contains(index) ? .string(String(words[index])) : nil
        case "textColor": return run[0] == 0 ? nil : Self.color(UInt32(run[0])).memberValue
        case "background": return run[5] == 0 ? nil : Self.color(UInt32(run[5])).memberValue
        case "fontSize": return run[1] == 0 ? nil : run[1].memberValue
        case "fontWeight": return FontWeight(nearest: run[2]).memberValue
        case "fontAttributes":
            var attributes: FontAttributes = []
            if Int(run[3]) & 1 != 0 { attributes.insert(.italic) }
            if Int(run[3]) & 2 != 0 { attributes.insert(.monospacedDigits) }
            return attributes.memberValue
        case "textDecorations": return TextDecorations(rawValue: Int32(run[4])).memberValue
        case "fontFamily":
            let families = try read(label, "runFamilies").split(separator: "\u{1F}", omittingEmptySubsequences: false)
            guard families.indices.contains(index), !families[index].isEmpty else { return nil }
            return Name(String(families[index])).memberValue
        case "letterSpacing":
            // Thousandths of an em of the run's size on WinUI: back in DIPs, to the tenth WinUI keeps.
            let spacings = try read(label, "runSpacings").split(separator: "\u{1F}", omittingEmptySubsequences: false)
            guard spacings.indices.contains(index) else { return nil }
            let size = run[1] != 0 ? run[1] : Double(try read(label, "fontSize")) ?? 14
            return (((Double(spacings[index]) ?? 0) * size / 1000 * 10).rounded() / 10).memberValue
        default: return nil
        }
    }

    /// A menu's item or a submenu, as its owner's menu shows it.
    private func menuHolds(_ name: String, _ element: MountedElement) throws -> MemberValue? {
        guard let (owner, _) = menuPlace(of: element) else { return nil }
        let entries = Self.entries(of: owner.menus)
        let kind = element.type
        let place = Self.place(of: element, among: kind)
        let shown = entries.filter { $0.submenu == (kind == .menu) }
        guard shown.indices.contains(place) else { return nil }
        switch name {
        case "text": return .string(shown[place].caption)
        case "isEnabled": return shown[place].enabled.memberValue
        case "icon" where kind == .menu:
            let pictures = WinUIStrings.read { stateui_winui_menus_items(owner.handle, "submenuIcon", $0, $1) }
                .split(separator: ";", omittingEmptySubsequences: false).map(String.init)
            guard pictures.indices.contains(place) else { return nil }
            return Self.picture(pictures[place], named: element)
        case "accessibilityIdentifier", "icon", "role", "isOn", "keyboardShortcut":
            guard kind != .menu else { return nil }
            let what = ["icon": "icon", "role": "destructive", "isOn": "checked", "keyboardShortcut": "shortcut"][name]
                ?? "identifier"
            let items = WinUIStrings.read { stateui_winui_menus_items(owner.handle, what, $0, $1) }
                .split(separator: ";", omittingEmptySubsequences: false).map(String.init)
            let index = menuPlace(of: element)?.index ?? 0
            guard items.indices.contains(index) else { return nil }
            switch name {
            case "icon": return Self.picture(items[index], named: element)
            case "role": return (items[index] == "1" ? ActionRole.destructive : .normal).memberValue
            case "isOn": return (items[index] == "1").memberValue
            case "keyboardShortcut": return Self.shortcut(items[index])
            default: return .string(items[index])
            }
        default: return nil
        }
    }

    /// A picker's group in a menu, as its rows hold it: their words, the one checked, whether they can be chosen.
    private func rowsHold(_ name: String, _ picker: MountedElement) throws -> MemberValue? {
        let (owner, places) = try rowPlaces(of: picker)
        let entries = Self.entries(of: owner.menus).filter { !$0.submenu }
        guard entries.indices.contains(places.upperBound - 1) || places.isEmpty else {
            throw DriverCannot(reading: PropertyKey(name), of: picker)
        }
        let rows = Array(entries[places])
        switch name {
        case "options": return .strings(rows.map(\.caption))
        case "icons":
            let icons = WinUIStrings.read { stateui_winui_menus_items(owner.handle, "icon", $0, $1) }
                .split(separator: ";", omittingEmptySubsequences: false).map(String.init)
            return ShownPictures.named(
                places.map { icons.indices.contains($0) ? icons[$0] : nil }, as: picker.value(.icons))
        case "isEnabled": return rows.allSatisfy(\.enabled).memberValue
        case "selectedIndex":
            let checked = WinUIStrings.read { stateui_winui_menus_items(owner.handle, "checked", $0, $1) }
                .split(separator: ";", omittingEmptySubsequences: false).map(String.init)
            return (places.firstIndex { checked.indices.contains($0) && checked[$0] == "1" }.map { $0 - places.lowerBound }
                ?? -1).memberValue
        default: throw DriverCannot(reading: PropertyKey(name), of: picker)
        }
    }

    /// A toolbar's item, as the window's chrome shows it: its words, whether it can be chosen, where it stands,
    /// its place in its row, and whether its words stand beside its picture.
    private func actionHolds(_ name: String, _ element: MountedElement) throws -> MemberValue? {
        let titleBar = try window(of: element).titleBar
        guard let place = try actionPlace(of: element),
              let said = try Self.saidActions(read(titleBar, "bar")).first(where: { $0.place == place })
        else { return nil }
        let action = { (what: String) in try self.read(titleBar, "action \(place) \(what)") }
        switch name {
        case "text": return .string(titleBar.drawn[place].title)
        case "isEnabled": return said.enabled.memberValue
        case "icon":
            // Its icon, or a setting's off picture.
            let shown = try action("icon")
            if let off = element.value(.offIcon)?.string, PictureArithmetic.files(for: off).contains(shown) { return .string(off) }
            return Self.picture(shown, named: element)
        case "isOn": return (try action("checked") == "1").memberValue
        case "role": return (try action("destructive") == "1" ? ActionRole.destructive : .normal).memberValue
        case "shows":
            return TextAndIconReading.said(text: try action("wordsShown") == "1", icon: !(try action("icon")).isEmpty)
        case "accessibilityIdentifier": return .string(try action("identifier"))
        case "keyboardShortcut": return Self.shortcut(try action("shortcut"))
        case "showsMenuArrow": return (try action("menuOpens") == "arrow").memberValue
        default: return nil
        }
    }

    /// The shortcut an accelerator's key and modifiers spell, read as "key,modifiers"; nothing for none.
    private static func shortcut(_ read: String) -> MemberValue? {
        let numbers = read.split(separator: ",").compactMap { Int32($0) }
        guard numbers.count == 2 else { return MemberValue.nothing }
        return WinUIShortcuts.shortcut(key: numbers[0], modifiers: numbers[1])?.memberValue
    }

    /// The bar `page`'s window shows: its groups at each edge and what stands behind "more", each action by its
    /// item's id, else its words (`BarTranscript`).
    func bar(of page: MountedElement, at edge: ToolbarEdge) throws -> String {
        var root = page
        while let parent = root.parent { root = parent }
        guard edge == .top else {
            return try said(((page.native as? WinUIElement)?.view as? WinUIPageView)?.toolbar, in: root)
        }
        let titleBar = try window(of: page).titleBar
        // A sidebar's page reads the sidebar's part, on the head of its sidebar view's pane.
        let pane = page.splitBarPane.flatMap { bar in
            bar.pane == .sidebar ? ((bar.split.native as? WinUIElement)?.view as? WinUISidebarView)?.sidebar : nil
        }
        let read = Self.saidActions(try pane.map { try self.read($0, "bar") } ?? self.read(titleBar, "bar"))
        let drawn = pane?.drawn ?? titleBar.drawn
        let word = { (said: SaidAction) -> String? in
            guard drawn.indices.contains(said.place), let mount = drawn[said.place].mount,
                  let item = Self.element(mounted: mount, in: root)
            else { return nil }
            return BarTranscript.word(item, enabled: said.enabled)
        }
        let groups = { (edge: SaidAction.Edge) -> [[String]] in
            let atEdge = read.filter { $0.edge == edge }
            let places = Set(atEdge.map(\.group)).sorted()
            return places.map { group in atEdge.filter { $0.group == group }.compactMap(word) }.filter { !$0.isEmpty }
        }
        return BarTranscript.said(
            leading: groups(.leading), trailing: groups(.trailing),
            overflow: read.filter { $0.edge == SaidAction.Edge.overflow }.compactMap(word))
    }

    /// The bar a toolbar standing in content shows: its own, read as a page's foot is.
    func toolbar(_ toolbar: MountedElement) throws -> String {
        guard let bar = ((toolbar.native as? WinUIElement)?.view as? WinUIToolbarView)?.bar else {
            throw DriverCannot("read the bar \(toolbar.type.name) shows")
        }
        var root = toolbar
        while let parent = root.parent { root = parent }
        return try said(bar, in: root)
    }

    /// What the bar `foot` shows - a page's at its foot, a toolbar's standing in content - its actions named by the
    /// elements under `root`, read as the title bar's is; nothing where there is none.
    private func said(_ foot: WinUIBottomToolbarView?, in root: MountedElement) throws -> String {
        guard let foot else { return BarTranscript.said(leading: [], trailing: [], overflow: []) }
        let read = Self.saidActions(try self.read(foot, "bottomToolbar"))
        let word = { (said: SaidAction) -> String? in
            guard foot.drawn.indices.contains(said.place), let mount = foot.drawn[said.place].mount,
                  let item = Self.element(mounted: mount, in: root)
            else { return nil }
            return BarTranscript.word(item, enabled: said.enabled)
        }
        let groups = { (edge: SaidAction.Edge) -> [[String]] in
            let atEdge = read.filter { $0.edge == edge }
            let places = Set(atEdge.map(\.group)).sorted()
            return places.map { group in atEdge.filter { $0.group == group }.compactMap(word) }.filter { !$0.isEmpty }
        }
        return BarTranscript.said(
            leading: groups(.leading), trailing: groups(.trailing),
            overflow: read.filter { $0.edge == SaidAction.Edge.overflow }.compactMap(word))
    }

    /// The bar at a page's foot, or the toolbar standing in content, showing the toolbar's item `element`, and its
    /// place among the actions there; nil where none shows it.
    func footPlace(of element: MountedElement) -> (bar: WinUIBottomToolbarView, place: Int)? {
        var root = element
        while let parent = root.parent { root = parent }
        func search(_ each: MountedElement) -> (bar: WinUIBottomToolbarView, place: Int)? {
            let view = (each.native as? WinUIElement)?.view
            let foot = each.type == .page ? (view as? WinUIPageView)?.toolbar : (view as? WinUIToolbarView)?.bar
            if let foot, let place = foot.drawn.firstIndex(where: { $0.mount == element.mount }) { return (foot, place) }
            return each.children.lazy.compactMap(search).first
        }
        return search(root)
    }

    /// An action as the chrome's reader says it: its place in the list the chrome was given, its edge, its group
    /// in reading order there, and whether it can be chosen.
    struct SaidAction {
        enum Edge { case leading, trailing, overflow }
        let place: Int
        let edge: Edge
        let group: Int
        let enabled: Bool
    }

    /// The chrome's "bar" read: leading, "|", trailing, "|", overflow - groups apart by a space, a group's actions
    /// by a comma, "!" before one that cannot be chosen.
    static func saidActions(_ words: String) -> [SaidAction] {
        let edges: [SaidAction.Edge] = [.leading, .trailing, .overflow]
        let parts = words.split(separator: "|", omittingEmptySubsequences: false)
        var said: [SaidAction] = []
        for (edge, pane) in zip(edges, parts) {
            for (group, run) in pane.split(separator: " ").enumerated() {
                for one in run.split(separator: ",") {
                    let enabled = !one.hasPrefix("!")
                    guard let place = Int(one.drop { $0 == "!" }) else { continue }
                    said.append(SaidAction(place: place, edge: edge, group: group, enabled: enabled))
                }
            }
        }
        return said
    }

    /// The element of `mount` in the tree under `root`, its slots included.
    static func element(mounted mount: UInt64, in root: MountedElement) -> MountedElement? {
        if root.mount == mount { return root }
        for child in root.children + root.slots {
            if let found = element(mounted: mount, in: child) { return found }
        }
        return nil
    }

    /// The picture a file shown stands for: the one the tree named - `element`'s icon - where it is one of the files
    /// that name stands for.
    static func picture(_ shown: String, named element: MountedElement) -> MemberValue {
        guard !shown.isEmpty else { return .nothing }
        let named = element.value(.icon)?.string ?? ""
        return .string(PictureArithmetic.files(for: named).contains(shown) ? named : shown)
    }

    /// The place of the toolbar's item among the actions the chrome shows, as its chrome chooses them.
    func actionPlace(of element: MountedElement) throws -> Int? {
        try window(of: element).titleBar.drawn.firstIndex { $0.mount == element.mount }
    }

    // MARK: - Words as WinUI's reader writes them

    /// A color the reader writes as #AARRGGBB; nil for none.
    static func color(_ words: String) -> Color? {
        guard words.hasPrefix("#"), let argb = UInt32(words.dropFirst(), radix: 16) else { return nil }
        return color(argb)
    }

    /// A color held as 0xAARRGGBB.
    static func color(_ argb: UInt32) -> Color {
        Color(red: Int(argb >> 16 & 0xFF), green: Int(argb >> 8 & 0xFF), blue: Int(argb & 0xFF), opacity: Double(argb >> 24) / 255)
    }

    /// Four sides the reader writes as numbers apart by commas - left first, the start, which WinUI turns with a
    /// control laid out right to left.
    static func insets(_ words: String) -> Insets? {
        let sides = words.split(separator: ",").compactMap { Double($0) }
        return sides.count == 4 ? Insets(start: sides[0], top: sides[1], end: sides[2], bottom: sides[3]) : nil
    }

    /// A day the reader writes as year-month-day.
    static func day(_ words: String) -> LocalDate? {
        let parts = words.split(separator: "-").compactMap { Int($0) }
        return parts.count == 3 ? LocalDate(year: parts[0], month: parts[1], day: parts[2]) : nil
    }

    /// A scroll bar's showing, as WinUI's ScrollBarVisibility says it: 1 as WinUI decides, 3 always, else never.
    static func bar(_ words: String) -> ScrollIndicatorVisibility {
        switch Int(words) {
        case 1: .automatic
        case 3: .visible
        default: .never
        }
    }

    /// The purpose a text box's input scope is given for.
    static func purpose(_ scope: WinUIInputScope) -> InputPurpose {
        switch scope {
        case .default: .automatic
        case .text: .text
        case .chat: .chat
        case .email: .email
        case .number: .numeric
        case .telephone: .telephone
        case .url: .url
        }
    }
}
