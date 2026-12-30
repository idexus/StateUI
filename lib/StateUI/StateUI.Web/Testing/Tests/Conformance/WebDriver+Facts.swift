// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
@testable import StateUIWeb

/// The facts the Web driver reads besides a member - the keyboard's focus, what a press reaches, the drawing order,
/// where a view stands, the color shown, the question and the file dialog showing, what was launched, the theme,
/// what assistive technology was told, what is kept, the bar - and the bar's actions chosen, a question answered and
/// files chosen, as the user does.
/// Design: docs/design/host/conformance.md#the-driver
extension WebDriver {
    func focused(_ element: MountedElement) throws -> Bool {
        let view = try self.view(of: element, reading: .layoutFrame)
        return try WebBrowser.truth("e.contains(document.activeElement)", on: view.node)
    }

    func reaches(_ element: MountedElement, at point: Point) throws -> Bool {
        let view = try self.view(of: element, reading: .layoutFrame)
        // The point is of the element's laid-out rectangle, no transform in it.
        guard let corner = (element.native as? WebElement)?.windowCorner else { return false }
        let (x, y) = (corner.x + point.x, corner.y + point.y)
        return try WebBrowser.truth(
            "((hit) => !!hit && e.contains(hit))(document.elementFromPoint(\(x), \(y)))", on: view.node)
    }

    /// The blur the inset's layer stands on, as the page lays it out.
    func showsEdge(under view: MountedElement) throws -> Bool {
        guard let layer = (view.parent?.native as? WebElement)?.view as? WebLayoutView else {
            throw DriverCannot("read the edge under an inset")
        }
        return try numbers(
            "[e.querySelector(':scope > .stateui-inset-ground')?.getBoundingClientRect().height ?? 0]", on: layer.node).first ?? 0 > 0
    }

    /// The layout's children by where the page paints each one's node among the layout node's children: by its
    /// z-index, then its place in the document - the last painted last.
    func drawingOrder(of layout: MountedElement) throws -> [MountedElement] {
        let cannot = DriverCannot("read the drawing order of \(layout.type.name)")
        guard let parent = (layout.native as? WebElement)?.view else { throw cannot }
        try WebBrowser.run("window.stateuiLayout = e", on: (parent as? WebLayoutView)?.childContainer.node ?? parent.node)
        return try layout.presentedChildren.map { child in
            guard let node = (child.native as? WebElement)?.view?.node else { throw cannot }
            let key = try numbers("""
                ((n) => { const p = window.stateuiLayout; while (n && n.parentElement !== p) n = n.parentElement; \
                return n ? [parseInt(getComputedStyle(n).zIndex) || 0, [...p.children].indexOf(n)] : []; })(e)
                """, on: node)
            guard key.count == 2 else { throw cannot }
            return (child, key[0], key[1])
        }
        .sorted { ($0.1, $0.2) < ($1.1, $1.2) }.map(\.0)
    }

    func place(of element: MountedElement) throws -> Rect {
        let view = try self.view(of: element, reading: .layoutFrame)
        let numbers = try numbers("e.isConnected ? stateui.box(e) : []", on: view.node)
        guard !numbers.isEmpty else { throw NotPlaced(element) }
        guard numbers.count == 4 else { throw DriverCannot("read where \(element.type.name) stands") }
        let laid = Rect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
        return view.frame(laidOut: laid) ?? laid
    }

    /// Where the element's view is drawn in the window: the browser's box of its node, every transform on it and
    /// above it in.
    func drawnRect(of element: MountedElement) throws -> Rect {
        guard let view = (element.native as? WebElement)?.view else {
            throw DriverCannot("read where \(element.type.name) is drawn")
        }
        let numbers = try numbers(
            "((r) => [r.left, r.top, r.width, r.height].join('\\u0000'))(e.getBoundingClientRect())", on: view.node)
        guard numbers.count == 4 else { throw DriverCannot("read where \(element.type.name) is drawn") }
        return Rect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
    }

    /// The color the window shows at `point` of `element`; nil where it shows what stands there without it.
    func color(of element: MountedElement, at point: Point) throws -> Color? {
        try colors(of: element, at: [point])[0]
    }

