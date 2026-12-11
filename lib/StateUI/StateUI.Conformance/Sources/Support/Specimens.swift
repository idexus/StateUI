// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One element of each kind the library declares, as small as it can be and standing where an application puts
/// one: a control in a stack, a span in a text's words, a menu's item in a view's menu, a toolbar's on its page's
/// bar, an arrangement as the page. What a tier's cases dress, so a case written once
/// covers its member on every element wearing the tier.
/// Design: docs/design/host/conformance.md#a-tiers-cases
@MainActor
@_spi(Host) public enum Specimens {
    /// How much larger than a case's own sizes a specimen of `element` stands where the case hands it input - a
    /// press, a pan, the pointer: a workspace's own controls, its tabs and its `…`, cover a small one, and take the
    /// press there as a platform's button takes one from its holder. One four times larger has a surface of its own,
    /// its content's, where a user's press on a workspace lands.
    public static func inputScale(_ element: String) -> Double {
        element == "SplitWorkspace" ? 4 : 1
    }

    /// Where a case pressing `point` of its own room presses a specimen of `element` standing larger for input: the
    /// same point, or scaled and below the band its own controls take at its top - a workspace's header, at most 64
    /// points on every platform - on its own surface.
    public static func inputPoint(_ element: String, _ point: Point) -> Point {
        let scale = inputScale(element)
        return scale == 1 ? point : Point(x: point.x * scale, y: point.y * scale + 64)
    }

