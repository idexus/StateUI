// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
@testable import StateUIWeb

/// What the page holds of a member, read from the element: its attributes and properties, what the browser's own
/// style resolves for it, and what assistive technology meets - each as the page holds it.
/// Design: docs/design/host/conformance.md#the-driver
extension WebDriver {
    /// What `view` holds of `property`; nil for a member this does not read.
    func reads(_ property: PropertyKey, on element: MountedElement, view: WebDOMView) throws -> MemberValue?? {
        let e = view.node
        if MountedElement.transformProperties.contains(property) { return .some(Self.transform(property, of: view)) }
        if let assisted = try accessibilityHolds(property, view) { return assisted }
        switch (property, view) {
        case (.isVisible, _):
            return try WebBrowser.truth("e.isConnected && e.checkVisibility({ visibilityProperty: true })", on: e).memberValue
        case (.opacity, _): return try WebBrowser.number("Number(getComputedStyle(e).opacity)", on: e)?.memberValue
        case (.tooltip, _): return try WebBrowser.evaluate("e.getAttribute('title')", on: e)?.memberValue
        case (.isPresented, is WebPopoverView): return try WebBrowser.truth("e.matches(':popover-open')", on: e).memberValue
        case (.keyboardShortcut, _): return try shortcut(on: e)
        case (.showsMenuArrow, _):
            return try WebBrowser.truth("e.dataset.menu === 'opens' && !e.hasAttribute('data-bare')", on: e).memberValue
        case (.shows, is WebButtonView):
            let shown = { (part: String) in
                "((s) => !!s && !s.hidden && getComputedStyle(s).display !== 'none')(e.querySelector(':scope > \(part)'))"
            }
            return TextAndIconReading.said(
                text: try WebBrowser.truth(shown("span"), on: e), icon: try WebBrowser.truth(shown("img"), on: e))
        case (ButtonContract.role.token, _):
            let roles: [String: ButtonRole] = ["primary": .primary, "cancel": .cancel, "destructive": .destructive]
            return try WebBrowser.evaluate("e.dataset.role ?? null", on: e).flatMap { roles[$0] }?.memberValue
        case (.isEnabled, _):
            return try (!WebBrowser.truth("""
                e.matches(":disabled") || e.getAttribute("aria-disabled") === "true" \
                || (e.getAttribute("role") === "group" && !e.querySelector("input:enabled, button:enabled"))
                """, on: e)).memberValue
        case (LanguageElementContract.language.token, _):
            return try WebBrowser.evaluate("e.closest('[lang]')?.getAttribute('lang') ?? null",
                on: e).map { LanguageTag($0).memberValue }
        case (.layoutDirection, _):
            let rightToLeft = try WebBrowser.truth("getComputedStyle(e).direction === 'rtl'", on: e)
            return (rightToLeft ? LayoutDirection.rightToLeft : .leftToRight).memberValue
        case (.isOn, is WebToggleView): return try WebBrowser.truth("e.querySelector('input').checked", on: e).memberValue
        case (.shows, is WebToggleView):
            let shown = try WebBrowser.truth("getComputedStyle(e.querySelector('span')).display !== 'none'", on: e)
            return TextAndIconReading.said(text: shown, icon: false)
        case (.isOn, is WebToggleButtonView): return try WebBrowser.truth("e.getAttribute('aria-pressed') === 'true'", on: e).memberValue
        case (.shows, is WebToggleButtonView):
            let shown = try WebBrowser.truth("!e.querySelector(':scope > span').hidden", on: e)
            let pictured = try WebBrowser.truth("!!e.querySelector(':scope > img')", on: e)
            return TextAndIconReading.said(text: shown, icon: pictured)
        case (.icon, is WebToggleButtonView):
            return try picture("e.querySelector(':scope > img')", on: e)
        case (ToggleContract.kind.token, is WebToggleButtonView): return ToggleForm.button.kind.memberValue
        // What the page holds: an element wearing a link's look, or a button's.
        case (ButtonContract.kind.token, is WebButtonView):
            let link = try WebBrowser.truth("e.classList.contains('stateui-link')", on: e)
            return (link ? ButtonKind.link : .button).memberValue
        case (ToggleContract.kind.token, is WebToggleView):
            let slides = try WebBrowser.truth("e.querySelector('input').getAttribute('role') === 'switch'", on: e)
            return (slides ? ToggleForm.switch : .checkbox).kind.memberValue
        case (.value, is WebSliderView): return try WebBrowser.number("Number(e.value)", on: e)?.memberValue
        case (RangeElementContract.minimum.token, is WebSliderView): return try WebBrowser.number("Number(e.min)", on: e)?.memberValue
        case (RangeElementContract.maximum.token, is WebSliderView): return try WebBrowser.number("Number(e.max)", on: e)?.memberValue
        case (.value, is WebStepperView): return try WebBrowser.number("Number(e.querySelector('input').value)", on: e)?.memberValue
        case (.step, let stepper as WebStepperView): return stepper.step.memberValue
        case (RangeElementContract.minimum.token, is WebStepperView):
            return try WebBrowser.number("Number(e.querySelector('input').getAttribute('aria-valuemin'))", on: e)?.memberValue
        case (RangeElementContract.maximum.token, is WebStepperView):
            return try WebBrowser.number("Number(e.querySelector('input').getAttribute('aria-valuemax'))", on: e)?.memberValue
        case (.date, is WebDatePickerView): return .some(try day("e.value", on: e)?.memberValue)
        case (.color, is WebColorPickerView):
            return .some(try WebBrowser.evaluate("e.value", on: e).flatMap { Color(parsing: $0) }?.memberValue)
        case (DatePickerContract.minimum.token, is WebDatePickerView): return .some(try day("e.min", on: e)?.memberValue)
        case (DatePickerContract.maximum.token, is WebDatePickerView): return .some(try day("e.max", on: e)?.memberValue)
        case (.time, is WebTimePickerView):
            let parts = (try WebBrowser.evaluate("e.value", on: e) ?? "").split(separator: ":").compactMap { Int($0) }
            return .some(parts.count >= 2 ? LocalTime(hour: parts[0], minute: parts[1], second: parts.count > 2 ? parts[2] : 0).memberValue : nil)
        case (.tint, _):
            let painted = "((s) => s.getPropertyValue('--stateui-on').trim() || null)(getComputedStyle(e))"
            return .some(try WebBrowser.evaluate(painted, on: e) == nil ? nil : try color(painted, on: e)?.memberValue)
        case (.verticalScrollIndicator, is WebScrollView): return try bars("overflowY", on: e)
        case (.horizontalScrollIndicator, is WebScrollView): return try bars("overflowX", on: e)
        case (WebViewContract.source.token, let frame as WebIFrameView): return .some(try source(of: frame))
        case (.selectedItems, let items as WebItemsView): return .strings(items.holders.selected)
        case (.progress, is WebProgressBarView):
            let bar = view.named.node
            return .some(try WebBrowser.evaluate("e.hasAttribute('value') ? e.value : null", on: bar).flatMap(Double.init)?.memberValue)
        case (SpinnerContract.isAnimating.token, is WebSpinnerView): return try WebBrowser.truth("!!e.querySelector('[data-running]')", on: e).memberValue
        // The title's option stands first: it is no choice.
        case (.selectedIndex, is WebPickerView):
            return .some(try WebBrowser.number("e.selectedIndex - 1", on: e).flatMap { $0 < 0 ? nil : Int($0).memberValue })
        case (.options, is WebPickerView): return try words("[...e.options].slice(1).map((o) => o.text)", on: e).memberValue
        case (.options, is WebChoiceGroupView): return try words("[...e.children].map((c) => c.textContent)", on: e).memberValue
        case (.icons, is WebChoiceGroupView):
            let count = Int(try WebBrowser.number("e.children.length", on: e) ?? 0)
            return .values(try (0..<count).map { try picture("e.children[\($0)].querySelector('img')", on: e) ?? .nothing })
        case (.iconSides, is WebChoiceGroupView):
            // Where the browser stands each picture of its words.
            let sides = """
                [...e.children].map((c) => { const i = c.querySelector('img')?.getBoundingClientRect(),
                w = c.querySelector('.stateui-choice > span')?.getBoundingClientRect(); if (!i || !w) return '';
                return i.right <= w.left ? 'start' : w.right <= i.left ? 'end' : i.bottom <= w.top ? 'top' : 'bottom'; })
                """
            return try words(sides, on: e).map { said in IconSide.allCases.first { "\($0)" == said } ?? .automatic }.memberValue
        case (.shows, is WebChoiceGroupView):
            return TextAndIconReading.said(
                text: try WebBrowser.truth("[...e.querySelectorAll('.stateui-choice > span')].some((s) => !s.hidden)", on: e),
                icon: try WebBrowser.truth("!!e.querySelector('img')", on: e))
        case (.selectedIndex, is WebChoiceGroupView):
            let checked = "[...e.children].findIndex((c) => c.getAttribute('aria-checked') === 'true' || !!c.querySelector('input:checked'))"
            return .some(try WebBrowser.number(checked, on: e).flatMap { $0 < 0 ? nil : Int($0).memberValue })
        case (.placeholder, is WebPickerView): return .some(try WebBrowser.evaluate("e.options[0].text || null", on: e)?.memberValue)
        case (ImageContract.source.token, let image as WebImageView): return .some(try source(of: image))
        case (.contentMode, is WebImageView): return try contentMode(of: e)
        case (.icon, is WebButtonView), (.iconSide, is WebButtonView), (.iconSpacing, is WebButtonView),
             (.iconSize, is WebButtonView),
             (.contentMode, is WebButtonView), (.lineBreak, is WebButtonView):
            return try buttonHolds(property, e)
        // A toggle's button stands its picture as a button does.
        case (.iconSide, is WebToggleButtonView), (.iconSpacing, is WebToggleButtonView), (.iconSize, is WebToggleButtonView):
            return try buttonHolds(property, e)
        case (.showsSidebar, is WebSidebarView): return try WebBrowser.truth("e.dataset.sidebar === 'shown'", on: e).memberValue
        case (.showsSidebarToggle, is WebSidebarView):
            // The bar's sidebar button, standing in no hidden part of it.
            let shown = "!!e.querySelector('button:has(> [data-glyph=sidebar]):not([hidden] *, [hidden])')"
            return try WebBrowser.truth(shown, on: try bar(over: element)).memberValue
        case (.sidebarOverlays, is WebSidebarView):
            // The sidebar out of the split's columns, over the detail, as the style sheet stands it.
            let over = "getComputedStyle(e.querySelector(':scope > .stateui-sidebar')).position === 'absolute'"
            return try WebBrowser.truth(over, on: e).memberValue
        case (.sidebarBackground, is WebSidebarView), (.sidebarOverlayBackground, is WebSidebarView):
            // The variable the style sheet reads in that place.
            let place = property == .sidebarBackground ? "sidebar" : "sidebar-overlay"
            let painted = "getComputedStyle(e).getPropertyValue('--stateui-\(place)-ground').trim() || null"
            guard try WebBrowser.evaluate(painted, on: e) != nil else { return nil }
            return try color(painted, on: e).map { Material.color($0).memberValue }
        case (.selectedTab, is WebTabView):
            let selected = try WebBrowser.number(
                "[...e.querySelectorAll(':scope > .stateui-tab-strip > [role=tab]')].findIndex((t) => t.ariaSelected === 'true')",
                on: e)
            return .some(selected.flatMap { $0 < 0 ? nil : Int($0).memberValue })
        case (.selectionMode, is WebItemsView):
            let mode = try WebBrowser.evaluate("e.getAttribute('role') === 'list' ? 'none' : e.ariaMultiSelectable === 'true' ? 'multiple' : 'single'", on: e)
            return (mode == "none" ? SelectionMode.none : mode == "multiple" ? .multiple : .single).memberValue
        case (.scrollOffset, is WebScrollView):
            let left = "getComputedStyle(e).direction === 'rtl' ? e.scrollWidth - e.clientWidth + e.scrollLeft : e.scrollLeft"
            let offset = try numbers("[\(left), e.scrollTop]", on: e)
            return offset.count == 2 ? Point(x: offset[0], y: offset[1]).memberValue : nil
        default: break
        }
        if let shape = view as? WebShapeView, let held = try shapeHolds(property, shape) { return held }
        if let input = view as? WebTextInputView, let held = try fieldHolds(property, input) { return held }
        if let toggle = view as? WebToggleView, let held = try wordsHolds(property, toggle.caption.node) { return held }
        // A toggle's button's words are its caption's; its room is the button's own.
        if let button = view as? WebToggleButtonView, property != .padding,
           let held = try wordsHolds(property, button.caption.node) { return held }
        if let held = try wordsHolds(property, e) { return held }
        if let held = try boxHolds(property, view) { return held }
        return nil
    }

