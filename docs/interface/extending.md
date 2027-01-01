# Extending StateUI

Start with a [composed view](composition-and-identity.md) if the controls
you need already exist. To use a platform feature that StateUI doesn't
expose, declare its Swift interface once in the shared application.
Implement it in each platform's entry point, called a *head*.

| You want | Write |
| --- | --- |
| distribute a reusable view to another application | [a Swift component package](component-packages.md) |
| several views used as one | no extension: [a view of your own](composition-and-identity.md) |
| views placed by a rule of your own | no extension: a [`Layout`](custom-layout.md) |
| a drawing | no extension: a [`Canvas`](../controls/Canvas.md) |
| a native view the library has no element for | [an element of your own](#an-element-of-your-own) |
| something done by the platform's code: a line in its log, a payment | [an act](#host-extension-actions) |
| something the platform reports: the battery, the network | [an event](#host-extension-events) |
| a value of your own that a state animates | [a value](#a-value-of-your-own) |

The library's own controls are written with what this page shows, so an
element of yours is beside them as an equal.

## An element of your own

1. In the application's `Sources/`, write the **contract** and the **view**.
   Both are `public`, because each head is a module of its own.
2. In `Platforms/AppKit/Host/`, write the `NSView` and register it for the
   contract. It is handed a `ControlReports` of that contract, to report what
   the user does. In `Platforms/GTK/Host/`, do the same with a `GTKControl`
   holding the widget. The contract and the view do not change.
3. Register the control after the application's `register()` call and before
   starting the host. On Android this happens in `JNI_OnLoad` under
   [`Platforms/Android/Swift/`](../hosts/android.md). On the other platforms
   look for `main.swift`.

This page covers the shared code. See [the registration calls](../hosts/README.md#a-control-an-act-and-an-event-of-your-own)
and follow the link for your platform to see a complete native control.

### The contract and the view

The Gallery's traffic light is a whole element:

```swift listing TrafficLight
// Sources/Samples/Interop/TrafficLight.swift
/// What the light can show.
///
/// A closed vocabulary, so it crosses as its member's number. The numbers are
/// this application's own contract, and every host's control mirrors them.
public enum TrafficSignal: Int32, CaseIterable, HostRepresentable {
    /// Red.
    case stop = 0

    /// Amber.
    case caution = 1

    /// Green.
    case go = 2
}

/// The gallery's own traffic light, declared: its node type, the tier it
/// wears, and its members, each with its value's type.
public enum TrafficLightContract: ElementContract {
    public static let nodeType: NodeType = "Gallery.TrafficLight"
    public static let tiers: [any Tier.Type] = [ViewContract.self]

    /// Which lamp is lit.
    public static let signal = ElementProperty<Self, TrafficSignal>("signal")

    /// A lamp was tapped, with its index from the top.
    public static let lampTapped = ElementEvent<Self, Int>("lampTapped")

    public static let members: [any ContractMember] = [signal, lampTapped]
}

/// The Swift half of the traffic light: a view whose node its contract makes.
/// `setValue` writes its property and `onEvent` hears its event; margins,
/// alignment, opacity and gestures come with `View`.
public struct TrafficLight: ElementView {
    public var node = Node(contract: TrafficLightContract.self)

    /// A light; `signal(_:)` says which lamp is lit.
    public init() {}

    /// Which lamp is lit.
    public func signal(_ value: TrafficSignal) -> Self {
        setValue(TrafficLightContract.signal, value)
    }

    /// The signal from a state, both ways: the light reads it as it is described, and a lamp the user taps lands
    /// on it.
    public func signal(_ state: Binding<TrafficSignal>) -> Self {
        setValue(TrafficLightContract.signal, whenDescribed: { state.wrappedValue })
            .onLampTapped { lamp in
                if let tapped = TrafficSignal(rawValue: Int32(lamp)) { state.wrappedValue = tapped }
            }
    }

    /// A lamp was tapped, with its index from the top.
    public func onLampTapped(_ handler: @escaping @MainActor (Int) throws -> Void) -> Self {
        onEvent(TrafficLightContract.lampTapped, handler)
    }
}
```

- **`ElementContract`** declares the element once: its `NodeType`, a name no
  other element has; its tiers, of which `ViewContract` brings margins,
  alignment, opacity and gestures; and its members, each an `ElementProperty`,
  an `ElementEvent` or an `ElementAct` with the type of its value. List every
  member in `members`: one left out is refused, and the log says so.
- **`ElementView`** is the view. Its `node` is made from the contract.
  `setValue` writes a property and `onEvent` hears an event.
- **`HostRepresentable`** is a value that crosses to the platform's half. An
  enum with an `Int32` raw value needs nothing more, as `TrafficSignal` shows;
  text, numbers, a Boolean and a color are ones already. Another type says
  itself as a `MemberValue`, with `memberValue` and `init?(memberValue:)`.

An element you register is a leaf: a host shows no children of it. The one
exception is a control drawing children of one contract itself, as a map draws
its markers
([children a control draws](../hosts/appkit.md#children-a-control-draws)). To
arrange views, compose a `View` or write a [`Layout`](custom-layout.md).

### See that it works

On a host with no registration for it, the element's name is in red where
the view belongs, and the log says once *the host realizes no
`Gallery.TrafficLight`*. In a [test window](testing.md), read what the view was
given. Here is the smallest element whole, with its test:

```swift
import StateUI
import StateUITesting

enum LampContract: ElementContract {
    static let nodeType: NodeType = "Lamps.Lamp"
    static let tiers: [any Tier.Type] = [ViewContract.self]
    static let isLit = ElementProperty<Self, Bool>("isLit")
    static let members: [any ContractMember] = [isLit]
}

struct Lamp: ElementView {
    var node = Node(contract: LampContract.self)

    func isLit(_ value: Bool) -> Self {
        setValue(LampContract.isLit, value)
    }
}

struct Porch: View {
    @State private var lit = false

    var body: some View {
        VStack {
            Lamp().isLit(lit)
                .accessibilityIdentifier("lamp")
            Button("Light it") { lit = true }
                .accessibilityIdentifier("switch")
        }
    }
}

let window = try await TestWindow(motionLaw: .none) { Porch() }
try await window.element("switch").perform(.activate)
let shown = try window.element("lamp").value(LampContract.isLit)
assert(shown == true)
try await window.close()
```

No act of a test raises an event of your own contract, so check the tap on the
platform.

### A state the host animates

A modifier of your element takes a state in one of two ways:

| The value | Write | What happens |
| --- | --- | --- |
| a number, a color, a point, a flag, words, an enum that is a `StateChoice` | `setValue(_:on:as:)` | the state is handed to the platform: a write reaches the view, and no body is built |
| any other, such as an enum that is `HostRepresentable` alone, or a choice by its place | `setValue(_:whenDescribed:)` | the element reads the state as it is described, and writes the user's change back itself, as `TrafficLight.signal(_:)` does |

`as:` says how the state crosses, a `StatePassage`:

| Passage | The platform | Takes |
| --- | --- | --- |
| `.animated` | moves the property on the state's channel, and reports what the user moves | a value with a half way: a `ChannelValue` |
| `.twoWay` | shows the value as it is, and reports what the user chose | any value a state carries |
| `.oneWay` | shows the value as it is | any value a state carries |
| `.feed` | writes the state, which the application only reads: a measurement | numbers: a `LaneValue` |

A passage the value cannot take does not compile, such as a flag `.animated`. The
Gallery's `RatingBar`, whose contract has a `rating`, a `maximum` and an event
`ratingChanged`, hands its stars over like this:

```swift listing extending.md.state
// Sources/Samples/Interop/RatingBar.swift
/// How many stars are filled, animated by the host from a state.
///
///     try await $stars.motionChannel?.move(to: 5, .eased(.milliseconds(1200))).result()
///
/// `.animated`: the host animates it on the state's channel, and a tap the
/// native bar reports lands on the state before `.onRatingChanged(_:)`
/// hears it.
///
/// On the control and not on `RatingBarProperties`: a style wears that
/// protocol, and a style has no state to follow.
public func rating(_ state: Binding<Double>) -> Modified {
    setValue(RatingBarContract.rating, on: state, as: .animated)
}
```

The user's change comes back through
`reports.report(RatingBarContract.rating, value, as: RatingBarContract.ratingChanged)`:
the state holds the value first, then `.onRatingChanged` runs, whether or not a
state is handed over.

**A fed state has no channel.** The platform writes it, so nothing can animate
by it: `$measured.motionChannel` is nil, and neither an engine nor a reading can
sample it. A property the host animates, handed that state, is left as it was,
and the log says it *was handed a state the host feeds, which it cannot
animate*. Declare a second state for what is animated, and write it in
`.onChanged(measured)`.

### Properties a style wears too

A style can dress your element once its setters are in a protocol of their
own, which the control and its style both wear. `Style<RatingBar>()` then
offers the same setters as `RatingBar()`, each written once:

```swift listing extending.md.properties
// Sources/Samples/Interop/RatingBar.swift
/// The RatingBar's own properties. The control wears them and so does its
/// style, so each setter is written once.
public protocol RatingBarProperties: PropertyContainer {}

extension RatingBarProperties {
    /// How many stars are filled, 0 through the bar's stars.
    public func rating(_ value: Double) -> Modified {
        setValue(RatingBarContract.rating, value)
    }

    /// How many stars the bar has - five unless said.
    public func maximum(_ value: Double) -> Modified {
        setValue(RatingBarContract.maximum, value)
    }
}

/// A style can target the bar: a style target names the node type a style
/// resolves by - the bar's contract's.
extension RatingBar: StyleTarget {
    public static var nodeType: NodeType { RatingBarContract.nodeType }
}

/// A style of the bar offers the bar's own setters.
extension Styling: RatingBarProperties where Target == RatingBar {}
```

What a style may not say stays on the control: the state it follows, the
user's value, an event.

### A property read by its key

A property that travels can be read as it is on screen, by
[`.samples`](../concepts/state-and-reactivity.md#the-channel-and-sampled-readings).
Name its key in an extension of `SampleKeys` for your element:

```swift
enum GaugeContract: ElementContract {
    static let nodeType: NodeType = "Dashboard.Gauge"
    static let tiers: [any Tier.Type] = [ViewContract.self]

    /// How far the needle stands.
    static let level = ElementProperty<Self, Double>("level")

    /// Where the scale ends.
    static let maximum = ElementProperty<Self, Double>("maximum")

    static let members: [any ContractMember] = [level, maximum]
}

struct Gauge: ElementView {
    var node = Node(contract: GaugeContract.self)

    func level(_ state: Binding<Double>) -> Self { setValue(GaugeContract.level, on: state, as: .animated) }
}

extension SampleKeys where Target == Gauge {
    /// How far the needle stands.
    var level: SampleKey<Double> { SampleKey(GaugeContract.level) }
}

struct Dashboard: View {
    @State private var level = 0.2
    @State private var shown = 0.2

    var body: some View {
        VStack {
            Gauge().level($level)
                .samples(\.level, into: $shown, .every(.milliseconds(100)))
            Text($shown.convert { "\(Int(($0 * 100).rounded()))%" })

            Button("Fill") {
                try $level.motionChannel?.move(to: 1, .eased(.milliseconds(600)))
            }
        }
    }
}
```

A key you do not declare does not compile. Declare one where the property is a
request of how the element looks, or a value a state moves.

### An act called on it

Something the element does on command, and that leaves nothing to keep, is an
act of its contract, called through the [handle](handles.md) pinned on it:

```swift listing RatingBar.flash
// Sources/Samples/Interop/RatingBar.swift
/// An act of the bar's contract, called on one bar through its handle.
///
/// `call` puts where the bar stands in argument 0, and the host half turns
/// it back into the control it made. Two bars on one page each answer to
/// their own handle.
extension Control where Target == RatingBar {
    /// Flashes the bar this handle is pinned on.
    public func flash() async throws {
        try await call(RatingBarContract.flash)
    }
}
```

The platform's half registers what performs it, `StateUIActs.add(…, on:)`, and
is handed the native control itself. What does leave something - a value, an
open list, a place - is a property and a state.

## Host-extension actions

An act with no element behind it belongs to the application. Declare it in an
`ApplicationTier`, with the types of its arguments and its answer:

```swift
public enum NotesContract: ApplicationTier {
    public static let name = "Notes"

    /// Exports the document of this name, and answers where it was laid.
    public static let exportDocument = ElementAct<Self, String, String>("exportDocument")

    /// Writes a line to the platform's log.
    public static let log = ElementAct<Self, String, Void>("log")

    public static let members: [any ContractMember] = [exportDocument, log]
}

struct ExportPage: View {
    @Environment(\.application) private var application
    @State private var said = ""

    var body: some View {
        VStack {
            Button("Export", policy: .ignoreWhileRunning, action: export)
            Text(said)
        }
    }

    private func export() async throws {
        do {
            said = try await application.call(NotesContract.exportDocument, "draft-7")
            application.tell(NotesContract.log, "exported draft-7")
        } catch StateUIError.notPerformed(_, let reason) {
            said = reason
        }
    }
}
```

| Write | It |
| --- | --- |
| `try await application.call(act, …)` | waits for the answer the contract declares |
| `application.tell(act, …)` | asks and goes on: no answer and no error, so only where nothing depends on it |

Several arguments or answers are a tuple: `ElementAct<Self, Void, (Double,
Bool)>`.

Each head registers what performs the act, before the host runs, typed by the
same contract: `StateUIActs.add(NotesContract.exportDocument) { … }`
([the calls](../hosts/README.md#a-control-an-act-and-an-event-of-your-own)). An
act nobody registered throws
`StateUIError.notPerformed` with its name in the reason, and so does one whose
performer threw. An answer of another shape throws `.unreadableAnswer`. A
`switch` over the error keeps a `default`.

## Host-extension events

What the platform reports with no view behind it - the battery, the network, an
import that ended - is an `ElementEvent` of the same kind of contract. A view
hears it with `.onHostEvent` for as long as the view is on the page:

```swift
public enum ImportContract: ApplicationTier {
    public static let name = "Import"

    /// An import ended; where its file is.
    public static let finished = ElementEvent<Self, String>("finished")

    public static let members: [any ContractMember] = [finished]
}

struct ImportStatus: View {
    @State private var imported = "Nothing yet"

    var body: some View {
        Text(imported)
            .onHostEvent(ImportContract.finished) { location in imported = location }
    }
}
```

A handler that awaits names its policy, as any event's does:
`.onHostEvent(ImportContract.finished, policy: .waitForPrevious) { … }`. A model,
which no view stands for, subscribes with `HostEvents.on` and keeps the
`HostEventSubscription` it answers until it calls `cancel()`; nothing else ends
it.

A head raises the event from any thread,
`StateUIEvents.raise(ImportContract.finished, location)`, and handlers hear it
on the UI thread in the order raised. The head also declares what it raises,
`StateUIEvents.declares(ImportContract.finished)`. A handler for an event no
head declared is said once: *the host raises no `Import.finished`: the handler
will not hear it*. Each host's page shows a source of events.

## A value of your own

A state holds any type. Three protocols let a type of yours do more:

| So that | Conform to |
| --- | --- |
| a state of it can be handed to a property, as numbers | `LaneValue` |
| it can be animated: it has a half way, so `$x.motionChannel` exists | `ChannelValue` |
| an enum with an `Int32` raw value can be handed over as its number | `StateChoice` |

```swift
public struct Temperature: ChannelValue {
    public var degrees: Double

    public init(degrees: Double) { self.degrees = degrees }

    public var carried: CarriedForm { .lanes([degrees]) }

    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 1 else { return nil }
        degrees = lanes[0]
    }

    public static var lanes: Int { 1 }
}
```

`carried` lays the value out as a `CarriedForm`: `.lanes`, one number for each
thing that moves, or `.string`, which is `String`'s alone. `init?(carried:)`
reads it back, and `lanes` says how many numbers there are. All three come from
`CarriedValue`, which the protocols above refine.

Its speed is a `[Double]`, a number a lane each second. A type that says its
speed in units of its own names a `Velocity`, with `velocity(lanes:)` and
`velocityLanes(_:)`. A platform reads the numbers as numbers; `laneKind`, a
`LaneKind`, says a Boolean, a choice, a color or a material instead.

A value that also crosses as a member of a contract is `HostRepresentable`, and
one kept until the next launch a `PersistentValue`
([persistent state](../concepts/state-and-reactivity.md#persistent-state)).

## The names behind what you write

The compiler names these in its messages. An application rarely writes them.

| Name | What it is |
| --- | --- |
| `Tier` | a contract many elements wear, such as a glow several elements of yours share: list it in their `tiers` |
| `WornContract` | an element's own contract, or a tier of it: what `setValue`, `onEvent` and `call` take members of. An `ApplicationTier` is none, so its members do not compile there |
| `ElementLayer` | what kind of promise a member is; one of yours is `.provider` unless it says otherwise |
| `PropertyContainer` | anything holding properties: a control or a style |
| `StyleTarget` | a control a style can be written for, named by its contract's `nodeType` |
| `Styling` | the type behind `Style<Target>`, in a `StyleScope`: `StyleScope.Whole` is a style, `StyleScope.InControlState` the setters of one [control state](styles-and-drawing.md#control-states), which hold no other |
| `AnyStyle`, `StyleBuilder` | a style without its target, as a `StyleSheet` keeps it; the braces collecting them, where `if`, `else` and `for` work |
| `ViewBuilder`, `Statements`, `Either` | the braces of a container, the several views written in them, and an `if` with its `else` |
| `TextSpanBuilder`, `MapMarkerBuilder`, `MenuBarBuilder` | the braces of `Text { … }`, of `.markers { … }` and of `.menuBar { … }` |
| `Arrangement` | what a `NavigationStack`, a `TabView` and a `SidebarView` are: views that arrange pages |

**On a bar and in a menu** write a `Button`, a `Toggle`, a `Text`: they are
there as they are. Items used twice are a function under `@ToolbarBuilder`
([toolbars](toolbars-and-menus.md)). A type of your own is a `ToolbarItem` only
where its node is made from a bar's own contract: `ToolbarButtonContract`,
`ToolbarToggleContract` or `ToolbarLabelContract`. Any other is on no bar,
and the log says so.

| Protocol | What it gives an item |
| --- | --- |
| `ItemElement` | `.icon`, `.isEnabled`, `.keyboardShortcut` |
| `ActionElement` | `.onClicked`, and a button's `.role(.destructive)` |
| `BarItemElement` | `.background` and a look for `.hovered`, on a bar the host draws itself |
| `BarButtonElement` | the same, and a look for `.pressed` |

**What a control and its style share** goes on a `…Properties` protocol. Each
one's members are on the page of its control or of its
[tier](../controls/README.md):

| Of one control | Of several |
| --- | --- |
| `ButtonProperties`, `ColorPickerProperties`, `DatePickerProperties`, `GridProperties`, `ImageProperties`, `MapProperties`, `RectangleProperties`, `ScrollViewProperties`, `SpacerProperties`, `StepperProperties`, `TextEditorProperties`, `TextFieldProperties`, `TextProperties`, `TimePickerProperties`, `ToolbarGroupProperties`, `WebViewProperties` | `VisualElementProperties`, `ViewProperties`, `LayoutProperties`, `StackProperties`, `ShapeProperties`, `FilledShapeProperties`, `CorneredShapeProperties`, `TextInputProperties` |

A function of yours can take any view of one kind by its protocol, such as
every container by `LayoutElement`:

```swift
@MainActor
func trackPanel(_ panel: some LayoutElement, active: Binding<Bool>) -> some View {
    panel.onFocusWithinChanged { inside in active.wrappedValue = inside }
}
```

Every public name is in one of two lists: what an application writes in
`lib/StateUI/exports/api/StateUI.txt`, and what this page is about in
`StateUI.extending.txt` beside it.