    /// The colors the window shows at each of `points` of `element`, where they differ from what shows there
    /// without the element: two pictures of the page's own, one with the element and one with it unseen - which lays
    /// nothing out anew - however many the points.
    func colors(of element: MountedElement, at points: [Point]) throws -> [Color?] {
        guard let view = (element.native as? WebElement)?.view else { throw DriverCannot("read the color of \(element.type.name)") }
        let box = try box(of: view.node)
        let frame = DrawingFrame(width: box.width, height: box.height)
        guard frame.covers(points, of: element.type) else { throw DriverCannot("obtain a complete drawing of \(element.type.name)") }
        // The points of the view's frame, which a picture filling its room reaches past.
        let at = points.map { Point(x: box.x + view.reach + $0.x, y: box.y + view.reach + $0.y) }
        let shown = try pixels(at)
        try WebBrowser.run("e.dataset.stateuiSeen = e.style.visibility; e.style.visibility = 'hidden'", on: view.node)
        let behind = try pixels(at)
        try WebBrowser.run("e.style.visibility = e.dataset.stateuiSeen; delete e.dataset.stateuiSeen", on: view.node)
        return zip(shown, behind).map { $0 == $1 ? nil : $0 }
    }

    /// The colors of the window's picture at `points` in it, read from one picture.
    private func pixels(_ points: [Point]) throws -> [Color] {
        guard !points.isEmpty else { return [] }
        let channels = (WebBrowser.ask([("pixel", .points(points))]) ?? "").split(separator: ",").compactMap { Int($0) }
        guard channels.count == 4 * points.count else { throw DriverCannot("read the window's picture") }
        return points.indices.map {
            Color(red: channels[4 * $0], green: channels[4 * $0 + 1], blue: channels[4 * $0 + 2], opacity: Double(channels[4 * $0 + 3]) / 255)
        }
    }

    func question(over element: MountedElement) throws -> ShownQuestion? {
        let shown = "document.querySelector('dialog.stateui-question[open]')"
        guard try WebBrowser.truth("!!\(shown)", on: 0) else { return nil }
        let title = try WebBrowser.evaluate("\(shown).querySelector('h2')?.textContent ?? ''", on: 0) ?? ""
        let message = try WebBrowser.evaluate("\(shown).querySelector('p')?.textContent ?? ''", on: 0) ?? ""
        let buttons = try words("[...\(shown).querySelectorAll('button')].map((b) => b.textContent)", on: 0)
        let field = try WebBrowser.evaluate("\(shown).querySelector('input')?.value", on: 0)
        return ShownQuestion(title: title, message: message, buttons: buttons, field: field)
    }

    /// The question showing answered by its button doing `button`, its field first holding `typing`.
    func answer(_ button: QuestionButton, typing: String?, on element: MountedElement) throws {
        let shown = "document.querySelector('dialog.stateui-question[open]')"
        guard try WebBrowser.truth("!!\(shown)", on: 0) else { throw DriverCannot(.answer(button, typing: typing), on: element) }
        if let typing {
            try WebBrowser.run("\(shown).querySelector('input').focus(); \(shown).querySelector('input').select()")
            if typing.isEmpty { press("Backspace") } else { WebBrowser.ask([("insertText", .words(typing))]) }
        }
        let named = "\(shown).querySelector('button[data-answer=\"\(WebQuestion.answer(of: button))\"]')"
        guard try WebBrowser.truth("!!\(named)", on: 0) else { throw DriverCannot("find the answer \(button)") }
        // The question rises as it opens, and the mouse reaches the page a moment after the measure: the answer is
        // measured once it stands.
        // Design: docs/design/platforms/web/runtime.md#the-conformance-run
        for _ in 0..<150 {
            guard try !WebBrowser.truth("stateui.still(\(named))", on: 0) else { break }
            WebBrowser.pause()
        }
        let numbers = try numbers("stateui.box(\(named))", on: 0)
        guard numbers.count == 4 else { throw DriverCannot("find the answer \(button)") }
        let box = Rect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
        mouse("mousePressed", at: Point(x: box.width / 2, y: box.height / 2), in: box)
        mouse("mouseReleased", at: Point(x: box.width / 2, y: box.height / 2), in: box)
    }

