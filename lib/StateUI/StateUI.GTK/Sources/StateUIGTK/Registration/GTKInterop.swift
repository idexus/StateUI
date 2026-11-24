// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// What an APPLICATION registers with this host, beside the elements the host realizes itself: the acts it performs,
/// by the host layer's rule. Said once, before `GTKHost.run()`.
/// Design: docs/design/platforms/gtk/interop.md
@MainActor
enum GTKInterop {
    /// The application's acts, performed where no act of the library's answers the call.
    static let acts = InteropActs<GTKView>()
}

/// A control of the application's own on this host: an object that makes and holds the GTK widget it shows.
///
/// The host places, sizes and shows the widget as it does its own, and holds the control for as long as its element
/// lives; the widget's own measure is what the host measures.
@MainActor
public protocol GTKControl: AnyObject {
    /// The widget the control shows.
    var widget: UnsafeMutablePointer<GtkWidget> { get }
}

/// The controls an application adds to this host - its own elements, each realized with a control of its own.
///
/// Said once, from the application's GTK head, before `GTKHost.run()`.
@MainActor
public enum StateUIControls {
    /// Adds an element of the APPLICATION'S OWN, realized with a control of its own: how the control is made, and
    /// which of the element's members it takes and raises. A library element this host does not realize - a `Map`,
    /// its markers drawn through `children` - is added the same way.
    ///
    ///     StateUIControls.add(TrafficLightContract.self, create: { reports -> TrafficLightWidget in
    ///         let light = TrafficLightWidget()
    ///         light.onLampTapped = { index in reports.raise(TrafficLightContract.lampTapped, index) }
    ///         return light
    ///     }) { light in
    ///         light.property(TrafficLightContract.signal) { control, signal in
    ///             control.signal = signal ?? .stop
    ///         }
    ///     }
    ///
    /// What every view shares - margins, alignment, opacity, gestures, the frame reports - this host applies around
    /// the widget, exactly as it does for the elements it realizes itself. A second registration of a contract
    /// replaces the first.
    ///
    /// - Parameters:
    ///   - contract: the element's contract.
    ///   - create: makes the control, once per element, handed what it reports through.
    ///   - members: registers the members the control takes and raises.
    public static func add<Realized: ElementContract, Made: GTKControl>(
        _ contract: Realized.Type,
        create: @escaping @MainActor (ControlReports<Realized>) -> Made,
        members: @MainActor (GTKRegistration<Realized, Made>) -> Void = { _ in }
    ) {
        GTKRegistrations.registry.add(
            contract,
            create: { reports in GTKHostedView(create(reports)) },
            members: { registration in members(GTKRegistration(registration)) })
    }
}

/// The acts an application performs on this host - what its own calls, `application.call` and an `Aim`, reach.
///
/// Said once, from the application's GTK head, before `GTKHost.run()`.
@MainActor
public enum StateUIActs {
    /// Performs an act of the application's - one no control stands behind - when the application calls it with
    /// `application.call`.
    ///
    ///     StateUIActs.add(GalleryContract.log) { line in
    ///         g_log_default_handler("Gallery", STATEUI_LOG_LEVEL_MESSAGE, line, nil)
    ///     }
    ///
    /// The values are the act's own, as its contract declares them, so a performer of another shape does not
    /// compile and a call carrying anything else fails with the reason. A performer may await, and the call is
    /// answered once it returns. A second registration replaces the first.
    ///
    /// - Parameters:
    ///   - act: the member, written with its contract.
    ///   - perform: given the arguments the contract declares, answering the values it declares. What it throws
    ///     fails the call, and the caller throws that reason.
    public static func add<
        Owner: ApplicationTier, each Argument: HostRepresentable, each Answer: HostRepresentable
    >(
        _ act: ElementAct<Owner, (repeat each Argument), (repeat each Answer)>,
        _ perform: @escaping @MainActor (repeat each Argument) async throws -> (repeat each Answer)
    ) {
        GTKInterop.acts.add(act, perform)
    }

    /// Performs an act AIMED at one of the application's own elements, when the application calls it through an
    /// `Aim`: the performer is handed the element's control. An aim at nothing, or at an element no longer on
    /// screen, fails the call with that reason.
    ///
    ///     StateUIActs.add(RatingBarContract.flash, on: RatingBarWidget.self) { bar in
    ///         bar.flash()
    ///     }
    ///
    /// - Parameters:
    ///   - act: the member, written with its contract.
    ///   - control: the class the application's registration makes for the element.
    ///   - perform: given the element's control and the arguments the contract declares, answering the values it
    ///     declares.
    public static func add<
        Owner: WornContract, Made: GTKControl, each Argument: HostRepresentable, each Answer: HostRepresentable
    >(
        _ act: ElementAct<Owner, (repeat each Argument), (repeat each Answer)>,
        on control: Made.Type,
        _ perform: @escaping @MainActor (Made, repeat each Argument) async throws -> (repeat each Answer)
    ) {
        GTKInterop.acts.add(act, control: { ($0 as? GTKHostedView<Made>)?.control }, perform)
    }
}