    /// The control a specimen stands for, by its node type's name, dressed; nil for an element that stands
    /// nowhere in a stack.
    public static func make(_ element: String, _ dressing: Dressing) -> (any View)? {
        switch element {
        case "Spinner": return dressing.dress(Spinner(true))
        case "Button": return dressing.dress(Button())
        case "Canvas": return dressing.dress(Bare(contract: CanvasContract.self))
        case "Capsule": return dressing.dress(Capsule())
        case ToggleContract.name: return dressing.dress(Bare(contract: ToggleContract.self))
        case "ColorPicker": return dressing.dress(ColorPicker(Color(hex: 0x4682B4)))
        case "DatePicker": return dressing.dress(Bare(contract: DatePickerContract.self))
        case "Separator": return dressing.dress(Separator())
        case "Ellipse": return dressing.dress(Ellipse())
        case "Grid": return dressing.dress(Grid())
        case "Image": return dressing.dress(Bare(contract: ImageContract.self))
        case "ItemsView": return dressing.dress(ItemsView(0..<20) { Text("Item \($0)") }.width(240).height(160))
        case "MotionLayout":
            return dressing.dress(AnyView(MotionLayout([Int](), parameters: State(wrappedValue: 0.0).projectedValue) { _ in Spacer() } placements: { _, _ in [] }))
        case "Text": return dressing.dress(Text())
        case "Toolbar": return dressing.dress(Toolbar { Button("Item") {} })
        case "Line": return dressing.dress(Bare(contract: LineContract.self))
        case "Map": return dressing.dress(Map())
        case "Path": return dressing.dress(Bare(contract: PathContract.self))
        case "Picker": return dressing.dress(Picker(["One"], selection: State(wrappedValue: "One").projectedValue))
        case "Polygon": return dressing.dress(Bare(contract: PolygonContract.self))
        case "Polyline": return dressing.dress(Bare(contract: PolylineContract.self))
        case "ProgressBar": return dressing.dress(Bare(contract: ProgressBarContract.self))
        case "Rectangle": return dressing.dress(Rectangle())
        case "Surface": return dressing.dress(Surface())
        case "ScrollView": return dressing.dress(ScrollView())
        case "SearchField": return dressing.dress(Bare(contract: SearchFieldContract.self))
        case "Slider": return dressing.dress(Bare(contract: SliderContract.self))
        case "Spacer": return dressing.dress(Spacer())
        case "Stepper": return dressing.dress(Bare(contract: StepperContract.self))
        case "TextEditor": return dressing.dress(Bare(contract: TextEditorContract.self))
        case "TextField": return dressing.dress(Bare(contract: TextFieldContract.self))
        case "TimePicker": return dressing.dress(Bare(contract: TimePickerContract.self))
        case "SplitView": return dressing.dress(SplitView(.horizontal))
        case "SplitWorkspace":
            let layout = State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one])))
            return dressing.dress(AnyView(SplitWorkspace(layout.projectedValue) { tab in SplitTab(tab.item.rawValue) { Text("One") } }))
        case "Stack": return dressing.dress(VStack())
        case "WebView": return dressing.dress(Bare(contract: WebViewContract.self))
        case "ZStack": return dressing.dress(ZStack())
        default:
            if let form = ButtonKind.allCases.first(where: { Self.name(ButtonContract.kind, $0) == element }) {
                // A link's form stands as a link does - holding an address, the page's own `<a>` on the Web.
                let button = Button().setValue(ButtonContract.kind, form)
                return dressing.dress(form == .link ? button.setValue(ButtonContract.address, "https://www.swift.org") : button)
            }
            let form = ToggleKind.allCases.first { Self.name(ToggleContract.kind, $0) == element }
            return form.map { dressing.dress(Bare(contract: ToggleContract.self).setValue(ToggleContract.kind, $0)) }
        }
    }

    /// The specimens an element stands as, one a form, where its kind makes another control: each case of a tier it
    /// wears runs on each. The automatic form is one of the others on every host.
    /// Design: docs/design/contracts/dictionary.md#a-form-never-having-a-member
    static let forms: [String: [String]] = [
        ToggleContract.name: ToggleForm.allCases.map { name(ToggleContract.kind, $0.kind) },
        ButtonContract.name: ButtonKind.allCases.map { name(ButtonContract.kind, $0) },
    ]

    /// The name of a specimen of the element `kind` belongs to, made in `form`: `Toggle(switch)`.
    nonisolated static func name<Element: ElementContract, Form>(_ kind: ElementProperty<Element, Form>, _ form: Form) -> String {
        "\(Element.name)(\(form))"
    }

    /// The element a specimen's name names, its form cut off: `Toggle` of `Toggle(switch)`.
    nonisolated public static func element(of specimen: String) -> String {
        specimen.firstIndex(of: "(").map { String(specimen[..<$0]) } ?? specimen
    }

    /// The form a specimen's name names - `switch` of `Toggle(switch)` - nil for a specimen of every form.
    nonisolated public static func form(of specimen: String) -> String? {
        guard let open = specimen.firstIndex(of: "("), specimen.hasSuffix(")") else { return nil }
        return String(specimen[specimen.index(after: open)..<specimen.index(before: specimen.endIndex)])
    }

    /// `element`'s control wearing `worn`, found by `id` - or words naming the element that stands in no stack, which
    /// the case finding it by its id then fails on.
    public static func view(_ element: String, _ worn: [any Worn] = [], id: String = "specimen") -> AnyView {
        // Chosen by name, so held as `any View` and handed on as its node.
        let view: any View = make(element, Dressing(worn, id: id)) ?? Text("no specimen of \(element)")
        return AnyView(view)
    }

    /// The layout `layout` - a stack, a grid, a ZStack or a scroll view - holding `child`, wearing `worn`, found by
    /// the id "specimen"; words naming the layout for any other element, which the case finding it then fails on.
    public static func holding(_ layout: String, _ child: some View, _ worn: [any Worn] = []) -> AnyView {
        let dressing = Dressing(worn)
        let view: any View = switch layout {
        case "Grid": dressing.dress(Grid { child })
        case "ScrollView": dressing.dress(ScrollView { child })
        case "SplitView": dressing.dress(SplitView(.horizontal) { child })
        case "SplitWorkspace":
            dressing.dress(AnyView(SplitWorkspace(State(wrappedValue: SplitLayout<WorkspaceSpecimen>(.group([.one]))).projectedValue) { _ in
                SplitTab("One") { child }
            }))
        case "Stack": dressing.dress(VStack { child })
        case "ZStack": dressing.dress(ZStack { child })
        case "MotionLayout": dressing.dress(AnyView(Specimens.motionLayout(holding: child)))
        default: Text("no layout \(layout) holding a child")
        }
        return AnyView(view)
    }

    /// A motion layout holding `child` across its whole room, as a ZStack holds a child naming no area.
    public static func motionLayout(holding child: some View) -> some View {
        MotionLayout([0], parameters: State(wrappedValue: 0.0).projectedValue) { _ in child } placements: { context, _ in [Placement(context.bounds)] }
    }

    /// A page holding `element`'s specimen wearing `worn` where an application puts one, `beside` it on the page. A
    /// session finds it by the id "specimen", or - a span, an arrangement - as the one element of its kind
    /// (`CaseHarness.specimen(_:)`).
    public static func page(_ element: String, _ worn: [any Worn] = [], beside: [any View] = []) -> AnyView {
        // Chosen by name, so held as `any View` and handed on as its node.
        AnyView(chosen(element, worn, beside: beside))
    }

    /// The page `page(_:_:beside:)` shows, chosen by name.
    private static func chosen(_ element: String, _ worn: [any Worn], beside: [any View]) -> any View {
        let dressing = Dressing(worn)
        let others: [any View] = beside
        switch element {
        case "TextSpan":
            return VStack { Beside([Text { dressing.wear(TextSpan("Some words")) }] + others) }
        case "MenuItem":
            return VStack {
                Beside([Text("Row").contextMenu { dressing.wear(MenuItem("Copy")).id(dressing.id) }.id("row")] + others)
            }
        case "Menu":
            return VStack {
                Beside([
                    Text("Row").contextMenu { dressing.wear(Menu("Copy") { Button("Inner") }).id(dressing.id) }.id("row"),
                ] + others)
            }
        case "MenuHeading":
            return VStack {
                Beside([
                    Text("Row").contextMenu {
                        Button("Copy") {}
                        dressing.wear(Text("Size")).id(dressing.id)
                        Button("Fit") {}
                    }.id("row"),
                ] + others)
            }
        case "MenuPicker":
            return VStack {
                Beside([
                    Text("Row").contextMenu {
                        dressing.wear(Picker(["S", "M"], selection: State(wrappedValue: "S").projectedValue))
                            .id(dressing.id)
                    }.id("row"),
                ] + others)
            }
        case "MenuToggle":
            return VStack {
                Beside([
                    Text("Row").contextMenu { dressing.wear(MenuToggle("Ruler", isOn: false)).id(dressing.id) }.id("row"),
                ] + others)
            }
        case "ToolbarToggle":
            return NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                DeclaringPage(beside: others, key: "\(worn)", toggles: {
                    [dressing.wear(ToolbarToggle("Ruler", isOn: false)).id(dressing.id)]
                })
            } destination: { _ in Text("Pushed") }
        case "ToolbarButton":
            return NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                DeclaringPage(beside: others, key: "\(worn)") { [dressing.wear(ToolbarButton("Save")).id(dressing.id)] }
            } destination: { _ in Text("Pushed") }
        case "ToolbarLabel":
            return NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                DeclaringPage(beside: others, key: "\(worn)", labels: {
                    [dressing.wear(ToolbarLabel(Text("Saved"))).id(dressing.id)]
                })
            } destination: { _ in Text("Pushed") }
        case "ToolbarSearchField":
            return NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                DeclaringPage(beside: others, key: "\(worn)", search: {
                    dressing.wear(SearchField(State(wrappedValue: "").projectedValue)).id(dressing.id)
                })
            } destination: { _ in Text("Pushed") }
        case "ToolbarGroup":
            return NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                DeclaringPage(beside: others, key: "\(worn)", groups: {
                    [dressing.wear(ToolbarGroup { ToolbarButton("Add"); ToolbarButton("Edit") }).id(dressing.id)]
                })
            } destination: { _ in Text("Pushed") }
        case "NavigationStack":
            return dressing.wear(NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack { Beside([Text("Root")] + others) }
            } destination: { _ in Text("Pushed") })
        case "SidebarView":
            return dressing.wear(SidebarView {
                Text("Sidebar")
            } detail: { VStack { Beside([Text("Detail")] + others) } }
            .showsSidebar(State(wrappedValue: true).projectedValue))
        case "TabView":
            return dressing.wear(TabView([0, 1]) { tab in VStack { Beside([Text("Tab \(tab)")] + (tab == 0 ? others : [])) } })
        default:
            return VStack { Beside([view(element, worn)] + others) }
        }
    }

    /// Every element wearing `tier`, in the library's order - an element whose kind makes another control once a
    /// form, `Toggle(switch)`.
    public static func wearing(_ tier: any Contract.Type) -> [String] {
        LibraryContracts.elements
            .filter { element in element.worn.contains { ObjectIdentifier($0) == ObjectIdentifier(tier) } }
            .flatMap { forms[$0.nodeType.name] ?? [$0.nodeType.name] }
    }
}

