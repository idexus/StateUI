// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

/// The roads the public API closes, each beside the one it offers.
///
/// A member is reached through its contract, never by a token and a list of
/// values; a view stands where a view stands, never among a text's runs or a
/// map's markers; a scene is made of windows, and an application of scenes; a
/// modifier is offered only where it can be honored. Each closed road is written here
/// the way an application would write it, and must NOT compile against the
/// library's public module; the open road beside it must. The pair is what makes
/// the refusal mean something: the two listings differ in that one spelling, so
/// a failure is the spelling's and never a typo's.
///
/// Compiled as an application compiles - a plain `import StateUI`, and Observation - with the
/// compiler and the module the handbook's examples are checked against; a
/// road a host takes, as its registrations do, with `@_spi(Host)`.
@MainActor
final class ContractRoadsTests: XCTestCase {
    /// A road the API closes, and the road it offers to the same place. A road the language lets the library
    /// only warn of is `warned`: both listings are compiled with warnings as errors.
    private struct Road {
        let name: String
        let closed: String
        let open: String
        var host = false
        var warned = false
    }

    /// An application's own control, acts and event - what every listing leans
    /// on, declared the way an application declares them.
    private static let declarations = """
        enum BeaconContract: ElementContract {
            static let nodeType: NodeType = "Maps.Beacon"
            static let tiers: [any Tier.Type] = [ViewContract.self]

            static let title = ElementProperty<Self, String>("title")
            static let level = ElementProperty<Self, Double>("level")
            static let isLit = ElementProperty<Self, Bool>("isLit")
            static let glow = ElementProperty<Self, Double>("glow")
            static let tapped = ElementEvent<Self, Int>("tapped")

            static let members: [any ContractMember] = [title, level, isLit, glow, tapped]
        }

        struct Beacon: ElementView {
            var node = Node(contract: BeaconContract.self)
        }

        extension SampleKeys where Target == Beacon {
            var glow: SampleKey<Double> { SampleKey(BeaconContract.glow) }
        }

        enum NotesContract: ApplicationTier {
            static let name = "Notes"

            static let export = ElementAct<Self, String, String>("export")
            static let log = ElementAct<Self, String, Void>("log")
            static let changed = ElementEvent<Self, Bool>("changed")

            static let members: [any ContractMember] = [export, log, changed]
        }

        @Observable final class ObservedProfile {
            var name = ""
            let serial = ""
        }

        final class Profile {
            @State var name = ""
        }

        extension NoLayoutParameters {
            var reach: Double { get { 0 } set {} }
        }
        """