/// The events an application raises through this host - the ones no control raises, heard by every
/// `HostEvents.on`.
public enum StateUIEvents {
    /// Declares an event of the application's this host raises, where its source is wired: a handler listening for
    /// an event nothing declared is told, once, that it will not hear it.
    ///
    ///     StateUIEvents.declares(GalleryContract.batteryChanged)
    ///
    /// - Parameter event: the member, written with its contract.
    @MainActor
    public static func declares<Owner: ApplicationTier, Payload>(_ event: ElementEvent<Owner, Payload>) {
        GTKRegistrations.registry.declares(event)
    }

    /// Raises an event of the application's - one no control raises - with the values its contract declares, from
    /// any thread: every `HostEvents.on` subscription to the member hears it in a job of the UI thread's soon after,
    /// in the order raised. A raise nobody hears is an ordinary one.
    ///
    ///     StateUIEvents.raise(GalleryContract.batteryChanged, level, charging)
    ///
    /// - Parameters:
    ///   - event: the member, written with its contract.
    ///   - value: what it carries, in the order its contract declares.
    public nonisolated static func raise<Owner: ApplicationTier, each Value: HostRepresentable>(
        _ event: ElementEvent<Owner, (repeat each Value)>,
        _ value: repeat each Value
    ) {
        CoreLink().raise(event, repeat each value)
    }
}

/// How an application's own element is realized on this host, member by member: the properties its control takes,
/// and the events of its own it raises.
@MainActor
public final class GTKRegistration<Realized: ElementContract, Made: GTKControl> {
    private let registration: Registration<Realized, GTKHostedView<Made>>

    init(_ registration: Registration<Realized, GTKHostedView<Made>>) {
        self.registration = registration
    }

    /// A property the control takes, handed over as the type its contract declares - nil where the value is no
    /// longer described. A member of the element's contract or of a tier it wears; any other is refused, and said
    /// once.
    ///
    /// - Parameters:
    ///   - member: the property, written with its contract.
    ///   - apply: puts the value on the control.
    public func property<Owner: WornContract, Value: HostRepresentable, Capability>(
        _ member: ContractProperty<Owner, Value, Capability>,
        _ apply: @escaping @MainActor (Made, Value?) -> Void
    ) {
        registration.property(member) { hosted, value in apply(hosted.control, value) }
    }

    /// Properties the control takes together, handed over whole whenever any of them changes: each as the type its
    /// contract declares, and whether it changed - a control that must take one before another, a web view its agent
    /// before its page, takes them at once. Members of the element's contract or of the tiers it wears; any other is
    /// left out, and said once.
    ///
    ///     web.applies(WebViewContract.userAgent, WebViewContract.source) { control, values in
    ///         control.show(values[WebViewContract.source], userAgent: values[WebViewContract.userAgent])
    ///     }
    ///
    /// - Parameters:
    ///   - properties: the properties, written with their contracts.
    ///   - apply: puts the values on the control.
    public func applies<each Owner: WornContract, each Value: HostRepresentable, each Capability: PropertyCapability>(
        _ properties: repeat ContractProperty<each Owner, each Value, each Capability>,
        apply: @escaping @MainActor (Made, ControlValues<Realized>) -> Void
    ) {
        registration.applies(repeat each properties) { hosted, values in apply(hosted.control, ControlValues(values)) }
    }

    /// An event the control raises through its reports - recorded, so the core knows this host reports it.
    ///
    /// - Parameter event: the member, written with its contract.
    public func declares<Owner: WornContract, Payload>(_ event: ElementEvent<Owner, Payload>) {
        registration.declares(event)
    }

    /// The children of one contract the control draws itself - a map's markers - handed over whole, in the tree's
    /// order, whenever the element's children change: one added, moved, taken away, or given another value. Such a
    /// child has no widget of its own. `properties` and `events` are what the control realizes of each child - members
    /// of the child's contract or of a tier it wears; any other is left out, and said once.
    ///
    ///     map.children(MarkerContract.self, properties: MarkerContract.location, events: MarkerContract.selected) {
    ///         control, markers in
    ///         control.show(markers)
    ///     }
    ///
    /// - Parameters:
    ///   - contract: the children's contract.
    ///   - properties: the children's properties the control realizes, written with their contracts.
    ///   - events: the children's events the control raises, written with their contracts.
    ///   - apply: hands the control every child of the contract.
    public func children<
        Child: ElementContract, each PropertyOwner: WornContract, each Value: HostRepresentable,
        each EventOwner: WornContract, each Payload, each Capability: PropertyCapability
    >(
        _ contract: Child.Type,
        properties: repeat ContractProperty<each PropertyOwner, each Value, each Capability>,
        events: repeat ElementEvent<each EventOwner, each Payload>,
        apply: @escaping @MainActor (Made, [ControlChild<Child>]) -> Void
    ) {
        registration.children(contract, properties: repeat each properties, events: repeat each events) { hosted, children in
            apply(hosted.control, children)
        }
    }
}