/// A page that writes its window's session - a title, a size - as it is made and again whenever what it writes
/// changes, over words and what stands beside them.
public struct WindowSessionPage: View {
    /// What stands beside its words.
    let beside: [any View]

    /// What it writes, said as words: a change in them writes the session again.
    let key: String

    /// What it writes.
    let write: @MainActor (WindowSession) -> Void

    @Environment(\.window) private var window

    /// A page writing its window's session as `write` says - again whenever `key` changes - `beside` its words.
    public init(beside: [any View] = [], key: String = "", _ write: @escaping @MainActor (WindowSession) -> Void) {
        self.beside = beside
        self.key = key
        self.write = write
    }

    public var body: some View {
        let (write, window) = (self.write, self.window)
        return VStack { Beside([Text("Page")] + beside) }
            .onCreated { write(window) }
            .onChanged(key) { write(window) }
    }
}

/// A page declaring items, settings, groups and words for its bar - each item standing where its own placement says
/// - and a title view, over words and what stands beside them; built again whenever `key` changes or a state it reads
/// is written.
public struct DeclaringPage: View {
    /// What stands beside its words.
    let beside: [any View]

    /// What it declares, said as words: a change in them builds it again.
    let key: String

    /// The view it declares in its title's place; nil for none.
    let title: (any View)?