    /// Each road the API closes, beside the one it offers.
    private static let roads = [
        Road(
            name: "a property set by its token",
            closed: #"_ = Text("Hi").setValue(PropertyKey("fontSize"), .number(20))"#,
            open: #"_ = Text("Hi").setValue(FontElementContract.fontSize, 20)"#),
        Road(
            name: "a property driven from a state by its token",
            closed: """
                @State var level = 0.5
                _ = Beacon().setValue(PropertyKey("level"), on: $level, as: .animated)
                """,
            open: """
                @State var level = 0.5
                _ = Beacon().setValue(BeaconContract.level, on: $level, as: .animated)
                """),
        Road(
            name: "words from a state animated",
            closed: """
                @State var title = "Harbour"
                _ = Beacon().setValue(BeaconContract.title, on: $title, as: .animated)
                """,
            open: """
                @State var title = "Harbour"
                _ = Beacon().setValue(BeaconContract.title, on: $title, as: .oneWay)
                """),
        Road(
            name: "a flag from a state animated",
            closed: """
                @State var lit = false
                _ = Beacon().setValue(BeaconContract.isLit, on: $lit, as: .animated)
                """,
            open: """
                @State var lit = false
                _ = Beacon().setValue(BeaconContract.isLit, on: $lit, as: .twoWay)
                """),
        Road(
            name: "words from a state fed by the host",
            closed: """
                @State var title = "Harbour"
                _ = Beacon().setValue(BeaconContract.title, on: $title, as: .feed)
                """,
            open: """
                @State var title = "Harbour"
                _ = Beacon().setValue(BeaconContract.title, on: $title, as: .twoWay)
                """),
        Road(
            name: "an event heard by its token",
            closed: #"_ = Beacon().onEvent(EventKey("tapped")) { payload in _ = payload }"#,
            open: "_ = Beacon().onEvent(BeaconContract.tapped) { index in _ = index }"),
        Road(
            name: "an act called by its token",
            closed: #"_ = try await Environment(\.application).wrappedValue.call(ActKey("Notes.export"), [.string("draft")])"#,
            open: #"_ = try await Environment(\.application).wrappedValue.call(NotesContract.export, "draft")"#),
        Road(
            name: "an act sent by its token",
            closed: #"Environment(\.application).wrappedValue.tell(ActKey("Notes.log"), [.string("opened")])"#,
            open: #"Environment(\.application).wrappedValue.tell(NotesContract.log, "opened")"#),
        Road(
            name: "an application's event heard by its token",
            closed: #"_ = HostEvents.on(EventKey("Notes.changed")) { payload in _ = payload }"#,
            open: "_ = HostEvents.on(NotesContract.changed) { online in _ = online }"),
        Road(
            name: "where a handle's control stands taken to act by hand",
            closed: "_ = Control<TextField>().address",
            open: "try await Control<TextField>().call(FocusElementContract.unfocus)"),
        Road(
            name: "a conversion's way back answering another type than its source's",
            closed: #"let volume = State(wrappedValue: 0.2); _ = volume.projectedValue.convert({ $0 * 100 }, back: { String($0) })"#,
            open: "let volume = State(wrappedValue: 0.2); _ = volume.projectedValue.convert({ $0 * 100 }, back: { $0 / 100 })"),
        Road(
            name: "a property of an observable model nothing may write handed to a control",
            closed: """
                @State var held = ObservedProfile()
                _ = TextField($held.serial)
                """,
            open: """
                @State var held = ObservedProfile()
                _ = TextField($held.name)
                """,
            warned: true),
        Road(
            name: "a fact of the host's written by the application",
            closed: "Device().battery.chargeLevel = 1",
            open: "_ = Device(battery: Battery(chargeLevel: 1)).battery.chargeLevel"),
        Road(
            name: "a provided object replaced from below",
            closed: "Environment<ApplicationSession>().wrappedValue = ApplicationSession()",
            open: "_ = Environment<ApplicationSession>().wrappedValue.$motionLaw"),
        Road(
            name: "a provided object's property lent through the environment",
            closed: "_ = Environment<ApplicationSession>().projectedValue",
            open: "let motion: Binding<MotionLaw> = Environment<ApplicationSession>().wrappedValue.$motionLaw; _ = motion"),
        Road(
            name: "a style asked for by a name as words",
            closed: #"_ = Text("x").style("Headline")"#,
            open: #"_ = Text("x").style(StyleKey<Text>("Headline"))"#),
        Road(
            name: "a style key of another control",
            closed: #"_ = Text("x").style(StyleKey<Button>("Cta"))"#,
            open: #"_ = Button("x") {}.style(StyleKey<Button>("Cta"))"#),
        Road(
            name: "a node of a type named by hand",
            closed: #"_ = Node(type: "Maps.Beacon")"#,
            open: "_ = Node(contract: BeaconContract.self)"),
        Road(
            name: "a property written into a node by its token",
            closed: """
                var node = Node(contract: BeaconContract.self)
                node.properties[PropertyKey("title")] = .string("Harbour")
                _ = node
                """,
            open: #"_ = Beacon().setValue(BeaconContract.title, "Harbour")"#),
        Road(
            name: "a node's type written over",
            closed: """
                var node = Node(contract: BeaconContract.self)
                node.type = "Maps.Marker"
                _ = node
                """,
            open: "_ = Node(contract: BeaconContract.self).type"),
        Road(
            name: "a handler put into a node by its token",
            closed: """
                var node = Node(contract: BeaconContract.self)
                node.events[EventKey("tapped")] = {}
                _ = node
                """,
            open: "_ = Beacon().onEvent(BeaconContract.tapped) { _ in }"),
        Road(
            name: "a control state by a name of the author's own",
            closed: #"_ = Button("Save") {}.controlState(ControlState("Hovered")) { $0.opacity(0.5) }"#,
            open: #"_ = Button("Save") {}.controlState(.hovered) { $0.opacity(0.5) }"#),
        Road(
            name: "a dragging state on what the hand takes by no drag",
            closed: #"_ = ToolbarGroup { Button("Save") {} }.controlState(.dragging) { $0.background(.red) }"#,
            open: #"_ = Rectangle().interaction(.drag(.all)).controlState(.dragging) { $0.scale(1.1) }"#, host: true),
        Road(
            name: "an action given a place on a bar standing in a stack",
            closed: #"_ = VStack { Button("Save") {}.placement(at: .end) }"#,
            open: #"_ = VStack { Text("Notes") }.toolbar { Button("Save") {}.placement(at: .end) }"#),
        Road(
            name: "a bar's action written as the element a host is handed",
            closed: #"_ = Text("Notes").toolbar { ToolbarButton("Save") }"#,
            open: #"_ = Text("Notes").toolbar { Button("Save") {} }"#),
        Road(
            name: "a field standing on a bar as its action",
            closed: #"_ = Text("Notes").toolbar { TextField("Find") }"#,
            open: #"_ = Text("Notes").toolbar { Button("Find") {} }"#),
        Road(
            name: "a bar's search standing in a group of the bar's items",
            closed: #"_ = Text("Notes").toolbar { ToolbarGroup { SearchField("Find") } }"#,
            open: #"_ = Text("Notes").toolbar { SearchField("Find") }"#),
        Road(
            name: "words given a place on a bar standing in a stack",
            closed: #"_ = VStack { Text("Ready").placement(at: .start) }"#,
            open: #"_ = VStack { Text("Notes") }.toolbar { Text("Ready").placement(at: .start) }"#),
        Road(
            name: "a menu's command written as the element a host is handed",
            closed: #"_ = Text("Row").contextMenu { MenuItem("Copy") }"#,
            open: #"_ = Text("Row").contextMenu { Button("Copy") {} }"#),
        Road(
            name: "a setting given a place on a bar standing in a stack",
            closed: #"_ = VStack { Toggle("Ruler", isOn: true).placement(at: .end) }"#,
            open: #"_ = VStack { Text("Notes") }.toolbar { Toggle("Ruler", isOn: true).placement(at: .end) }"#),
        Road(
            name: "a menu's button given an action of its own",
            closed: #"_ = Menu("Sort") { Button("By name") {} }.onClicked {}"#,
            open: #"_ = Button("Sort") {}.menu { Button("By name") {} }"#),
        Road(
            name: "a placed button standing in a view",
            closed: #"_ = AnyView(Button("Save") {}.placement(at: .end))"#,
            open: #"_ = AnyView(Button("Save") {})"#),
        Road(
            name: "a placed button standing in a menu",
            closed: #"_ = Text("Row").contextMenu { Button("Copy") {}.placement(at: .end) }"#,
            open: #"_ = Text("Row").contextMenu { Button("Copy") {} }"#),
        Road(
            name: "a style written for a placed button",
            closed: #"_ = Style<Placed<Button>>()"#,
            open: #"_ = Style<Button>(.toolbarButton)"#),
        Road(
            name: "a style written for the kind a bar makes of a setting",
            closed: #"_ = Style<ToolbarToggle>()"#,
            open: #"_ = Style<Toggle>(.toolbarToggle(.bottom))"#),
        Road(
            name: "a style written for the kind a bar makes of an action",
            closed: #"_ = Style<ToolbarButton>()"#,
            open: #"_ = Style<Button>(.toolbarButton(.bottom))"#),

        Road(
            name: "a placed button given a second action after its place",
            closed: #"_ = Text("Notes").toolbar { Button("Save") {}.placement(at: .end).onClicked {} }"#,
            open: #"_ = Text("Notes").toolbar { Button("Save") {}.placement(at: .end) }"#),
        Road(
            name: "a placed menu given a menu of its own after its place",
            closed: #"_ = Text("Notes").toolbar { Menu("Sort") { Button("A") {} }.placement(at: .end).menu { Button("B") {} } }"#,
            open: #"_ = Text("Notes").toolbar { Menu("Sort") { Button("A") {}; Button("B") {} }.placement(at: .end) }"#),
        Road(
            name: "a placed menu given a role after its place",
            closed: #"_ = Text("Notes").toolbar { Menu("Sort") { Button("A") {} }.placement(at: .end).role(.destructive) }"#,
            open: #"_ = Text("Notes").toolbar { Menu("Sort") { Button("A") {}.role(.destructive) }.placement(at: .end) }"#),
        Road(
            name: "a placed menu given an action after its place",
            closed: #"_ = Text("Notes").toolbar { Menu("Sort") { Button("A") {} }.placement(at: .end).onClicked {} }"#,
            open: #"_ = Text("Notes").toolbar { Button("Sort") {}.menu { Button("A") {} }.placement(at: .end) }"#),
        Road(
            name: "the inspector's button made by a factory",
            closed: """
                @Environment(\\.window) var window
                _ = Text("Notes").toolbar { ToolbarButton.debugInspector(window) }
                """,
            open: """
                @Environment(\\.window) var window
                _ = Text("Notes").toolbar { Button("Inspector") { window.toggleDebugInspector() } }
                """),
        Road(
            name: "the inspector's button as a view of the library's",
            closed: #"_ = VStack { DebugInspectorButton() }"#,
            open: """
                @Environment(\\.window) var window
                _ = VStack { Button("ⓘ") { window.toggleDebugInspector() } }
                """),
        Road(
            name: "a button whose click only opens its menu written as a button",
            closed: #"_ = Button("Sort") {}.menu { Button("By name") {} }.setValue(ButtonMenuElementContract.menuOpening, .click)"#,
            open: #"_ = Menu("Sort") { Button("By name") {} }"#),
        Road(
            name: "a button's action written beside its initializer",
            closed: #"_ = Button("Save") {}.onClicked {}"#,
            open: #"_ = Button("Save") {}"#),
        Road(
            name: "a button's awaited action written beside its initializer under a policy",
            closed: #"_ = Button("Save") {}.onClicked(policy: .ignoreWhileRunning) { try await Task.sleep(for: .seconds(1)) }"#,
            open: #"_ = Button("Save", policy: .ignoreWhileRunning) { try await Task.sleep(for: .seconds(1)) }"#),
        Road(
            name: "a button's awaited action written beside its initializer through a gate",
            closed: """
                let saving = Gate(.ignoreWhileRunning)
                _ = Button("Save") {}.onClicked(policy: .through(saving)) { try await Task.sleep(for: .seconds(1)) }
                """,
            open: """
                let saving = Gate(.ignoreWhileRunning)
                _ = Button("Save", policy: .through(saving)) { try await Task.sleep(for: .seconds(1)) }
                """),
        Road(
            name: "a button whose words come from a state with nothing to do",
            closed: """
                @State var title = "Save"
                func save() {}
                _ = Button($title)
                """,
            open: """
                @State var title = "Save"
                func save() {}
                _ = Button($title, action: save)
                """),
        Road(
            name: "a button with nothing to do",
            closed: #"_ = Text("Row").contextMenu { Button("Copy") }"#,
            open: #"_ = Text("Row").contextMenu { Button("Copy") {} }"#),
        Road(
            name: "a button with no words",
            closed: #"_ = Button().icon(.add)"#,
            open: #"_ = Button {} label: { Label("Add", icon: .add) }.shows(.iconOnly)"#),
        Road(
            name: "a menu given a menu of its own",
            closed: #"_ = Menu("Sort") { Button("By name") {} }.menu { Button("By date") {} }"#,
            open: #"_ = Menu("Sort") { Button("By name") {}; Button("By date") {} }"#),
        Road(
            name: "a menu's picture given in its initializer",
            closed: #"_ = Menu("Move", icon: .more) { Button("Up") {} }"#,
            open: #"_ = Menu { Button("Up") {} } label: { Label("Move", icon: .more) }"#),
        Road(
            name: "a menu's picture given by a modifier",
            closed: #"_ = Menu("Move") { Button("Up") {} }.icon(.more)"#,
            open: #"_ = Menu { Button("Up") {} } label: { Label("Move", icon: .more) }"#),
        Road(
            name: "a placed menu's picture given in its initializer",
            closed: #"_ = Text("Notes").toolbar { Menu("Sort", icon: .more) { Button("A") {} }.placement(at: .end) }"#,
            open: #"_ = Text("Notes").toolbar { Menu { Button("A") {} } label: { Label("Sort", icon: .more) }.placement(at: .end) }"#),
        Road(
            name: "a placed menu's picture given by a modifier",
            closed: #"_ = Text("Notes").toolbar { Menu("Sort") { Button("A") {} }.placement(at: .end).icon(.more) }"#,
            open: #"_ = Text("Notes").toolbar { Menu { Button("A") {} } label: { Label("Sort", icon: .more) }.placement(at: .end) }"#),
        Road(
            name: "a menu given a button's role",
            closed: #"_ = Menu("Sort") { Button("By name") {} }.role(.destructive)"#,
            open: #"_ = Menu("Sort") { Button("Delete") {}.role(.destructive) }"#),
        Road(
            name: "a style written for a menu as a control of its own",
            closed: #"_ = Style<Menu>()"#,
            open: #"_ = Style<Button>()"#),
        Road(
            name: "a text's runs given beside its initializer",
            closed: #"_ = Text().spans { TextSpan("let ").textColor(.purple); TextSpan("x") }"#,
            open: #"_ = Text { TextSpan("let ").textColor(.purple); TextSpan("x") }"#),
        Road(
            name: "a text given words and runs at once",
            closed: #"_ = Text("own").spans { TextSpan("runs") }"#,
            open: #"_ = Text("own")"#),
        Road(
            name: "a row of dots given its count beside its initializer",
            closed: #"_ = PositionDots(count: 3, position: 1).position(2)"#,
            open: #"_ = PositionDots(count: 3, position: 1).dotSize(8)"#),
        Road(
            name: "a row of marks given a count beside the items it counts",
            closed: #"_ = PositionDots(["a", "b"], position: 1) { _ in Text("a") }.count(3)"#,
            open: #"_ = PositionDots(["a", "b"], position: 1) { _ in Text("a") }"#),
        Road(
            name: "a marker's words given beside its initializer",
            closed: #"_ = MapMarker(at: MapLocation(latitude: 52, longitude: 21)).title("Castle")"#,
            open: #"_ = MapMarker("Castle", at: MapLocation(latitude: 52, longitude: 21)).subtitle("Plac Zamkowy")"#),
        Road(
            name: "words given their picture by a modifier",
            closed: #"_ = Text("Notes").toolbar { Text("Saved").icon("saved.png") }"#,
            open: #"_ = Text("Notes").toolbar { Label("Saved", icon: "saved.png") }"#),
        Road(
            name: "a bar's words given their picture after their place",
            closed: #"_ = Text("Notes").toolbar { Text("Saved").placement(at: .start).icon("saved.png") }"#,
            open: #"_ = Text("Notes").toolbar { Label("Saved", icon: "saved.png").placement(at: .start) }"#),
        Road(
            name: "a label given a place on a bar among views",
            closed: #"_ = VStack { Label("Saved", icon: "saved.png").placement(at: .start) }"#,
            open: #"_ = VStack { Label("Saved", icon: "saved.png") }"#),
        Road(
            name: "a label among a menu's entries",
            closed: #"_ = Text("Row").contextMenu { Label("Copy", icon: "copy.png") }"#,
            open: #"_ = Text("Row").contextMenu { Button("Copy") {} }"#),
        Road(
            name: "a bar's group made with no items",
            closed: #"_ = ToolbarGroup()"#,
            open: #"_ = ToolbarGroup { Button("Bold") {} }"#),
        Road(
            name: "a group inside a group",
            closed: #"_ = Text("Notes").toolbar { ToolbarGroup { ToolbarGroup { Button("Bold") {} } } }"#,
            open: #"_ = Text("Notes").toolbar { ToolbarGroup { Button("Bold") {} } }"#),
        Road(
            name: "a view scope taken as what a style names",
            closed: "_ = Style<ViewScope<Text>>()",
            open: "_ = Style<Text>()"),
        Road(
            name: "two views written in one view scope",
            closed: #"_ = ViewScope { Text("One"); Text("Two") }"#,
            open: #"_ = ViewScope { if Bool.random() { Text("One") } else { Text("Two") } }"#),
        Road(
            name: "a run of text standing in a stack",
            closed: #"_ = VStack { TextSpan("Hi") }"#,
            open: #"_ = VStack { Text { TextSpan("Hi") } }"#),
        Road(
            name: "a window that may show nothing",
            closed: "struct Lone: Scene { var body: some Scene { WindowGroup { if Bool.random() { Text(\"a\") } } } }",
            open: "struct Lone: Scene { var body: some Scene { WindowGroup { if Bool.random() { Text(\"a\") } else { Text(\"b\") } } } }"),
        Road(
            name: "a view standing among a scene's windows",
            closed: "struct Notes: Scene { var body: some Scene { WindowGroup { Text(\"a\") }; Text(\"b\") } }",
            open: "struct Notes: Scene { var body: some Scene { WindowGroup { Text(\"a\") }; Window(.debugInspector) { Text(\"b\") } } }"),
        Road(
            name: "a scene standing in a scene",
            closed: "struct Tools: Scene { var body: some Scene { Window(.debugInspector) { Text(\"a\") } } }; struct Notes: Scene { var body: some Scene { Tools() } }",
            open: "struct Tools: Scene { var body: some Scene { Window(.debugInspector) { Text(\"a\") } } }; struct Notes: Application { var body: some Scene { Tools() } }"),
        Road(
            name: "a view standing among an application's scenes",
            closed: "struct Notes: Application { var body: some Scene { WindowGroup { Text(\"a\") }; Text(\"b\") } }",
            open: "struct Notes: Application { var body: some Scene { WindowGroup { Text(\"a\") }; Window(.debugInspector) { Text(\"b\") } } }"),
        Road(
            name: "a placed menu has one set of entries",
            closed: #"_ = Menu("Share") { Button("Mail") {} }.placement(at: .overflow).contextMenu { Button("Pin") {} }"#,
            open: #"_ = Menu("Share") { Button("Mail") {}; Button("Pin") {} }.placement(at: .overflow)"#),
        Road(
            name: "two views as a composed view's content",
            closed: "struct Pair: View { var body: some View { Text(\"a\"); Text(\"b\") } }",
            open: "struct Pair: View { var body: some View { VStack { Text(\"a\"); Text(\"b\") } } }"),
        Road(
            name: "a view standing among a text's runs",
            closed: #"_ = Text { Text("Hi") }"#,
            open: #"_ = Text { TextSpan("Hi") }"#),
        Road(
            name: "a view standing among a map's markers",
            closed: #"_ = Map(region: MapRegion(center: MapLocation(latitude: 52, longitude: 21), radiusMeters: 500)).markers { Text("Castle") }"#,
            open: #"_ = Map(region: MapRegion(center: MapLocation(latitude: 52, longitude: 21), radiusMeters: 500)).markers { MapMarker(at: MapLocation(latitude: 52, longitude: 21)) }"#),
        Road(
            name: "a tab selection of another type than the tabs",
            closed: """
                @State var tab = "a"
                _ = TabView([1, 2]) { Text("\\($0)") }.selection($tab)
                """,
            open: """
                @State var tab = 1
                _ = TabView([1, 2]) { Text("\\($0)") }.selection($tab)
                """),
        Road(
            name: "a view standing on the menu bar",
            closed: #"_ = Text("Notes").menuBar { Text("File") }"#,
            open: #"_ = Text("Notes").menuBar { Menu("File") { Button("New") {} } }"#),
        Road(
            name: "a view standing in a menu",
            closed: #"_ = Menu("File") { Rectangle() }"#,
            open: #"_ = Menu("File") { Button("New") {} }"#),
        Road(
            name: "keys taken by a view the user types into nothing",
            closed: #"_ = VStack { TextField("") }.onKeyPressed([.upArrow]) { _ in }"#,
            open: #"_ = TextField("").onKeyPressed([.upArrow]) { _ in }"#),
        Road(
            name: "keys taken by a list rather than a field",
            closed: #"_ = ItemsView([1]) { Text("\($0)") }.onKeyPressed([.upArrow]) { _ in }"#,
            open: #"_ = TextEditor("").onKeyPressed([.upArrow]) { _ in }"#),
        Road(
            name: "the keyboard heard on a view that never takes it",
            closed: """
                @State var focused = false
                _ = Text("Name").isFocused(into: $focused)
                """,
            open: """
                @State var focused = false
                _ = TextField("Name").isFocused(into: $focused)
                """),
        Road(
            name: "a field's handle pinned on another kind of view",
            closed: #"_ = WebView("https://example.com").control(Control<TextField>())"#,
            open: #"_ = TextField("Name").control(Control<TextField>())"#),
        Road(
            name: "the keyboard put through a handle on a view that never takes it",
            closed: "_ = try await Control<Text>().focus()",
            open: "_ = try await Control<TextField>().focus()"),
        Road(
            name: "a web view's act through a map's handle",
            closed: "try await Control<Map>().reload()",
            open: "try await Control<WebView>().reload()"),
        Road(
            name: "a list's item named otherwise than its items are",
            closed: #"try await Control<ItemsView<Int>>().scroll(to: "500")"#,
            open: "try await Control<ItemsView<Int>>().scroll(to: 500)"),
        Road(
            name: "an application's own act through a control's handle",
            closed: #"_ = try await Control<Beacon>().call(NotesContract.export, "draft")"#,
            open: #"_ = try await Environment(\.application).wrappedValue.call(NotesContract.export, "draft")"#),
        Road(
            name: "a fill inside a line",
            closed: "_ = Line(from: Point(x: 0, y: 0), to: Point(x: 40, y: 0)).fill(.red)",
            open: "_ = Polyline([Point(x: 0, y: 0), Point(x: 40, y: 0)]).fill(.red)"),
        Road(
            name: "a corner's join on an ellipse",
            closed: "_ = Ellipse().lineJoin(.round)",
            open: "_ = Rectangle().lineJoin(.round)"),
        Road(
            name: "a line's height on a run of text",
            closed: #"_ = Text { TextSpan("Hi").lineHeight(1.2) }"#,
            open: #"_ = Text { TextSpan("Hi") }.lineHeight(1.2)"#),
        Road(
            name: "a name for automation on a run of text",
            closed: #"_ = Text { TextSpan("Hi").accessibilityIdentifier("greeting") }"#,
            open: #"_ = Text { TextSpan("Hi") }.accessibilityIdentifier("greeting")"#),
        Road(
            name: "a name for automation on a style",
            closed: #"_ = Style<Button>().accessibilityIdentifier("save")"#,
            open: #"_ = Button("Save") {}.accessibilityIdentifier("save")"#),
        Road(
            name: "a drop of files that does not say files",
            closed: #"_ = Text("x").onDropped { (files: [ChosenFile]) in }"#,
            open: #"_ = Text("x").onDropped(files: []) { files in }"#),
        Road(
            name: "a state handed to a style",
            closed: #"_ = Style<Button>().tooltip(State(wrappedValue: "Saves").projectedValue)"#,
            open: #"_ = Button("Save") {}.tooltip(State(wrappedValue: "Saves").projectedValue)"#),
        Road(
            name: "a layout body by a shortcut",
            closed: #"_ = Text("a").followsLayout(response: .milliseconds(420))"#,
            open: #"_ = Text("a").layoutBody(.followsLayout(response: .milliseconds(420)))"#),
        Road(
            name: "a color written as a brush",
            closed: #"_ = Rectangle().fill(.solidColor(.red))"#,
            open: #"_ = Rectangle().fill(.red)"#),
        Road(
            name: "an engine said by a motion",
            closed: #"_ = Rectangle().opacity(0.5).motionLaw(.custom)"#,
            open: #"_ = Rectangle().engine(animating: State(wrappedValue: 0.0).projectedValue) { _, m in m.finish(); return .wait }"#),
        Road(
            name: "a purpose value given by a modifier",
            closed: #"_ = Toggle(State(wrappedValue: false).projectedValue).isOn(true)"#,
            open: #"_ = Toggle(State(wrappedValue: false).projectedValue)"#),
        Road(
            name: "a control made with no purpose value",
            closed: #"_ = Slider()"#,
            open: #"_ = Slider(0.5)"#),
        Road(
            name: "a control's value given by a style",
            closed: #"_ = Style<Slider>().value(0.5)"#,
            open: #"_ = Slider(0.5)"#),
        Road(
            name: "a spinner's turning given by a style",
            closed: #"_ = Style<Spinner>().isAnimating(true)"#,
            open: #"_ = Spinner(true)"#),
        Road(
            name: "a canvas's drawing given by a modifier",
            closed: #"_ = Canvas().drawing { Draw.lineWidth(2) }"#,
            open: #"_ = Canvas { Draw.lineWidth(2) }"#),
        Road(
            name: "a variant's member given by a style",
            closed: #"_ = Style<Picker>().kind(.segmented)"#,
            open: #"_ = Style<Picker>(kind: .segmented)"#),
        Road(
            name: "a state handed to a style by setValue(_:on:)",
            closed: #"_ = Style<Slider>().setValue(RangeElementContract.maximum, on: State(wrappedValue: 1.0).projectedValue, as: .animated)"#,
            open: #"_ = Slider(0.5).setValue(RangeElementContract.maximum, on: State(wrappedValue: 1.0).projectedValue, as: .animated)"#),
        Road(
            name: "an application calling the library's own act",
            closed: #"_ = ApplicationContract.handlerFailed"#,
            open: #"_ = ApplicationContract.nodeType"#),
        Road(
            name: "an application's event heard as a control's",
            closed: #"_ = Beacon().onEvent(NotesContract.changed) { _ in }"#,
            open: #"_ = Beacon().onHostEvent(NotesContract.changed) { _ in }"#),
        Road(
            name: "an application's acts worn as a tier",
            closed: #"enum Worn: ElementContract { static let nodeType: NodeType = "Worn"; static let tiers: [any Tier.Type] = [NotesContract.self]; static let members: [any ContractMember] = [] }"#,
            open: #"enum Worn: ElementContract { static let nodeType: NodeType = "Worn"; static let tiers: [any Tier.Type] = [ViewContract.self]; static let members: [any ContractMember] = [] }"#),
        Road(
            name: "a control's words given by a style",
            closed: #"_ = Style<Button>().text("Save")"#,
            open: #"_ = Button("Save") {}"#),
        Road(
            name: "a control's words given beside its initializer",
            closed: #"_ = Toggle(true).text("Sound")"#,
            open: #"_ = Toggle("Sound", isOn: true)"#),
        Road(
            name: "a control's words from a state beside its initializer",
            closed: """
                @State var caption = "Save"
                _ = Button("Save") {}.text($caption)
                """,
            open: """
                @State var caption = "Save"
                _ = Button($caption) {}
                """),
        Road(
            name: "a field's selection placed by a style",
            closed: #"_ = Style<TextField>().selection(TextSelection(start: 3))"#,
            open: #"_ = TextField("Name").selection(TextSelection(start: 3))"#),
        Road(
            name: "a picker opened by a style",
            closed: #"_ = Style<TimePicker>().isOpen(true)"#,
            open: #"_ = TimePicker(LocalTime(hour: 7, minute: 30)).isOpen(true)"#),
        Road(
            name: "a field's words aligned down its box",
            closed: #"_ = TextField("Name").textAlignment(vertical: .center)"#,
            open: #"_ = Text("Name").textAlignment(vertical: .center)"#),
        Road(
            name: "the letters of a field's words spaced",
            closed: #"_ = TextField("Name").letterSpacing(1)"#,
            open: #"_ = Text("Name").letterSpacing(1)"#),
        Road(
            name: "an accent on a search field",
            closed: #"_ = SearchField("Name").tint(.red)"#,
            open: #"_ = Toggle(true).tint(.red)"#),
        Road(
            name: "a search field hiding what is searched for",
            closed: #"_ = SearchField("Name").isPassword(true)"#,
            open: #"_ = TextField("Name").isPassword(true)"#),
        Road(
            name: "a menu's setting made as the host's entry",
            closed: #"_ = MenuToggle("Ruler", isOn: true)"#,
            open: #"_ = Text("Row").contextMenu { Toggle("Ruler", isOn: true) }"#),
        Road(
            name: "a bar's setting made as the host's item",
            closed: #"_ = ToolbarToggle("Ruler", isOn: true)"#,
            open: #"_ = Text("Notes").toolbar { Toggle("Ruler", isOn: true) }"#),
        Road(
            name: "a toggle's picture from a style",
            closed: #"_ = Style<Toggle>().icon("ruler.png")"#,
            open: #"_ = Toggle(isOn: true) { Label("Ruler", icon: "ruler.png") }"#),
        Road(
            name: "a toggle's picture while on from a control state",
            closed: #"_ = Style<Toggle>().controlState(.on) { $0.icon("ruler_on.png") }"#,
            open: #"_ = Toggle(isOn: true) { Label("Ruler", icon: "ruler_on.png") }.offIcon("ruler.png")"#),
        Road(
            name: "an outline around a slider",
            closed: #"_ = Slider(0.5).stroke(.gray)"#,
            open: #"_ = Button("Small") {}.stroke(.gray)"#),
        Road(
            name: "an event among the properties a view takes together",
            closed: """
                final class Lamp {}
                Registry<Lamp>().add(BeaconContract.self, create: { _ in Lamp() }) { beacon in
                    beacon.applies(BeaconContract.title, BeaconContract.tapped) { _, _ in }
                }
                """,
            open: """
                final class Lamp {}
                Registry<Lamp>().add(BeaconContract.self, create: { _ in Lamp() }) { beacon in
                    beacon.applies(BeaconContract.title, BeaconContract.level) { _, _ in }
                }
                """,
            host: true),
        Road(
            name: "an event in a list of properties",
            closed: "_ = PropertyList(BeaconContract.title, BeaconContract.tapped)",
            open: "_ = PropertyList(BeaconContract.title, BeaconContract.level)",
            host: true),
        Road(
            name: "an act among a child's events",
            closed: """
                final class Lamp {}
                Registry<Lamp>().add(BeaconContract.self, create: { _ in Lamp() }) { beacon in
                    beacon.children(BeaconContract.self, events: NotesContract.export) { _, _ in }
                }
                """,
            open: """
                final class Lamp {}
                Registry<Lamp>().add(BeaconContract.self, create: { _ in Lamp() }) { beacon in
                    beacon.children(BeaconContract.self, events: BeaconContract.tapped) { _, _ in }
                }
                """,
            host: true),
        Road(
            name: "a property's key made from its name",
            closed: #"_ = PropertyKey("fontSize")"#,
            open: "_ = FontElementContract.fontSize"),
        Road(
            name: "an event's key made from its name",
            closed: #"_ = EventKey("tapped")"#,
            open: "_ = BeaconContract.tapped"),
        Road(
            name: "an act's key made from its name",
            closed: #"_ = ActKey("Notes.export")"#,
            open: "_ = NotesContract.export"),
        Road(
            name: "a type of an application's own taken as properties",
            closed: "struct Lamps: PropertyListing {}",
            open: "struct Lamps {}"),
        Road(
            name: "a field of a record followed by an engine",
            closed: """
                struct Room { var width = 0.0 }
                @State var room = Room()
                _ = Text("x").engine(following: room.width) { _ in }
                """,
            open: """
                struct Room { var width = 0.0 }
                @State var room = Room()
                _ = Text("x").engine(following: $room.width) { _ in }
                """),
        Road(
            name: "a field of a record followed by a custom layout",
            closed: """
                struct Room { var width = 0.0 }
                @State var phase = 0.0
                @State var room = Room()
                _ = Layout([1], parameters: $phase) { Text("\\($0)") } placements: { _, _ in [] }
                    .following(room.width)
                """,
            open: """
                struct Room { var width = 0.0 }
                @State var phase = 0.0
                @State var room = Room()
                _ = Layout([1], parameters: $phase) { Text("\\($0)") } placements: { _, _ in [] }
                    .following($room.width)
                """),
        Road(
            name: "a position of a list moved through a channel",
            closed: """
                @State var names = ["a", "b"]
                _ = $names[1].motionChannel
                """,
            open: """
                @State var levels = [0.2, 0.5]
                _ = $levels[1].motionChannel
                """),
        Road(
            name: "a field of a record driving a property",
            closed: """
                struct Room { var name = "" }
                @State var room = Room()
                _ = Text("x").minimumWidth($room.name)
                """,
            open: """
                struct Room { var width = 0.0 }
                @State var room = Room()
                _ = Text("x").minimumWidth($room.width)
                """),
        Road(
            name: "a field of a record converted",
            closed: """
                struct Door { var open = false }
                struct Room { var door = Door() }
                @State var room = Room()
                _ = $room.door.convert { $0 }
                """,
            open: """
                struct Room { var width = 0.0 }
                @State var room = Room()
                _ = $room.width.convert { $0 * 2 }
                """),
        Road(
            name: "a field of a record lent to a child",
            closed: """
                struct Room { var width = 0.0 }
                struct NameRow: View {
                    @Binding var name: String
                    var body: some View { TextField($name) }
                }
                @State var room = Room()
                _ = NameRow(name: $room.width)
                """,
            open: """
                struct Room { var name = "" }
                struct NameRow: View {
                    @Binding var name: String
                    var body: some View { TextField($name) }
                }
                @State var room = Room()
                _ = NameRow(name: $room.name)
                """),
        Road(
            name: "closures taken for a state",
            closed: "_ = Slider(Binding(get: { 0.5 }, set: { _ in }))",
            open: """
                @State var level = 0.5
                _ = Slider($level)
                """),
        Road(
            name: "a field nothing may write handed to a control",
            closed: """
                struct Contact { let name = "" }
                @State var contact = Contact()
                _ = TextField($contact.name)
                """,
            open: """
                struct Contact { var name = "" }
                @State var contact = Contact()
                _ = TextField($contact.name)
                """),
        Road(
            name: "a value worked out of a record shown as a channel",
            closed: """
                struct Contact { var name = ""; var shout: String { name.uppercased() } }
                @State var contact = Contact()
                _ = Text($contact.shout)
                """,
            open: """
                struct Contact { var name = "" }
                @State var contact = Contact()
                _ = Text($contact.name)
                """),
        Road(
            name: "a whole list handed to a control of one position",
            closed: """
                @State var done = [false, true]
                _ = Toggle($done)
                """,
            open: """
                @State var done = [false, true]
                _ = Toggle($done[0])
                """),
        Road(
            name: "a property read by a key another kind of view has",
            closed: """
                _ = VStack {}.samples(\\.fontSize) { (_: Double) in }
                """,
            open: """
                _ = Text("words").samples(\\.fontSize) { (_: Double) in }
                """),
        Road(
            name: "a property read into a state of another type",
            closed: """
                @State var words = ""
                _ = Slider(0.5).samples(\\.value, into: $words)
                """,
            open: """
                @State var shown = 0.0
                _ = Slider(0.5).samples(\\.value, into: $shown, .every(.milliseconds(100)))
                """),
        Road(
            name: "a property read by a key its view's catalog has not got",
            closed: """
                _ = Slider(0.5).samples(\\.minimum) { (_: Double) in }
                """,
            open: """
                _ = Slider(0.5).samples(\\.value) { (_: Double) in }
                """),
        Road(
            name: "a channel of a state no host animates",
            closed: """
                @State var title = "Harbour"
                _ = $title.motionChannel
                """,
            open: """
                @State var width = 140.0
                _ = $width.motionChannel
                """),
        Road(
            name: "a channel sent a value of another type than its state's",
            closed: """
                @State var width = 140.0
                try $width.motionChannel?.move(to: "wide")
                """,
            open: """
                @State var width = 140.0
                try $width.motionChannel?.move(to: 200, .eased(.milliseconds(260)))
                """),
        Road(
            name: "a channel made by an application",
            closed: """
                _ = MotionChannel<Double>()
                """,
            open: """
                struct Draft { var progress = 0.2 }
                @State var draft = Draft()
                try $draft.progress.motionChannel?.stop()
                """),
        Road(
            name: "a padding on a custom layout, which stands its views from its own top left",
            closed: """
                _ = Layout([0, 1]) { Text("\\($0)") } placements: { _ in [] }
                    .padding(8)
                """,
            open: """
                @State var clips = true
                _ = Layout([0, 1]) { Text("\\($0)") } placements: { _ in [] }
                    .clipsContent(true)
                    .clipsContent($clips)
                    .letsInputThrough(true)
                    .ignoresSafeArea(.all)
                    .onFocusWithinChanged { _ in }
                """),
        Road(
            name: "a padding in a custom layout's style",
            closed: """
                _ = Style(StyleKey<Layout<[Int], Int, NoLayoutParameters>>("Room")).padding(8)
                """,
            open: """
                _ = Style(StyleKey<Layout<[Int], Int, NoLayoutParameters>>("Room")).clipsContent(true)
                """),
        Road(
            name: "the parameters of a layout placed by none, read",
            closed: """
                _ = Layout([0, 1]) { Text("\\($0)") } placements: { _ in [] }
                    .samples(\\.parameters) { _ in }
                """,
            open: """
                @State var turn = 0.0
                _ = Layout([0, 1], parameters: $turn) { Text("\\($0)") } placements: { _, _ in [] }
                    .samples(\\.parameters) { (_: Double) in }
                """),
        Road(
            name: "an axis of a layout placed by none, mapped",
            closed: """
                _ = Layout([0, 1]) { Text("\\($0)") } placements: { _ in [] }
                    .axis(range: 0...1)
                """,
            open: """
                @State var turn = 0.0
                _ = Layout([0, 1], parameters: $turn) { Text("\\($0)") } placements: { _, _ in [] }
                    .axis(range: 0...1)
                """),
        Road(
            name: "an axis of an application's own making on a layout placed by none",
            closed: """
                _ = Layout([0, 1]) { Text("\\($0)") } placements: { _ in [] }
                    .axis(\\.reach, range: 0...1)
                """,
            open: """
                @State var turn = 0.0
                _ = Layout([0, 1], parameters: $turn) { Text("\\($0)") } placements: { _, _ in [] }
                    .axis(\\.self, range: 0...1)
                """),
        Road(
            name: "the rest of a layout placed by none, told its parameters",
            closed: """
                _ = Layout([0, 1]) { Text("\\($0)") } placements: { _ in [] }
                    .onSettled { _ in }
                """,
            open: """
                @State var turn = 0.0
                _ = Layout([0, 1], parameters: $turn) { Text("\\($0)") } placements: { _, _ in [] }
                    .onSettled { _ in }
                """),
        Road(
            name: "a toggle's on and off named of a button holding a part",
            closed: """
                _ = Text(">").controlState(.on, of: Button.self) { $0.opacity(0.5) }
                """,
            open: """
                _ = Text(">").controlState(.on, of: Toggle.self) { $0.opacity(0.5) }
                """),
        Road(
            name: "no parameters handed in a state",
            closed: """
                @State var none = NoLayoutParameters()
                _ = Layout([0, 1], parameters: $none) { Text("\\($0)") } placements: { _, _ in [] }
                """,
            open: """
                _ = Layout([0, 1]) { Text("\\($0)") } placements: { _ in [] }
                    .measure { context in Size(width: context.proposal.width ?? 0, height: 20) }
                """),
        Road(
            name: "no parameters animated by a channel",
            closed: """
                @State var none = NoLayoutParameters()
                _ = $none.motionChannel
                """,
            open: """
                @State var turn = 0.0
                _ = $turn.motionChannel
                """),
    ]

    /// Each closed road fails to compile, and the open road beside it compiles.
    func testEveryClosedRoadIsClosedAndItsOpenRoadOpen() throws {
        guard let module = DocumentationExamplesTests.builtModuleDirectory() else {
            // Never a skip: a check that did not run reads as one that passed.
            return XCTFail("no StateUI.swiftmodule beside the test bundle - no road was checked")
        }
        let sdk = try DocumentationExamplesTests.sdkPath()
        let scratch = FileManager.default.temporaryDirectory
            .appendingPathComponent("stateui-roads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }

        // Every listing in a file of its own, a road's two side by side.
        let listings = Self.roads.flatMap { road in
            [(road: road.name, compiles: false, source: road.closed, host: road.host, warned: road.warned),
             (road: road.name, compiles: true, source: road.open, host: road.host, warned: road.warned)]
        }
        let files = try listings.enumerated().map { index, listing in
            let file = scratch.appendingPathComponent("road_\(index).swift")
            try Data(Self.file(around: listing.source, host: listing.host).utf8).write(to: file)
            return file
        }

        let outputs = CompilerOutputs(count: files.count)
        DispatchQueue.concurrentPerform(iterations: files.count) { index in
            outputs.set(index, DocumentationExamplesTests.compile(
                files[index], module: module, sdk: sdk, warningsAsErrors: listings[index].warned))
        }

        for (index, listing) in listings.enumerated() {
            let output = outputs.value(index)

            if listing.compiles {
                XCTAssertNil(output, "\(listing.road): the contract's road does not compile:\n\(output ?? "")")
            } else {
                XCTAssertNotNil(output, "\(listing.road) compiles again - an element is reached "
                    + "through its contract, never beside it")
            }
        }
    }

    /// A listing as a file an application could hold - or a host, which imports the library's host side: the
    /// declarations, and the listing as the body of a function.
    private static func file(around listing: String, host: Bool) -> String {
        let body = listing.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.isEmpty ? "" : "    \($0)" }
            .joined(separator: "\n")

        let library = host ? "@_spi(Host) import StateUI" : "import StateUI"
        return "\(library)\nimport Observation\n\n\(declarations)\n\n@MainActor func road() async throws {\n\(body)\n}\n"
    }
}