    /// What `element` holds that no view of its own holds: a window's name, what its bar shows of it, a page's
    /// place on a tab.
    func structureHolds(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue?? {
        switch (element.type, property) {
        case (.window, WindowContract.title.token): return try WebBrowser.evaluate("document.title", on: 0)?.memberValue
        case (.window, .background):
            guard let frame = runtime?.roster.controllers.first?.window.frame else { return nil }
            return .some(try color("getComputedStyle(e).backgroundColor", on: frame.node, unlessClear: true)
                .map { StandIns.material(painted: $0).memberValue })
        case (.sheet, .background):
            let page = element.children.first
            guard let sheet = runtime?.roster.controllers.lazy.flatMap(\.sheets).first(where: { $0.element === page })
            else { return nil }
            return .some(try color("getComputedStyle(e).backgroundColor", on: sheet.sheet.dialogNode, unlessClear: true)
                .map { Material.color($0).memberValue })
        case (_, .longPressDuration):
            guard let view = (element.native as? WebElement)?.view else { return nil }
            return .some(try WebBrowser.evaluate("e.stateuiLongPress", on: view.node).flatMap(Double.init).map { .number($0) })
        case (_, .barBackground): return .some(try barMaterial(over: element))
        case (_, .barGroupSpacing):
            // The room between the groups at the bar's end.
            return .some(try WebBrowser.number(
                "parseFloat(getComputedStyle(e.querySelector('.stateui-bar-actions')).columnGap)",
                on: standingBar(over: element).node)?.memberValue)
        case (_, .barItemLook): return .some(try itemLook(of: standingBar(over: element)))
        case (_, .bottomBarItemLook): return .some(try itemLook(of: footBar(under: element)))
        case (_, .bottomBarGroupSpacing):
            return .some(try WebBrowser.number(
                "parseFloat(getComputedStyle(e.querySelector('.stateui-bar-actions')).columnGap)",
                on: footBar(under: element).node)?.memberValue)
        case (_, .barForegroundColor): return .some(try barColor("--stateui-bar-foreground", over: element))
        case (.page, .showsNavigationBar):
            guard let bar = try? bar(over: element) else { return nil }
            return try (!WebBrowser.truth("e.hidden", on: bar)).memberValue
        case (.page, .showsTitle):
            guard let bar = try? bar(over: element) else { return nil }
            return try WebBrowser.truth("e.dataset.title !== 'none'", on: bar).memberValue
        case (.page, .titlePosition):
            // Where the bar stands the title, as drawn: its words' middle well before the bar's is its start.
            guard let bar = try? bar(over: element) else { return nil }
            // The words' own glyphs, their text nodes: the element holding them is as wide as its column.
            let atStart = try WebBrowser.truth("""
                (() => { const walk = document.createTreeWalker(e.querySelector('.stateui-bar-title'), NodeFilter.SHOW_TEXT);
                    let words = null;
                    while (!words && walk.nextNode()) if (walk.currentNode.textContent.trim()) words = walk.currentNode;
                    if (!words) return false;
                    const range = document.createRange(); range.selectNodeContents(words);
                    const drawn = range.getBoundingClientRect(), box = e.getBoundingClientRect();
                    return drawn.left + drawn.width / 2 < box.left + box.width / 2 - 24; })()
                """, on: bar)
            return (atStart ? TitlePosition.start : .automatic).memberValue
        case (.page, .showsCloseButton):
            guard let bar = try? sheetBar(over: element) else { return nil }
            return try WebBrowser.truth("e.querySelector('[data-closes]').getClientRects().length > 0", on: bar).memberValue
        case (.page, .showsBackButton):
            guard let bar = try? bar(over: element) else { return nil }
            return try WebBrowser.truth("!e.hidden && !e.querySelector('button:has(> [data-glyph=back])').hidden", on: bar).memberValue
        case (_, PageElementContract.title.token) where tab(of: element) != nil:
            guard let (tabs, place) = tab(of: element), let view = (tabs.native as? WebElement)?.view else { return nil }
            let strip = ":scope > .stateui-tab-strip > [role=tab]"
            return .some(try WebBrowser.evaluate("e.querySelectorAll('\(strip)')[\(place)]?.textContent ?? null", on: view.node)?.memberValue)
        case (_, .icon) where tab(of: element) != nil:
            guard let (tabs, place) = tab(of: element), let view = (tabs.native as? WebElement)?.view else { return nil }
            let picture = ":scope > .stateui-tab-strip > [role=tab]"
            return .some(try self.picture("e.querySelectorAll('\(picture)')[\(place)]?.querySelector('img')", on: view.node))
        default: return nil
        }
    }

    /// The words of `bar`'s part `part`; nil where it shows none.
    private func barWords(_ part: String, in bar: WebWindowBar) throws -> MemberValue? {
        try WebBrowser.evaluate("((p) => p && !p.hidden && p.textContent ? p.textContent : null)(e.querySelector('\(part)'))", on: bar.node)?
            .memberValue
    }

    /// The bar `element` stands under: the bar of the sheet it stands in, else the window's.
    private func standingBar(over element: MountedElement) throws -> WebDOMView {
        // A toolbar standing in content wears its look itself.
        if element.type == .toolbar, let own = (element.native as? WebElement)?.view { return own }
        guard let controller = runtime?.roster.controllers.first else { throw DriverCannot("find the window's bar") }
        let sheet = controller.sheets.last { shown in
            var each: MountedElement? = element
            while let found = each, found !== shown.element { each = found.parent }
            return each != nil
        }
        return sheet?.sheet.bar ?? controller.window.bar
    }

    /// The bar at the foot of the page `element` shows.
    private func footBar(under element: MountedElement) throws -> WebDOMView {
        guard let page = element.visiblePage, let foot = (page.native as? WebElement)?.footBar
        else { throw DriverCannot("find the bar at the page's foot") }
        return foot.toolbar
    }

    /// How the items of `bar` stand: on glass where it says no look of its own.
    private func itemLook(of bar: WebDOMView) throws -> MemberValue {
        let look = try WebBrowser.evaluate("e.dataset.barItemLook ?? ''", on: bar.node) ?? ""
        let standing: BarItemLook = look == "plain" ? .plain : look == "rounded" ? .rounded : .glass
        return standing.memberValue
    }

    /// The color the bar `element` stands under is painted with by its variable `variable`; nil for the page's own.
    /// What the bar `element` stands under is made of: the blur its backdrop filter is, else its color.
    private func barMaterial(over element: MountedElement) throws -> MemberValue? {
        let bar = try standingBar(over: element)
        let filter = "getComputedStyle(e).getPropertyValue('--stateui-bar-filter').trim()"
        let blur = try WebBrowser.number("parseFloat((\(filter).match(/blur\\(([0-9.]+)px\\)/) || [])[1])", on: bar.node)
        if let blur, let thickness = Blur.Thickness.allCases.first(where: { WebBox.blur($0) == blur }) {
            return Material.blur(Blur(thickness)).memberValue
        }
        let painted = try WebBrowser.evaluate(
            "getComputedStyle(e).getPropertyValue('--stateui-bar-background').trim()", on: bar.node) ?? ""
        if painted.hasPrefix("linear-gradient(") {
            let size = try numbers("[e.offsetWidth, e.offsetHeight].join(',')", on: bar.node, separator: ",")
            guard size.count == 2 else { throw DriverCannot("read the size of the bar") }
            return Self.gradient(painted, width: size[0], height: size[1])?.memberValue
        }
        return try barColor("--stateui-bar-background", over: element)
    }

    /// A line's gradient as CSS writes it for a box `width` by `height` - its angle, then each stop's color at its
    /// place on CSS's line - read back to its points in fractions of the box; nil for anything else.
    static func gradient(_ written: String, width: Double, height: Double) -> Material? {
        var parts = written.dropFirst("linear-gradient(".count).dropLast()
            .split(separator: ",", omittingEmptySubsequences: false).map { $0.trimmingPrefix(" ") }
        var angle: Double?
        if let first = parts.first, first.hasSuffix("deg"), let degrees = Double(first.dropLast(3)) {
            angle = degrees
            parts.removeFirst()
        }
        // Each stop: `rgb(r g b / a) place%`.
        let stops: [(color: Color, place: Double)] = parts.compactMap { part in
            guard let open = part.firstIndex(of: "("), let close = part.firstIndex(of: ")"),
                  let place = Double(part[part.index(after: close)...].trimmingPrefix(" ").dropLast())
            else { return nil }
            let channels = part[part.index(after: open)..<close].split { " /".contains($0) }.compactMap { Double($0) }
            guard channels.count == 4 else { return nil }
            let color = Color(
                red: Int(channels[0]), green: Int(channels[1]), blue: Int(channels[2]),
                opacity: channels[3])
            return (color, place / 100)
        }
        guard stops.count == parts.count else { return nil }
        return StandIns.material(cssAngle: angle, stops: stops, width: width, height: height)
    }

    private func barColor(_ variable: String, over element: MountedElement) throws -> MemberValue? {
        let bar = try standingBar(over: element)
        let painted = "getComputedStyle(e).getPropertyValue('\(variable)').trim() || null"
        guard try WebBrowser.evaluate(painted, on: bar.node) != nil else { return nil }
        return try color(painted, on: bar.node)?.memberValue
    }

    /// The tabbed view `element` stands on a tab of, and which tab.
    private func tab(of element: MountedElement) -> (MountedElement, Int)? {
        var child = element
        while let parent = child.parent {
            if parent.type == .tabView, let place = parent.children.firstIndex(where: { $0 === child }) { return (parent, place) }
            child = parent
        }
        return nil
    }

    // MARK: - Assistive technology

    /// What assistive technology meets of `view`: its name and what it does on the element it names it by - the
    /// browser's control a toggle stands around - the rest on its own.
    private func accessibilityHolds(_ property: PropertyKey, _ view: WebDOMView) throws -> MemberValue?? {
        let (e, named) = (view.node, view.named.node)
        switch property {
        case .accessibilityLabel: return .some(try WebBrowser.evaluate("e.getAttribute('aria-label')", on: named)?.memberValue)
        case .accessibilityHint: return .some(try WebBrowser.evaluate("e.getAttribute('aria-description')", on: named)?.memberValue)
        case .accessibilityRole:
            let role = try WebBrowser.evaluate("e.getAttribute('role') ?? ''", on: e) ?? ""
            if role == "separator", try WebBrowser.truth("e.hasAttribute('aria-valuenow')", on: e) {
                return AccessibilityRole.adjustable.memberValue
            }
            return AccessibilityRole.allCases.first { WebDOMView.role($0) == role }?.memberValue
        case .accessibilityValue:
            return .some(try WebBrowser.evaluate("e.getAttribute('aria-valuetext')", on: e)?.memberValue)
        case .accessibilityIdentifier: return .some(try WebBrowser.evaluate("e.dataset.identifier", on: e)?.memberValue)
        case .accessibilityHeading:
            let level = try WebBrowser.number("e.getAttribute('role') === 'heading' ? Number(e.ariaLevel) : 0", on: e) ?? 0
            return AccessibilityHeadingLevel(rawValue: Int32(level))?.memberValue ?? AccessibilityHeadingLevel.none.memberValue
        case .accessibilityPresence:
            // As the browser's accessibility tree holds the view: met where it or the element naming it is met, whatever
            // the page wrote; left out alone where its role is none, with what it holds where it is hidden whole.
            let skipped = try WebBrowser.truth("e.getAttribute('role') === 'none'", on: e)
            let whole = try WebBrowser.truth("e.ariaHidden === 'true'", on: e)
            guard skipped || whole, try !readerMeets(e), try !readerMeets(named) else {
                return AccessibilityPresence.element.memberValue
            }
            return (skipped ? AccessibilityPresence.hidden : .hiddenWithContents).memberValue
        default: return nil
        }
    }

    /// The kind a screen reader meets `element` as: the role the browser's accessibility tree gives its node, in
    /// StateUI's names.
    func metRole(_ element: MountedElement) throws -> AccessibilityRole? {
        guard let node = (element.native as? WebElement)?.view?.node else {
            throw DriverCannot("read the kind \(element.type.name) is met as")
        }
        try WebBrowser.run("e.dataset.stateuiAsked = ''", on: node)
        defer { try? WebBrowser.run("delete e.dataset.stateuiAsked", on: node) }
        let role = (WebBrowser.ask([("accessible", .words("[data-stateui-asked]"))]) ?? "").split(separator: " ").first
        return switch role {
        case "image", "img": .image
        case "button": .button
        case "link": .link
        case "checkbox", "switch", "ToggleButton": .toggle
        case "slider", "spinbutton": .adjustable
        case "StaticText", "paragraph": .text
        default: nil
        }
    }

    /// Whether a screen reader meets the element `e`: the browser's accessibility tree holds it with a role or words
    /// of its own (the controller's `accessible`, run-in-browser.mjs) - a container with neither, `generic`, is one a
    /// screen reader passes through, saying nothing of it.
    private func readerMeets(_ e: Int32) throws -> Bool {
        try WebBrowser.run("e.dataset.stateuiAsked = ''", on: e)
        defer { try? WebBrowser.run("delete e.dataset.stateuiAsked", on: e) }
        let met = WebBrowser.ask([("accessible", .words("[data-stateui-asked]"))]) ?? ""
        return !met.isEmpty && met != "generic"
    }

    // MARK: - Words

    /// What a run of words of a text holds: its own `<span>` in the text's, in the tree's order, read as words are.
    func spanHolds(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue?? {
        var text = element.parent
        while let each = text, (each.native as? WebElement)?.view == nil { text = each.parent }
        guard let text, let view = (text.native as? WebElement)?.view,
              let place = Self.spans(under: text).firstIndex(where: { $0 === element })
        else { return nil }
        guard let span = try WebBrowser.number("((s) => s ? stateui.numberOf(s) : null)(e.children[\(place)])", on: view.node)
        else { return nil }
        if property == .background {
            return .some(try color("getComputedStyle(e).backgroundColor", on: Int32(span), unlessClear: true)?.memberValue)
        }
        return try wordsHolds(property, Int32(span))
    }

    /// The runs of words under `element`, in the tree's order.
    private static func spans(under element: MountedElement) -> [MountedElement] {
        element.children.flatMap { $0.type == .textSpan ? [$0] : spans(under: $0) }
    }

    /// The words of `e` and the look the browser's style resolves for them.
    func wordsHolds(_ property: PropertyKey, _ e: Int32) throws -> MemberValue?? {
        let style = "getComputedStyle(e)"
        switch property {
        case .text: return .some(try WebBrowser.evaluate("e.textContent", on: e)?.memberValue)
        case .isSelectable: return .some(try WebBrowser.truth("\(style).userSelect !== 'none'", on: e).memberValue)
        case .textColor: return .some(try color("\(style).color", on: e)?.memberValue)
        case .fontSize: return try WebBrowser.number("parseFloat(\(style).fontSize)", on: e)?.memberValue
        case .isFontAutoScalingEnabled:
            // Whether the words grow with the browser's text size: read with the page's root size doubled, then given back.
            return try WebBrowser.truth("""
                ((root) => {
                  const before = parseFloat(\(style).fontSize), kept = root.style.fontSize;
                  root.style.fontSize = (2 * parseFloat(getComputedStyle(root).fontSize)) + 'px';
                  const after = parseFloat(\(style).fontSize);
                  root.style.fontSize = kept;
                  return after > before + 0.5;
                })(document.documentElement)
                """, on: e).memberValue
        case .fontFamily:
            let family = try WebBrowser.evaluate("\(style).fontFamily.split(',')[0].trim().replace(/^[\"']|[\"']$/g, '')", on: e)
            return .some(family.map { Name($0).memberValue })
        case .fontWeight:
            return FontWeight(nearest: try WebBrowser.number("Number(\(style).fontWeight)", on: e) ?? 400).memberValue
        case .fontAttributes:
            var attributes: FontAttributes = []
            if try WebBrowser.truth("\(style).fontStyle === 'italic'", on: e) { attributes.insert(.italic) }
            if try WebBrowser.truth("\(style).fontVariantNumeric.includes('tabular-nums')", on: e) {
                attributes.insert(.monospacedDigits)
            }
            return attributes.memberValue
        case .textDecorations:
            var decorations: TextDecorations = []
            let lines = try WebBrowser.evaluate("\(style).textDecorationLine", on: e) ?? ""
            if lines.contains("underline") { decorations.insert(.underline) }
            if lines.contains("line-through") { decorations.insert(.strikethrough) }
            return decorations.memberValue
        case .letterSpacing:
            return try WebBrowser.number("\(style).letterSpacing === 'normal' ? 0 : parseFloat(\(style).letterSpacing)", on: e)?
                .memberValue
        case .horizontalTextAlignment:
            let align = try WebBrowser.evaluate("\(style).textAlign", on: e) ?? "start"
            let rightToLeft = try WebBrowser.truth("\(style).direction === 'rtl'", on: e)
            let alignment: TextAlignment = switch align {
            case "center": .center
            case "end": .end
            case "right": rightToLeft ? .start : .end
            case "left": rightToLeft ? .end : .start
            default: .start
            }
            return alignment.memberValue
        case .lineBreak:
            let wraps = try WebBrowser.truth("\(style).whiteSpace.includes('wrap')", on: e)
            if wraps {
                return (try WebBrowser.truth("\(style).wordBreak === 'break-all'", on: e) ? LineBreak.characterWrap : .wordWrap)
                    .memberValue
            }
            return (try WebBrowser.truth("\(style).textOverflow === 'ellipsis'", on: e) ? LineBreak.tailTruncation : .noWrap)
                .memberValue
        case .lineHeight:
            return try WebBrowser.number(
                "\(style).lineHeight === 'normal' ? null : parseFloat(\(style).lineHeight) / parseFloat(\(style).fontSize)", on: e)?
                .memberValue
        case .verticalTextAlignment:
            let align = try WebBrowser.evaluate("\(style).alignContent", on: e) ?? ""
            return (align == "center" ? VerticalTextAlignment.center : align == "end" || align == "flex-end" ? .bottom : .top).memberValue
        case .maximumLines:
            let clamp = try WebBrowser.evaluate("\(style).webkitLineClamp", on: e) ?? "none"
            return .some(Int(clamp).map(\.memberValue))
        case .padding:
            let sides = try numbers("['InlineStart', 'Top', 'InlineEnd', 'Bottom'].map((s) => parseFloat(\(style)['padding' + s]))", on: e)
            return sides.count == 4 ? Insets(start: sides[0], top: sides[1], end: sides[2], bottom: sides[3]).memberValue : nil
        default: return nil
        }
    }

    // MARK: - Fields

    private func fieldHolds(_ property: PropertyKey, _ field: WebTextInputView) throws -> MemberValue?? {
        let e = field.node
        switch property {
        case BorderElementContract.stroke.token, BorderElementContract.lineWidth.token, .shape:
            return try boxHolds(property, field)
        case .text: return try WebBrowser.evaluate("e.value", on: e)?.memberValue ?? "".memberValue
        case .placeholder: return .some(try WebBrowser.evaluate("e.placeholder || null", on: e)?.memberValue)
        case .isReadOnly: return try WebBrowser.truth("e.readOnly", on: e).memberValue
        case .showsClearButton: return try WebBrowser.truth("e.dataset.clears !== 'none'", on: e).memberValue
        case .isPassword: return try WebBrowser.truth("e.type === 'password'", on: e).memberValue
        // The browser counts in UTF-16 units; the characters they cover are read back.
        case .selection:
            guard let start = try WebBrowser.number("e.selectionStart", on: e),
                  let end = try WebBrowser.number("e.selectionEnd", on: e),
                  let words = try WebBrowser.evaluate("e.value", on: e)
            else { return nil }
            let selection = InputWordsArithmetic.characterSelection(utf16Start: Int(start), length: Int(end - start),
                in: words)
            return TextSelection(start: selection.start, count: selection.length).memberValue
        case .isSpellCheckEnabled: return try WebBrowser.truth("e.spellcheck", on: e).memberValue
        case .isTextPredictionEnabled: return try WebBrowser.truth("e.autocomplete !== 'off'", on: e).memberValue
        case .submitLabel:
            let hint = try WebBrowser.evaluate("e.enterKeyHint", on: e) ?? ""
            let label: SubmitLabel = switch hint {
            case "done": .done
            case "go": .go
            case "next": .next
            case "search": .search
            case "send": .send
            default: .automatic
            }
            return label.memberValue
        case .inputPurpose:
            let filled: [String: InputPurpose] = [
                "username": .username, "new-password": .newPassword, "one-time-code": .oneTimeCode,
            ]
            if let purpose = filled[try WebBrowser.evaluate("e.autocomplete", on: e) ?? ""] { return purpose.memberValue }
            let mode = try WebBrowser.evaluate("e.inputMode", on: e) ?? ""
            let purpose: InputPurpose = switch mode {
            case "email": .email
            case "url": .url
            case "tel": .telephone
            case "decimal", "numeric": .numeric
            default: .automatic
            }
            return purpose.memberValue
        case .growsWithText: return try WebBrowser.truth("e.hasAttribute('data-grows')", on: e).memberValue
        case .placeholderColor:
            // The browser resolves no style of `::placeholder`: the color is the variable the page paints it with.
            let painted = "((s) => s.getPropertyValue('--stateui-placeholder').trim() || s.getPropertyValue('--stateui-muted').trim())"
            return .some(try color("\(painted)(getComputedStyle(e))", on: e)?.memberValue)
        default: return nil
        }
    }

    // MARK: - Shapes

    /// How a shape's path is painted, as its attributes say: its brushes' colors, its outline's width, ends,
    /// joins and dashes - the dashes measured in its width, as StateUI measures them.
    private func shapeHolds(_ property: PropertyKey, _ shape: WebShapeView) throws -> MemberValue?? {
        let path = "e.querySelector('path')"
        let attribute = { (name: String) in try WebBrowser.evaluate("\(path).getAttribute('\(name)')", on: shape.node) }
        let width = Double(try attribute("stroke-width") ?? "") ?? 1
        switch property {
        case .fill:
            // A figure made of a blur is the page's blur under its color, cut to it; a painted one, its path's fill.
            let behind = "getComputedStyle(e.querySelector('.stateui-shape-backdrop') ?? e).backdropFilter"
            let blur = try WebBrowser.number(
                "parseFloat((\(behind).match(/blur\\(([\\d.]+)px\\)/) || [])[1]) || 0", on: shape.node) ?? 0
            if let thickness = Blur.Thickness.allCases.first(where: { WebBox.blur($0) == blur }) {
                return .some(Material.blur(Blur(thickness)).memberValue)
            }
            let painted = try attribute("fill") ?? "none"
            guard !painted.hasPrefix("url(") else { throw DriverCannot("read a gradient a shape is painted with") }
            return .some(try color("\(path).getAttribute('fill')", on: shape.node).map { Material.color($0).memberValue })
        case ShapeContract.stroke.token:
            let painted = try attribute("stroke") ?? "none"
            guard !painted.hasPrefix("url(") else { throw DriverCannot("read a gradient a shape is painted with") }
            return .some(try color("\(path).getAttribute('stroke')", on: shape.node).map { Brush.solidColor($0).memberValue })
        case ShapeContract.lineWidth.token: return width.memberValue
        case .miterLimit: return (Double(try attribute("stroke-miterlimit") ?? "") ?? 4).memberValue
        case .lineCap:
            let cap = try attribute("stroke-linecap")
            return (cap == "round" ? LineCap.round : cap == "square" ? .square : .flat).memberValue
        case .lineJoin:
            let join = try attribute("stroke-linejoin")
            return (join == "round" ? LineJoin.round : join == "bevel" ? .bevel : .miter).memberValue
        case .dash:
            let lengths = (try attribute("stroke-dasharray") ?? "").split(separator: " ").compactMap { Double($0) }
            return lengths.map { width > 0 ? $0 / width : 0 }.memberValue
        case .dashPhase: return ((Double(try attribute("stroke-dashoffset") ?? "") ?? 0) / max(width, .leastNonzeroMagnitude)).memberValue
        default: return nil
        }
    }

    // MARK: - A button's picture and words

    /// What a button holds of its picture and words: the picture's name and where it stands beside the words, how
    /// far from them, how it fills the button alone, and how the words break.
    private func buttonHolds(_ property: PropertyKey, _ e: Int32) throws -> MemberValue?? {
        func part(_ tag: String) throws -> Int32? {
            try WebBrowser.number("((p) => p ? stateui.numberOf(p) : null)(e.querySelector(':scope > \(tag)'))", on: e)
                .map { Int32($0) }
        }
        switch property {
        case .icon:
            return .some(try WebBrowser.evaluate("e.querySelector(':scope > img')?.dataset.source ?? null", on: e)
                .map { .string($0) })
        case .iconSide:
            let positions: [String: IconSide] = [
                "row": .start, "row-reverse": .end, "column": .top, "column-reverse": .bottom,
            ]
            return .some(positions[try WebBrowser.evaluate("getComputedStyle(e).flexDirection", on: e) ?? ""]?.memberValue)
        case .iconSpacing: return .some(try WebBrowser.number("parseFloat(getComputedStyle(e).gap) || 0", on: e)?.memberValue)
        case .iconSize:
            // The square the browser lays the picture out in, an icon's canvas drawn larger about it left out: its
            // side, the larger.
            return .some(try WebBrowser.number(
                "((p) => !p ? null : p.getClientRects().length == 0 ? 0"
                    + " : Math.max(parseFloat(getComputedStyle(p).width), parseFloat(getComputedStyle(p).height)))"
                    + "(e.querySelector(':scope > img'))",
                on: e)?.memberValue)
        case .contentMode:
            guard let picture = try part("img") else { return .some(nil) }
            return try contentMode(of: picture)
        default:
            guard let words = try part("span") else { return .some(nil) }
            return try wordsHolds(property, words)
        }
    }

    // MARK: - Boxes

    /// What a box StateUI draws holds: its fill, its outline and its shape, as the page draws them.
    func boxHolds(_ property: PropertyKey, _ view: WebDOMView) throws -> MemberValue?? {
        let e = view.node
        let style = "getComputedStyle(e)"
        switch property {
        case .clipsContent: return try WebBrowser.truth("\(style).overflow === 'hidden'", on: e).memberValue
        case .letsInputThrough: return try WebBrowser.truth("e.hasAttribute('data-lets-through')", on: e).memberValue
        case .background:
            // A page has no glass: the filter's blur says the blur drawn; else the box's color.
            let blur = try WebBrowser.number(
                "parseFloat((\(style).backdropFilter.match(/blur\\(([\\d.]+)px\\)/) || [])[1]) || 0", on: e) ?? 0
            if let thickness = Blur.Thickness.allCases.first(where: { WebBox.blur($0) == blur }) {
                return .some(Material.blur(Blur(thickness)).memberValue)
            }
            return .some(try color("\(style).backgroundColor", on: e, unlessClear: true).map { Material.color($0).memberValue })
        case BorderElementContract.stroke.token:
            let drawn = try WebBrowser.truth("\(style).borderTopStyle !== 'none' && parseFloat(\(style).borderTopWidth) > 0", on: e)
            return .some(drawn ? try color("\(style).borderTopColor", on: e, unlessClear: true).map { Brush.solidColor($0).memberValue } : nil)
        case BorderElementContract.lineWidth.token:
            return try WebBrowser.number("\(style).borderTopStyle === 'none' ? 0 : parseFloat(\(style).borderTopWidth)", on: e)?.memberValue
        case .shape:
            if try WebBrowser.truth("\(style).borderTopLeftRadius.endsWith('%')",
                on: e) { return BoxShape.ellipse.memberValue }
            let radius = try WebBrowser.number("parseFloat(\(style).borderTopLeftRadius) || 0", on: e) ?? 0
            return (radius == 0 ? BoxShape.rectangle : .roundedRectangle(radius)).memberValue
        default: return nil
        }
    }

    // MARK: - Parts

    /// The part of the host's own transform `property` names.
    static func transform(_ property: PropertyKey, of view: WebDOMView) -> MemberValue? {
        let transform = view.ownDrawing
        let value: Double? = switch property {
        case .translationX: transform.translationX
        case .translationY: transform.translationY
        case .rotation: transform.rotation
        case .rotationX: transform.rotationX
        case .rotationY: transform.rotationY
        case .scale: transform.scaleX == transform.scaleY ? transform.scaleX : nil
        case .scaleX: transform.scaleX
        case .scaleY: transform.scaleY
        case .pivotX: transform.pivotX
        case .pivotY: transform.pivotY
        default: nil
        }
        return value?.memberValue
    }

    /// The day `script` writes on `e` - the browser's "YYYY-MM-DD" - nil for none.
    private func day(_ script: String, on e: Int32) throws -> LocalDate? {
        let parts = (try WebBrowser.evaluate(script, on: e) ?? "").split(separator: "-").compactMap { Int($0) }
        return parts.count == 3 ? LocalDate(year: parts[0], month: parts[1], day: parts[2]) : nil
    }

    /// Whether the scroller's bars stand along the way `overflow` names: always, never, or where it scrolls.
    private func bars(_ overflow: String, on e: Int32) throws -> MemberValue?? {
        if try WebBrowser.truth("getComputedStyle(e).\(overflow) === 'scroll'", on: e) { return ScrollIndicatorVisibility.visible.memberValue }
        let never = try WebBrowser.truth("e.dataset.bars === 'never'", on: e)
        return (never ? ScrollIndicatorVisibility.never : .automatic).memberValue
    }

    /// The picture the `<img>` shows, by its name; nil for none.
    private func source(of image: WebImageView) throws -> MemberValue? {
        try picture("e", on: image.node)
    }

    /// The picture the `<img>` `script` finds on `e` shows, by the name it was given where the file shown is one
    /// that name stands for - a PNG not found gives way to its SVG - else by the file; nil for none shown.
    func picture(_ script: String, on e: Int32) throws -> MemberValue? {
        let said = try WebBrowser.evaluate(
            "((i) => i && !i.hidden && i.getAttribute('src') ? i.getAttribute('src') + '\\n' + (i.dataset.source ?? '') : null)(\(script))",
            on: e) ?? ""
        let parts = said.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let address = parts.first, address.hasPrefix("Images/") else { return nil }
        // A drawing's view after `#` is how it fills its room, not its name.
        let shown = String(address.dropFirst("Images/".count).prefix { $0 != "#" })
        let given = parts.count > 1 ? parts[1] : ""
        let name = !given.isEmpty && PictureArithmetic.files(for: given).contains(shown) ? given : shown
        return .string(name)
    }

    private func contentMode(of e: Int32) throws -> MemberValue?? {
        let fit = try WebBrowser.evaluate("getComputedStyle(e).objectFit", on: e)
        let mode: ContentMode? = switch fit {
        case "contain": .fit
        case "cover": .fill
        case "fill": .stretch
        case "none": .center
        default: nil
        }
        return .some(mode?.memberValue)
    }

    /// `script`'s color on `e`; nil for none - and, `unlessClear`, for one wholly clear.
    func color(_ script: String, on e: Int32, unlessClear: Bool = false) throws -> Color? {
        let channels = try numbers("stateui.channels(\(script))", on: e, separator: ",")
        guard channels.count == 4, !(unlessClear && channels[3] == 0) else { return nil }
        return Color(red: Int(channels[0]), green: Int(channels[1]), blue: Int(channels[2]), opacity: Double(Int(channels[3])) / 255)
    }

    /// `script`'s list of numbers on `e`.
    func numbers(_ script: String, on e: Int32, separator: Character = "\u{0}") throws -> [Double] {
        (try WebBrowser.evaluate(script, on: e) ?? "").split(separator: separator).compactMap { Double($0) }
    }

    /// `script`'s list of words on `e`.
    func words(_ script: String, on e: Int32) throws -> [String] {
        guard let joined = try WebBrowser.evaluate(script, on: e), !joined.isEmpty else { return [] }
        return joined.split(separator: "\u{0}", omittingEmptySubsequences: false).map(String.init)
    }
}

extension WebDriver {
    /// What a web view shows, as its frame holds it: a document of the page's own read back from the address made
    /// for it, its links' base from the `<base>` written before it; else the address the frame was given.
    func source(of frame: WebIFrameView) throws -> MemberValue? {
        let script = "((f) => { let a; try { a = f.contentWindow.location.href; } catch { return 'url ' + f.src; }"
            + " if (!a.startsWith('blob:')) return a === 'about:blank' ? null : 'url ' + a;"
            + " const x = new XMLHttpRequest(); x.open('GET', a, false); x.send(); return 'html ' + x.responseText; })"
            + "(e.querySelector('iframe'))"
        guard let said = try WebBrowser.evaluate(script, on: frame.node) else { return nil }
        if said.hasPrefix("url ") { return WebViewSource.address(String(said.dropFirst(4))).memberValue }
        var document = Substring(said.dropFirst(5))
        var base: String?
        if document.hasPrefix("<base href=\""), let end = document.firstIndex(of: ">") {
            let written = document[document.index(document.startIndex, offsetBy: 12)..<end].dropLast()
            base = String(written).replacingAll("&quot;", with: "\"")
            document = document[document.index(after: end)...]
        }
        return WebViewSource.html(String(document), baseAddress: base).memberValue
    }

    /// The shortcut the element of `node` names to assistive technology (`aria-keyshortcuts`); nil for none.
    func shortcut(on node: Int32) throws -> MemberValue? {
        let onApple = try WebBrowser.truth("/Mac|iPhone|iPad|iPod/.test(navigator.platform ?? '')", on: 0)
        return try WebBrowser.evaluate("e.getAttribute('aria-keyshortcuts')", on: node)
            .flatMap { WebShortcuts.shortcut(spelled: $0, onApple: onApple) }?.memberValue
    }
}

extension String {
    /// The words with every `old` in them `new`.
    func replacingAll(_ old: String, with new: String) -> String {
        split(separator: old, omittingEmptySubsequences: false).joined(separator: new)
    }
}