    /// The file dialog the relay holds: one that opens or one that saves.
    func fileDialog(over element: MountedElement) throws -> ShownFileDialog? {
        switch try WebBrowser.evaluate("stateui.fileDialog?.kind ?? ''", on: 0) {
        case "open": .open
        case "save": .save
        default: nil
        }
    }

    /// The file dialog the relay holds answered as the user does, by the driver's files of `names` - none cancels it -
    /// in a turn of the page's own.
    /// What the share sheet the relay holds offers: its words, then its address on a line of its own.
    func shared(over element: MountedElement) throws -> String? {
        let offered = try WebBrowser.evaluate("stateui.share?.offered ?? ''", on: 0) ?? ""
        return offered.isEmpty ? nil : offered
    }

    /// Answers the share sheet the relay holds as the user would: shared, or cancelled.
    func answerShare(_ shared: Bool, on element: MountedElement) throws {
        let answering = "(s) => !!s && (stateui.share = null, setTimeout(() => s.answer(\(shared)), 0), true)"
        guard try WebBrowser.truth("(\(answering))(stateui.share)", on: 0) else {
            throw DriverCannot(.answerShare(shared: shared), on: element)
        }
    }

    func answerFiles(_ names: [String], on element: MountedElement) throws {
        let chosen = names.map(WebBrowser.quoted).joined(separator: ",")
        let answering = "(d) => !!d && (stateui.fileDialog = null, setTimeout(() => d.answer([\(chosen)]), 0), true)"
        guard try WebBrowser.truth("(\(answering))(stateui.fileDialog)", on: 0) else {
            throw DriverCannot(.answerFiles(names), on: element)
        }
    }

    /// What the relay would have opened, in order: an address as written, a file by its name.
    func launched() throws -> [String] {
        try words("stateui.launched", on: 0)
    }

    /// Empties the driver's files, the dialog held and what was launched, as each case starts.
    func emptyFiles() {
        try? WebBrowser.run("stateui.files = new Map(); stateui.fileDialog = null; stateui.launched = []")
    }

    /// The color scheme the page's root stands in: the one it holds, else the system's.
    func theme() throws -> Theme {
        let held = try WebBrowser.evaluate("getComputedStyle(document.documentElement).colorScheme", on: 0) ?? ""
        if held == "dark" { return .dark }
        if held == "light" { return .light }
        return try WebBrowser.truth("matchMedia('(prefers-color-scheme: dark)').matches", on: 0) ? .dark : .light
    }

    /// The accent the page draws its controls in: its accent's color, as a probe on the page shows it.
    func accent() throws -> Color {
        let shown = "(() => { const p = document.createElement('span'); p.style.color = 'var(--stateui-accent)'; "
            + "document.body.append(p); const c = getComputedStyle(p).color; p.remove(); return c; })()"
        guard let accent = try color(shown, on: 0) else { throw DriverCannot("read the accent the application draws in") }
        return accent
    }

    /// The request cases' server: the page's own, which `run-in-browser.mjs` answers under this address - a page
    /// stands, so the address names no scheme.
    func served() throws -> String {
        "/stateui-served"
    }

    /// The requests for `/held` the page's server took and those stopped, asked of it as the page asks.
    func heldRequests() throws -> (taken: Int, stopped: Int) {
        let said = try WebBrowser.evaluate(
            "(() => { const asked = new XMLHttpRequest(); asked.open('GET', '/stateui-held', false); asked.send(); "
                + "return asked.responseText; })()", on: 0) ?? ""
        let counts = said.split(separator: " ").compactMap { Int($0) }
        guard counts.count == 2 else { throw DriverCannot("count the requests held") }
        return (counts[0], counts[1])
    }

    /// What assistive technology was told, a few frames given for the page's live region to say it.
    func announced() throws -> [String] {
        for _ in 0..<10 {
            guard try words("stateui.announced", on: 0).isEmpty else { break }
            WebBrowser.pause()
        }
        return try words("stateui.announced", on: 0)
    }

    func kept(_ key: String, inScene: Bool) throws -> String? {
        if inScene {
            let scenes = try WebBrowser.evaluate("localStorage.getItem('StateUI kept scenes: Conformance')", on: 0)
            return KeptScenes(scenes ?? "").scenes.first?.values[key]?.string
        }
        let words = try WebBrowser.evaluate("localStorage.getItem('StateUI kept values: Conformance')", on: 0) ?? ""
        return KeptValuesText(words).words[key]
    }

