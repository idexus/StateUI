import StateUI

enum HeaderPart: Hashable, CaseIterable { case panels, tabs, picker, toolbar, menu }
enum HeaderForm: Equatable {
    case tools, tabs, picker, menu

    func parts(narrow: Bool) -> [HeaderPart] {
        var shown: [HeaderPart] = narrow ? [.panels] : []
        switch self {
        case .tools: shown += [.tabs, .toolbar, .menu]
        case .tabs: shown += [.tabs, .menu]
        case .picker: shown += [.picker, .menu]
        case .menu: shown.append(.menu)
        }
        return shown
    }
}

struct HeaderRoom: Equatable {
    var available = 0.0
    var measured: [HeaderPart: Double] = [:]
    func preferredWidth(narrow: Bool) -> Double {
        measured[.tabs, default: 0] + measured[.menu, default: 0] + (narrow ? measured[.panels, default: 0] : 0)
    }

    func form(narrow: Bool) -> HeaderForm {
        guard let menu = measured[.menu], let tabs = measured[.tabs], let picker = measured[.picker],
              let actions = measured[.toolbar], !narrow || measured[.panels] != nil else { return .menu }
        let room = available - (narrow ? (measured[.panels] ?? 0) : 0)
        if tabs + actions + menu <= room { return .tools }
        if tabs + menu <= room { return .tabs }
        return picker + menu <= room ? .picker : .menu
    }
}

struct DeskHeader: View {
    @State private var displayed: Set<HeaderPart> = []
    let session: DeskSession
    let panel: DeskNode
    let carry: LocalDrag<DeskSource>
    let geometry: DeskGeometry

    private var tools: DeskTools { DeskTools(session: session, panel: panel) }

    var body: some View {
        let narrow = session.narrow
        let parts: [HeaderPart] = (narrow ? [.panels] : []) + [.tabs, .picker, .toolbar, .menu]
        return ZStack {
            Layout(parts) { part in
                slot(part)
            } placements: { context in
                Self.plan(parts, context, narrow: narrow).placements
            }
            .measure { context in
                Self.plan(parts, context, narrow: narrow).size
            }
            // Each part stands where the header has room for it at once.
            .layoutBodies(.none)
            .mirrorsRightToLeft(true)
        }
        .clipsContent(true)
        .samples(\.layoutFrame[in: .global]) { geometry.headers[panel.id] = $0 }
        .dragValue(.panel(panel.id), in: carry)
    }

    private func slot(_ part: HeaderPart) -> some View {
        let visible = displayed.contains(part)
        let holder = ZStack { content(part) }.clipsContent(true)
            .isEnabled(visible).ignoresInput(!visible)
        let view = visible ? holder : holder.accessibilityPresence(.hiddenWithContents)
        return view.samples(\.layoutFrame) { frame in
            let placed = frame.width > 0 && frame.height > 0
            if placed && !displayed.contains(part) { displayed.insert(part) }
            else if !placed && displayed.contains(part) { displayed.remove(part) }
        }
    }

    private func content(_ part: HeaderPart) -> AnyView {
        switch part {
        case .panels: return AnyView(panelPicker)
        case .tabs:
            if panel.tabs.isEmpty { return AnyView(Text(session.title(panel.region))) }
            return AnyView(strip())
        case .picker:
            if let selected = panel.selected { return AnyView(tabPicker.dragValue(.opening(selected), in: carry)) }
            return AnyView(Text(session.title(panel.region)))
        case .toolbar: return AnyView(tools)
        case .menu:
            return AnyView(tools.menu(
                listingTabs: displayed.isDisjoint(with: [.tabs, .picker]), statesKeys: !displayed.contains(.toolbar))
                .accessibilityIdentifier("studio.menu.\(panel.id)"))
        }
    }

    private static func plan(_ parts: [HeaderPart], _ context: some LayoutContext<HeaderPart>, narrow: Bool)
        -> (size: Size, placements: [Placement]) {
        let (views, width) = (context.subviews, context.proposal.width)
        let sizes = Dictionary(uniqueKeysWithValues: views.map { ($0.id, $0.sizeThatFits()) })
        let widths = sizes.mapValues(\.width)
        var room = HeaderRoom(measured: widths)
        let available = width ?? room.preferredWidth(narrow: narrow)
        room.available = available
        let form = room.form(narrow: narrow)
        let shown = form.parts(narrow: narrow)
        let height = max(28, sizes.values.map(\.height).max() ?? 0)
        let menu = min(available, widths[.menu, default: 0])
        let right = available - menu
        var left = 0.0
        var rects: [HeaderPart: Rect] = [.menu: Rect(x: right, y: 0, width: menu, height: height)]
        for part in shown where part != .menu && part != .toolbar {
            let itemWidth = min(max(0, right - left), widths[part, default: 0])
            rects[part] = Rect(x: left, y: 0, width: itemWidth, height: height)
            left += itemWidth
        }
        if shown.contains(.toolbar) {
            rects[.toolbar] = Rect(x: left, y: 0, width: max(0, right - left), height: height)
        }
        return (Size(width: available, height: height), parts.map {
            if let rect = rects[$0] { return Placement(rect) }
            return .measureOnly
        })
    }

    private func strip() -> some View {
        HStack {
            ForEach(panel.tabs, id: \.number) { tab in
                let item = session.layout.openings[tab]!
                let selected = panel.selected == tab
                let named = session.tabButton(item) { session.edit { $0.select(tab) } }
                    .textColor(selected ? .accent : .text)
                let index = (panel.tabs.firstIndex(of: tab) ?? 0) + 1
                let polish = session.localization.resolvedLanguage == .polish
                let position = polish ? "\(index) z \(panel.tabs.count)" : "\(index) of \(panel.tabs.count)"
                let selection = selected ? (polish ? ", wybrano" : ", selected") : ""
                return AnyView(named
                    .accessibilityLabel(session.title(item) + ", " + position + selection)
                    .accessibilityIdentifier("studio.tab.\(tab.number)")
                    .dragValue(.opening(tab), in: carry)
                    .samples(\.layoutFrame[in: .global]) { geometry.tabs[tab] = $0 })
            }
        }
        .spacing(Self.tabSpacing)
    }

    static let tabSpacing = 2.0

    private var tabPicker: Menu {
        let selected = panel.selected.flatMap { session.layout.openings[$0] }
        return Menu {
            panel.tabs.map { id in
                Button(session.title(session.layout.openings[id]!)) { session.edit { $0.select(id) } }
            }
        } label: {
            if case .tool(let tool) = selected {
                Label(session.title(.tool(tool)), icon: tool.icon)
            } else {
                Label(selected.map(session.title) ?? session.title(panel.region), icon: nil)
            }
        }
        .background(.transparent)
        .lineWidth(0)
    }
    private var panelPicker: Menu {
        Menu {
            session.layout.current.groups.map { group in
                Button(session.name(group)) { session.edit { $0.activate(group.id) } }
            }
        } label: {
            Label(session.word(.panels), icon: .menu)
        }
        .shows(.iconOnly).background(.transparent).lineWidth(0)
    }
}


extension DeskSession {
    func tabButton(_ item: DeskItem, action: @escaping @MainActor () -> Void) -> Button {
        let icon: ImageSource? = if case .tool(let tool) = item { tool.icon } else { nil }
        return Button(action: action) { Label(title(item), icon: icon) }.background(.transparent).lineWidth(0)
    }
}