    /// Its items, each standing where its own placement says.
    let items: @MainActor () -> [ToolbarButton]

    /// Its settings, after its items.
    let toggles: @MainActor () -> [ToolbarToggle]

    /// Its groups, after its settings.
    let groups: @MainActor () -> [ToolbarGroup]

    /// Its words, after its groups.
    let labels: @MainActor () -> [ToolbarLabel]

    /// Its search, after its words; nil for none.
    let search: (@MainActor () -> SearchField)?

    /// A page declaring `items`, `toggles`, `groups`, `labels`, `search` and `title`, `beside` its words.
    public init(
        beside: [any View] = [], key: String = "", title: (any View)? = nil,
        _ items: @escaping @MainActor () -> [ToolbarButton] = { [] },
        toggles: @escaping @MainActor () -> [ToolbarToggle] = { [] },
        groups: @escaping @MainActor () -> [ToolbarGroup] = { [] },
        labels: @escaping @MainActor () -> [ToolbarLabel] = { [] },
        search: (@MainActor () -> SearchField)? = nil
    ) {
        self.beside = beside
        self.key = key
        self.title = title
        self.toggles = toggles
        self.items = items
        self.groups = groups
        self.labels = labels
        self.search = search
    }

    public var body: some View {
        let (items, toggles, groups, labels, search) = (self.items, self.toggles, self.groups, self.labels, self.search)
        let words = VStack { Beside([Text("Page")] + beside) }
        let declared = words.toolbar {
            items()
            toggles()
            groups()
            labels()
            if let search { search() }
        }
        guard let title else { return declared }
        return declared.titleView { AnyView(title) }
    }
}

/// Views written as a list, beside the one a case dresses: what a page places in order, matched by their places.
@MainActor
struct Beside: Views {
    let nodes: [Node]

    init(_ views: [any View]) {
        nodes = views.map(\.node)
    }
}

/// A control of a contract holding nothing yet: what a case writes the control's purpose value onto, as it writes
/// every other member.
struct Bare: ElementView {
    var node: Node

    init<Declaration: ElementContract>(contract: Declaration.Type) {
        node = Node(contract: contract)
    }
}