    /// The bar's action of the toolbar item `element` chosen, as the user's click does - one behind the bar chosen
    /// from the menu its More opens.
    func chooseAction(_ element: MountedElement) throws {
        if let button = try barButtons().first(where: { $0.item === element }) { return try click(button) }
        // Behind the More of a bar at a page's foot: its own item there.
        if footToolbars(in: runtime?.runtime.tree.root).contains(where: { $0.standsBehindForTesting(element) }) {
            try openMore(holding: element)
            return try click(try openItem(element.value(.text)?.string ?? "", depth: 0))
        }
        guard let item = try behindTheBar(element) else { throw DriverCannot(.activate, on: element) }
        try click(item)
    }

    /// The button of the toolbar item `element` in the menu behind the bar, opened; nil where it stands there not.
    func behindTheBar(_ element: MountedElement) throws -> Int32? {
        let caption = element.value(.text)?.string ?? ""
        let bar = try bar(over: element)
        let script = "((m) => ((b) => b ? stateui.numberOf(b) : null)(m && [...m.children].find((c) => "
            + "[...c.querySelectorAll('span')].pop()?.textContent === \(WebBrowser.quoted(caption)))))"
            + "([...document.querySelectorAll('.stateui-menu')].find((m) => m.matches(':popover-open')))"
        // The detail's More, then the sidebar's part's.
        for more in [Self.more, Self.sidebarMore] {
            guard try WebBrowser.truth("((b) => b && !b.hidden)(e.querySelector('\(more)'))", on: bar) else { continue }
            try click(bar, part: more)
            if let node = try WebBrowser.number(script, on: 0) { return Int32(node) }
            press("Escape")
        }
        return nil
    }

    /// The bar's own More, at its end, and the one of its part over the sidebar.
    static let more = ":scope > .stateui-bar-actions > button:has(> [data-glyph=more])"
    static let sidebarMore = ".stateui-bar-side button:has(> [data-glyph=more])"

    /// What the toolbar item `element` holds, as its button on the bar - or in the menu behind it - shows it.
    func toolbarItemHolds(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue?? {
        if let button = try barButtons().first(where: { $0.item === element }) {
            let e = button.node
            switch property {
            case .shows:
                return TextAndIconReading.said(
                    text: try WebBrowser.truth("!e.querySelector('span').hidden", on: e),
                    icon: try WebBrowser.truth("((i) => !!i && !i.hidden)(e.querySelector('img'))", on: e))
            case .isOn: return try WebBrowser.truth("e.getAttribute('aria-pressed') === 'true'", on: e).memberValue
            case .showsMenuArrow:
                let shows = "e.dataset.menu === 'opens' && !e.hasAttribute('data-bare')"
                return try WebBrowser.truth(shows, on: e).memberValue
            // An action names itself; words on the bar show theirs.
            case .text:
                return try WebBrowser.evaluate("e.getAttribute('aria-label') ?? e.querySelector('span').textContent", on: e)?
                    .memberValue
            case .isEnabled: return try (!WebBrowser.truth("e.disabled", on: e)).memberValue
            case ActionElementContract.role.token:
                let destructive = try WebBrowser.truth("e.hasAttribute('data-destructive')", on: e)
                return (destructive ? ActionRole.destructive : .normal).memberValue
            case .accessibilityIdentifier: return .some(try WebBrowser.evaluate("e.dataset.identifier ?? null", on: e)?.memberValue)
            case .icon: return .some(try picture("e.querySelector('img')", on: e))
            case .keyboardShortcut: return .some(try shortcut(on: e))
            // The look the application gives it: its box, and its words.
            case .background, BorderElementContract.stroke.token, BorderElementContract.lineWidth.token, .shape:
                return try boxHolds(property, button)
            case .textColor, .fontSize, .fontWeight, .fontFamily, .fontAttributes, .textRole, .isFontAutoScalingEnabled,
                 .padding:
                return try wordsHolds(property, e)
            default: return nil
            }
        }
        return nil
    }

    /// The button standing for the bar's item `element`, or the group for its group; nil for any other element.
    func barView(of element: MountedElement) throws -> WebDOMView? {
        switch element.type {
        case .toolbarButton, .toolbarToggle, .toolbarLabel: return try barButtons().first { $0.item === element }
        case .toolbarGroup: return runtime?.roster.controllers.first?.window.bar.shownGroups.first { $0.group === element }
        default: return nil
        }
    }

    /// The bar at `edge` of `page` as the user meets it: each edge's groups of actions, then those behind the bar's
    /// More - at its top the window's bar, at its foot the page's own.
    func bar(of page: MountedElement, at edge: ToolbarEdge) throws -> String {
        guard edge == .top else { return try toolbar(of: page) }
        guard let bar = runtime?.roster.controllers.first?.window.bar else { throw DriverCannot("read the bar of \(page.type.name)") }
        let groups = { (edge: String) throws -> [[String]] in try Self.groups(edge, on: bar.node, buttons: Array(bar.buttons.values)) }
        // A sidebar view's page reads its part: the sidebar's over the sidebar, the detail's beside it.
        guard page.splitBarPane?.pane == .sidebar else {
            let leading = try groups(".stateui-bar-start > .stateui-bar-actions")
            let trailing = try groups(":scope > .stateui-bar-actions")
            return BarTranscript.said(leading: leading, trailing: trailing, overflow: try overflow(of: page, behind: Self.more))
        }
        let leading = try groups(".stateui-bar-side > .stateui-bar-actions[data-edge=start]")
        let trailing = try groups(".stateui-bar-side > .stateui-bar-actions:not([data-edge])")
        return BarTranscript.said(leading: leading, trailing: trailing, overflow: try overflow(of: page, behind: Self.sidebarMore))
    }

    /// The bar at `page`'s foot: its groups at either edge, then those behind its More; nothing while it shows none.
    private func toolbar(of page: MountedElement) throws -> String {
        try said((page.native as? WebElement)?.footBar?.toolbar)
    }

    /// The bar a toolbar standing in content shows: its own, read as a page's foot is.
    func toolbar(_ toolbar: MountedElement) throws -> String {
        guard let bar = (toolbar.native as? WebElement)?.view as? WebBottomToolbar else {
            throw DriverCannot("read the bar \(toolbar.type.name) shows")
        }
        waitForPlacement(of: toolbar)
        return try said(bar)
    }

    /// What `toolbar` shows: its groups at either edge, then those behind its More; nothing while it shows none.
    private func said(_ toolbar: WebBottomToolbar?) throws -> String {
        guard let toolbar, try WebBrowser.truth("!e.hidden && !e.closest('[hidden]')", on: toolbar.node)
        else { return BarTranscript.said(leading: [], trailing: [], overflow: []) }
        let buttons = Array(toolbar.buttons.values)
        let leading = try Self.groups(":scope > .stateui-bar-actions[data-edge=start]", on: toolbar.node, buttons: buttons)
        let trailing = try Self.groups(":scope > .stateui-bar-actions:not([data-edge])", on: toolbar.node, buttons: buttons)
        var overflow: [String] = []
        if try WebBrowser.truth("!e.hidden", on: toolbar.more.node) {
            overflow = try openMenu { try click(toolbar.more) }
        }
        return BarTranscript.said(leading: leading, trailing: trailing, overflow: overflow)
    }

    /// The groups standing in `edge` under the bar `node`, each its shown items said by the elements of `buttons`,
    /// and the room shown among them - `~`, or `~` and the width it stands.
    private static func groups(_ edge: String, on node: Int32, buttons: [WebBarButton]) throws -> [[String]] {
            let script = "[...e.querySelectorAll('\(edge) > :is(.stateui-bar-group, .stateui-bar-room)')]"
                + ".filter((g) => !(g.classList.contains('stateui-bar-room') && g.hidden)).map((g) => g.classList"
                + ".contains('stateui-bar-room') ? '~' + (g.hasAttribute('data-width') ? Math.round(g.getBoundingClientRect()"
                + ".width) : '') : [...g.children]"
                + ".filter((b) => !b.hidden).map((b) => stateui.numberOf(b) + (b.disabled ? '!' : '')).join(',')).join(';')"
            let said = try WebBrowser.evaluate(script, on: node) ?? ""
            return said.split(separator: ";").map { group in
                if group.hasPrefix("~") { return BarTranscript.room(width: Double(group.dropFirst())) }
                return group.split(separator: ",").compactMap { word in
                    let enabled = !word.hasSuffix("!")
                    guard let node = Int32(word.filter(\.isNumber)),
                          let item = buttons.first(where: { $0.node == node })?.item else { return nil }
                    return BarTranscript.word(item, enabled: enabled)
                }
            }.filter { !$0.isEmpty }
    }

    /// The actions behind the bar's More found by `more`, as its menu shows them before the page's menus.
    private func overflow(of page: MountedElement, behind more: String) throws -> [String] {
        let bar = try self.bar(over: page)
        guard try WebBrowser.truth("!e.querySelector('\(more)').hidden", on: bar) else { return [] }
        return try openMenu { try click(bar, part: more) }
    }

    /// The actions the menu `click` opens shows, its sections run together, each said by its element: the page's menus
    /// after them, no bar's items, left out. One still closing from the last reading is closed first - a click on its
    /// button would only close it - and one asked for is waited for.
    private func openMenu(by click: () throws -> Void) throws -> [String] {
        let menus = "[...document.querySelectorAll('.stateui-menu')].filter((m) => m.matches(':popover-open'))"
        try WebBrowser.run("\(menus).forEach((m) => m.hidePopover())", on: 0)
        let wait = { (open: Bool) in
            for _ in 0..<150 {
                guard (try? WebBrowser.truth("\(menus).length > 0", on: 0)) != open else { break }
                WebBrowser.pause()
            }
        }
        try click()
        // Closed before this answers: an Escape still on its way would close the menu the next reading opens.
        defer {
            press("Escape")
            wait(false)
        }
        wait(true)
        let open = "\(menus)[0]"
        let script = "((m) => { const out = []; for (const c of m ? m.children : []) {"
            + " if (c.getAttribute('role') === 'separator' || c.classList.contains('stateui-menu')) continue;"
            + " out.push((c.disabled ? '!' : '') + ([...c.querySelectorAll('span')].pop()?.textContent ?? '')); }"
            + " return out.join(String.fromCharCode(10)); })(\(open))"
        let said = try WebBrowser.evaluate(script, on: 0) ?? ""
        let items = toolbarItems(in: runtime?.runtime.tree.root)
        return said.split(separator: "\n").compactMap { line in
            let enabled = !line.hasPrefix("!")
            let caption = String(enabled ? line : line.dropFirst())
            return items.first { $0.value(.text)?.string == caption }.map { BarTranscript.word($0, enabled: enabled) }
        }
    }

    /// Every toolbar item under `element`, its slots included.
    private func toolbarItems(in element: MountedElement?) -> [MountedElement] {
        guard let element else { return [] }
        let own = NodeType.toolbarItemTypes.contains(element.type) ? [element] : []
        return own + (element.children + element.slots).flatMap { toolbarItems(in: $0) }
    }

    /// The bar's items, in their order on the page, then those of the bars at the pages' feet.
    func barButtons() throws -> [WebBarButton] {
        guard let bar = runtime?.roster.controllers.first?.window.bar else { return [] }
        let order = try numbers("[...e.querySelectorAll('.stateui-bar-group > *')].map(stateui.numberOf)", on: bar.node)
        let buttons = bar.buttons.values
        let feet = footToolbars(in: runtime?.runtime.tree.root).flatMap(\.buttons.values)
        return order.compactMap { node in buttons.first { Double($0.node) == node } } + feet
    }

    /// The bars at the feet of the pages under `element`.
    func footToolbars(in element: MountedElement?) -> [WebBottomToolbar] {
        guard let element else { return [] }
        // A page's foot, and a toolbar standing in content: the one bar.
        let own = element.type == .page ? [(element.native as? WebElement)?.footBar?.toolbar].compactMap { $0 }
            : element.type == .toolbar ? [(element.native as? WebElement)?.view as? WebBottomToolbar].compactMap { $0 } : []
        return own + element.children.flatMap { footToolbars(in: $0) }
    }
}
