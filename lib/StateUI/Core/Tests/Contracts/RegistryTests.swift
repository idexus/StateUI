// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A host's realization, registered contract by contract and exercised with a
// test double for a platform view: views made through their registration,
// properties handed over as their declared types - one at a time, or the
// element whole where a view takes several at once - an element's own events
// raised by member and its user's values reported by member, what a host's
// shared machinery realizes on every element wearing a tier, and what the host
// realizes told to the core.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class RegistryTests: XCTestCase {
    /// A platform view, as far as a registry can tell: what every view it
    /// makes descends from.
    private class PlatformView {}

    /// A lamp's view, holding what its registration put on it.
    private final class LampView: PlatformView {
        var signal: Int?
        var opacity: Double?
        var caption = ""
        var captions = 0
        var tapped: ((Int) -> Void)?
        var dialed: ((Int) -> Void)?
        var tuned: ((Double) -> Void)?
        var strayed: ((Double) -> Void)?
        var settled: (() -> Void)?
        var straySettled: (() -> Void)?
        var bulbs: [ControlChild<BulbContract>] = []
        var handed = 0
    }

    /// Something that is no platform view - what a registration must not make.
    private final class Stray {}

    /// What the element's reports handed on.
    private final class Told {
        var events: [String] = []
        var values: [String] = []
    }

    override func tearDown() async throws {
        HostBoundary.setRealization(HostRealization())
    }

    func testARegisteredElementOnlyReportsAndReadsDeclaredTypes() {
        let signal = ElementProperty<LampContract, Double>("signal")
        let tapped = ElementEvent<LampContract, String>("lampTapped")
        var count = 0
        let reports = ControlReports<LampContract>(
            sending: { _, _ in count += 1 }, reporting: { _, _, _ in count += 1 })
        reports.raise(tapped, "wrong")
        reports.report(signal, 2)
        reports.report(LampContract.signal, 2, as: ElementEvent<LampContract, Int>("missing"))
        XCTAssertEqual(count, 0)
        reports.raise(LampContract.lampTapped, 1)
        XCTAssertEqual(count, 1)

        let registration = Registration<LampContract, LampView>()
        registration.property(signal) { _, _ in }
        registration.declares(tapped)
        XCTAssertTrue(registration.members.isEmpty)
        let values = ControlValues(ElementValues<LampContract>(changed: [signal.token], reading: { _ in .number(2) }))
        XCTAssertFalse(values.changed(signal))
        XCTAssertNil(values[signal])
        XCTAssertTrue(values.changed(LampContract.signal))
        XCTAssertEqual(values[LampContract.signal], 2)
    }

    /// A registered contract makes its view, the class its registration makes;
    /// a node type nothing registered makes none, and is the caller's to show.
    func testARegisteredContractMakesItsView() {
        let registry = Self.lamps()

        XCTAssertTrue(Self.view(of: LampContract.nodeType, in: registry) is LampView)
        XCTAssertNil(Self.view(of: TextContract.nodeType, in: registry))
    }

    /// A view of another class than the registration takes gets nothing - and says so, rather than leaving every
    /// member realized on paper and none on the screen.
    func testAViewOfAnotherClassIsSaidNotSilentlySkipped() {
        let registry = Self.lamps()
        let other = PlatformView()

        let applied = registry.apply(
            [LampContract.signal.token], to: other, of: LampContract.nodeType, reading: { _ in 2.memberValue })

        XCTAssertEqual(applied, [])
        XCTAssertTrue(hasComplained("takes a LampView"))
    }

    /// A property registered alone reaches the view as the type its contract
    /// declares, and a value no longer described reaches it as nil.
    func testAPropertyReachesTheViewAsItsDeclaredType() throws {
        let registry = Self.lamps()
        let view = try Self.lamp(registry)
        let signal = LampContract.signal.token

        let applied = Self.apply([signal: 2.memberValue], changed: [signal], to: view, in: registry)

        XCTAssertEqual(view.signal, 2)
        XCTAssertEqual(applied, [signal])

        Self.apply([:], changed: [signal], to: view, in: registry)

        XCTAssertNil(view.signal)
    }

    /// A value that crossed as another kind leaves the view as it was - said
    /// once, never guessed at.
    func testAValueOfAnotherKindLeavesTheView() throws {
        let registry = Self.lamps()
        let view = try Self.lamp(registry)
        let signal = LampContract.signal.token

        Self.apply([signal: 1.memberValue], changed: [signal], to: view, in: registry)
        Self.apply([signal: .string("red")], changed: [signal], to: view, in: registry)

        XCTAssertEqual(view.signal, 1)
    }

    /// A property nothing registered is left to the caller: the answer names
    /// only the ones a registration took.
    func testAPropertyNothingRegisteredIsTheCallers() throws {
        let registry = Self.lamps()
        let view = try Self.lamp(registry)
        let visible = VisualElementContract.isVisible.token
        let signal = LampContract.signal.token

        let applied = Self.apply(
            [visible: .bool(false), signal: 0.memberValue], changed: [visible, signal], to: view, in: registry)

        XCTAssertEqual(applied, [signal])
    }

    /// A member of a tier the contract wears registers; a member of a contract
    /// it does not wear is refused, and the realization does not claim it.
    func testATierItWearsRegistersAndAForeignMemberDoesNot() throws {
        let registry = Self.lamps()
        let view = try Self.lamp(registry)
        let opacity = VisualElementContract.opacity.token

        Self.apply([opacity: .number(0.5)], changed: [opacity], to: view, in: registry)

        XCTAssertEqual(view.opacity, 0.5)
        XCTAssertTrue(registry.realization.members.contains(
            HostRealizedMember(element: "Test.RegisteredLamp", owner: "VisualElement", member: "opacity")))
        XCTAssertFalse(registry.realization.members.contains { $0.member.name == "maximumLines" })
    }

    /// The view raises an event of its own by member: the raise hands the
    /// event's key and its values, encoded, to the element's sender.
    func testTheViewRaisesItsOwnEventByMember() throws {
        let registry = Self.lamps()
        let told = Told()
        let view = try XCTUnwrap(Self.view(of: LampContract.nodeType, in: registry, told: told) as? LampView)

        view.tapped?(2)

        XCTAssertEqual(told.events, ["Test.RegisteredLamp.lampTapped \([2.memberValue])"])
        XCTAssertTrue(told.values.isEmpty, "an event of its own carries no value of the element's")
    }

    /// A value the user changed is reported by member: the element is handed
    /// the property, the event to raise for it, and the value - so the host
    /// writes it where the value is carried and raises the event once.
    func testTheViewReportsItsUsersValueByMember() throws {
        let registry = Self.lamps()
        let told = Told()
        let view = try XCTUnwrap(Self.view(of: LampContract.nodeType, in: registry, told: told) as? LampView)

        view.dialed?(3)

        XCTAssertEqual(told.values, ["Test.RegisteredLamp.signal Test.RegisteredLamp.signalChanged \(3.memberValue)"])
        XCTAssertTrue(told.events.isEmpty, "a reported value raises its event through the report")
    }

    /// A value and the change it reports may be declared on a TIER the element
    /// wears rather than on the element itself - which is how a field's words
    /// and its text change are written.
    func testAValueOfATierItWearsIsReportedAsThatTiersEvent() throws {
        let registry = Self.lamps()
        let told = Told()
        let view = try XCTUnwrap(Self.view(of: LampContract.nodeType, in: registry, told: told) as? LampView)

        view.tuned?(0.5)

        XCTAssertEqual(told.values, ["TestDial.setting TestDial.settingChanged \(0.5.memberValue)"])
    }

    /// A member of a contract the element does not wear reports nothing at all,
    /// and is said once.
    func testAMemberOfAContractItDoesNotWearReportsNothing() throws {
        let registry = Self.lamps()
        let told = Told()
        let view = try XCTUnwrap(Self.view(of: LampContract.nodeType, in: registry, told: told) as? LampView)

        view.strayed?(0.5)

        XCTAssertTrue(told.values.isEmpty, "the lamp wears no StrayDial, so nothing is reported")
    }

    /// An event a TIER the element wears declares is raised by member, as the
    /// element's own is.
    func testAnEventOfATierItWearsIsRaisedByMember() throws {
        let registry = Self.lamps()
        let told = Told()
        let view = try XCTUnwrap(Self.view(of: LampContract.nodeType, in: registry, told: told) as? LampView)

        view.settled?()

        XCTAssertEqual(told.events, ["TestDial.settled []"])
    }

    /// An event of a contract the element does not wear raises nothing at all,
    /// and is said.
    func testAnEventOfAContractItDoesNotWearRaisesNothing() throws {
        let registry = Self.lamps()
        let told = Told()
        let view = try XCTUnwrap(Self.view(of: LampContract.nodeType, in: registry, told: told) as? LampView)

        let heard = WindowDiagnostics()
        heard.observing { view.straySettled?() }

        XCTAssertTrue(told.events.isEmpty, "the lamp wears no StrayDial, so nothing is raised")
        XCTAssertEqual(heard.complaints.map(\.code), [.undeclaredMember])
        XCTAssertTrue(heard.complaints.first?.message.contains("StrayDial.settled") == true)
    }

    /// A view taking several members at once is applied whole, once, when any
    /// of them changes - and not at all when none of them does.
    func testTheElementIsAppliedWholeWhenOneOfItsMembersChanges() throws {
        let registry = Self.lamps()
        let view = try Self.lamp(registry)
        let caption = LampContract.caption.token
        let emphasis = LampContract.emphasis.token
        let current: [PropertyKey: MemberValue] = [caption: .string("go"), emphasis: .bool(true)]

        let applied = Self.apply(current, changed: [caption, emphasis], to: view, in: registry)

        XCTAssertEqual(view.caption, "go!")
        XCTAssertEqual(view.captions, 1, "applied whole once, not once a member")
        XCTAssertEqual(applied, [caption, emphasis])

        Self.apply(current, changed: [LampContract.signal.token], to: view, in: registry)

        XCTAssertEqual(view.captions, 1, "a change of none of its members leaves it")
    }

    /// The values a whole applier reads are typed by member, say what
    /// changed, and read as nil where a member is not described or crossed as
    /// another kind.
    func testTheValuesAWholeApplierReadsAreTypedByMember() {
        let caption = LampContract.caption.token
        let emphasis = LampContract.emphasis.token
        let current: [PropertyKey: MemberValue] = [caption: .string("stop")]
        let values = ElementValues<LampContract>(changed: [caption], reading: { current[$0] })

        XCTAssertEqual(values[LampContract.caption], "stop")
        XCTAssertNil(values[LampContract.emphasis])
        XCTAssertTrue(values.changed(LampContract.caption))
        XCTAssertFalse(values.changed(LampContract.emphasis))

        let crossing: [PropertyKey: MemberValue] = [emphasis: .string("yes")]
        let crossed = ElementValues<LampContract>(changed: [emphasis], reading: { crossing[$0] })

        XCTAssertNil(crossed[LampContract.emphasis], "a value of another kind is no value")
    }

    /// A number that is none - NaN, or infinite - is no value to a view: the view reads none, and its own stands,
    /// as an end of a range does.
    func testANumberThatIsNoneIsNoValue() {
        let current: [PropertyKey: MemberValue] = [
            StackElementContract.spacing.token: .number(.nan),
            PaddingElementContract.padding.token: .numbers([4, .infinity, 4, 4]),
        ]
        let stack = ElementValues<StackContract>(changed: [], reading: { current[$0] })
        XCTAssertNil(stack[StackElementContract.spacing])
        XCTAssertNil(stack[PaddingElementContract.padding])

        let ends: [PropertyKey: MemberValue] = [
            RangeElementContract.minimum.token: .number(-.infinity), RangeElementContract.maximum.token: .number(.nan),
        ]
        let slider = ElementValues<SliderContract>(changed: [], reading: { ends[$0] }, heading: { ends[$0] })
        XCTAssertNil(slider.destination(RangeElementContract.minimum))
        XCTAssertNil(slider[RangeElementContract.maximum])
    }

    /// What a host's shared machinery realizes stands on every registered
    /// element wearing its contract, and on no element that does not.
    func testWhatTheSharedMachineryRealizesIsOnEveryElementWearingItsTier() {
        let registry = Self.lamps()

        registry.add(PlainContract.self, create: { _ in PlatformView() })
        registry.everyElementRealizes(VisualElementContract.isVisible)

        XCTAssertTrue(registry.realization.members.contains(
            HostRealizedMember(element: "Test.RegisteredLamp", owner: "VisualElement", member: "isVisible")))
        XCTAssertFalse(registry.realization.members.contains(
            HostRealizedMember(element: "Test.Plain", owner: "VisualElement", member: "isVisible")))
    }

    /// A registration that makes something no platform view is refused where
    /// the view would be made: nothing stands for the element.
    func testARegistrationMakingNoPlatformViewMakesNothing() {
        let registry = Registry<PlatformView>()

        registry.add(PlainContract.self, create: { _ in Stray() })

        XCTAssertNil(Self.view(of: PlainContract.nodeType, in: registry))
    }

    /// The core answers what the host realizes once the host has said it -
    /// an element, a property on it, an event it raises - and nothing it did
    /// not say.
    func testTheCoreAnswersWhatTheHostRealizes() {
        XCTAssertFalse(HostBoundary.realizes(LampContract.self), "nothing is realized before the host says")

        HostBoundary.setRealization(Self.lamps().realization)

        XCTAssertTrue(HostBoundary.realizes(LampContract.self))
        XCTAssertFalse(HostBoundary.realizes(TextContract.self))
        XCTAssertTrue(HostBoundary.realizes(LampContract.signal))
        XCTAssertTrue(HostBoundary.realizes(LampContract.lampTapped))
        XCTAssertFalse(HostBoundary.realizes(LampContract.unrealized))
    }

    /// An element whose VIEW THE HOST MAKES takes its members and records what
    /// it realizes, while the registry makes nothing for it: the host's own arm
    /// makes that view, where making it needs machinery no contract describes -
    /// a scroll view's user transaction and the frames it asks the host for.
    func testAnElementTheHostMakesTakesItsMembersAndMakesNoView() {
        let registry = Registry<PlatformView>()

        registry.add(LampContract.self, madeByHost: LampView.self) { lamp in
            lamp.property(LampContract.signal) { view, signal in view.signal = signal }
        }

        XCTAssertNil(
            Self.view(of: LampContract.nodeType, in: registry),
            "the host makes this view, so the registry makes none for it")
        XCTAssertTrue(
            registry.realization.elements.contains(LampContract.nodeType),
            "the host realizes the element whoever makes its view")
        XCTAssertTrue(registry.realization.members.contains(
            HostRealizedMember(element: LampContract.name, owner: LampContract.name, member: "signal")))

        let view = LampView()
        let signal = LampContract.signal.token
        let applied = registry.apply(
            [signal], to: view, of: LampContract.nodeType, reading: { _ in 2.memberValue })

        XCTAssertEqual(view.signal, 2, "the registration applies to the view the host made")
        XCTAssertEqual(applied, [signal])
    }

    /// What the registrations realize is worked out once, and again after each registration: a host says it at
    /// each start, and one registered later is in what it says next.
    func testARegistrationAfterTheRealizationWasAskedIsInTheNext() {
        let registry = Registry<PlatformView>()
        registry.add(LampContract.self, madeByHost: LampView.self) { lamp in
            lamp.property(LampContract.signal) { view, signal in view.signal = signal }
        }
        XCTAssertFalse(registry.realization.members.contains {
            $0.element == LampContract.nodeType && $0.member == VisualElementContract.opacity.token.key
        })

        registry.everyElementRealizes(VisualElementContract.opacity)

        XCTAssertTrue(registry.realization.members.contains(
            HostRealizedMember(element: LampContract.name, owner: VisualElementContract.name, member: "opacity")))
    }

    /// Children a view draws itself are realized: their element, and of their members what the registration names
    /// - a member of a contract the child does not wear is left out - and the registry says whose they are.
    func testChildrenAViewDrawsAreRealizedWithTheMembersNamed() {
        let registry = Self.lampsWithBulbs()
        let realization = registry.realization

        XCTAssertEqual(registry.childTypes(of: LampContract.nodeType), [BulbContract.nodeType])
        XCTAssertEqual(registry.childTypes(of: PlainContract.nodeType), [])
        XCTAssertTrue(realization.elements.contains(BulbContract.nodeType))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: BulbContract.name, owner: BulbContract.name, member: "color")))
        XCTAssertTrue(realization.members.contains(
            HostRealizedMember(element: BulbContract.name, owner: BulbContract.name, member: "bulbTapped")))
        XCTAssertFalse(realization.members.contains { $0.element == BulbContract.nodeType && $0.member.name == "signal" })
    }

    /// The view is handed its children in order, each value typed by member, each event raised on the child it
    /// came from; the same child is the same element every time.
    func testTheViewIsHandedItsChildrenTypedAndRaisingOnThemselves() throws {
        let registry = Self.lampsWithBulbs()
        let view = try Self.lamp(registry)
        let told = Told()
        let red = HostChild(
            reading: { $0 == BulbContract.color.token ? .string("red") : nil },
            sending: { event, _ in told.events.append("red \(event.name)") },
            reporting: { _, _, _ in })
        let blue = HostChild(
            reading: { $0 == BulbContract.color.token ? .string("blue") : nil },
            sending: { event, _ in told.events.append("blue \(event.name)") },
            reporting: { _, _, _ in })

        registry.applyChildren(to: view, of: LampContract.nodeType) { $0 == BulbContract.nodeType ? [red, blue] : [] }
        let first = view.bulbs
        view.bulbs[1].reports.raise(BulbContract.bulbTapped)
        registry.applyChildren(to: view, of: LampContract.nodeType) { $0 == BulbContract.nodeType ? [blue] : [] }

        XCTAssertEqual(first.map { $0.value(BulbContract.color) }, ["red", "blue"])
        XCTAssertEqual(told.events, ["blue Test.Bulb.bulbTapped"])
        XCTAssertEqual(view.bulbs, [first[1]], "the same child is the same element")
        XCTAssertEqual(view.handed, 2)
    }

    // MARK: - Support

    /// The lamps' registry, its view drawing the bulbs among its children - and a member of a contract a bulb does
    /// not wear, which is left out.
    private static func lampsWithBulbs() -> Registry<PlatformView> {
        let registry = Registry<PlatformView>()

        registry.add(LampContract.self, create: { _ in LampView() }) { lamp in
            lamp.children(
                BulbContract.self, properties: BulbContract.color, LampContract.signal, events: BulbContract.bulbTapped
            ) { view, bulbs in
                view.bulbs = bulbs
                view.handed += 1
            }
        }

        return registry
    }

    /// A registry realizing the lamp: its signal and the opacity it wears one
    /// at a time, its caption and emphasis whole, the lamp tap it raises, the
    /// signal its user dials - and a member of a contract it does not wear,
    /// which the registry refuses.
    private static func lamps() -> Registry<PlatformView> {
        let registry = Registry<PlatformView>()

        registry.add(LampContract.self, create: { reports in
            let lamp = LampView()
            lamp.tapped = { index in reports.raise(LampContract.lampTapped, index) }
            lamp.dialed = { signal in
                reports.report(LampContract.signal, signal, as: LampContract.signalChanged)
            }
            lamp.tuned = { level in
                reports.report(DialContract.setting, level, as: DialContract.settingChanged)
            }
            lamp.strayed = { level in
                reports.report(StrayDialContract.setting, level, as: StrayDialContract.settingChanged)
            }
            lamp.settled = { reports.raise(DialContract.settled) }
            lamp.straySettled = { reports.raise(StrayDialContract.settled) }
            return lamp
        }, members: { lamp in
            lamp.property(LampContract.signal) { view, signal in view.signal = signal }
            lamp.property(VisualElementContract.opacity) { view, opacity in view.opacity = opacity }
            lamp.property(TextContract.maximumLines) { _, _ in }
            lamp.applies(LampContract.caption, LampContract.emphasis) { view, values in
                view.caption = (values[LampContract.caption] ?? "")
                    + (values[LampContract.emphasis] == true ? "!" : "")
                view.captions += 1
            }
            lamp.declares(LampContract.lampTapped)
        })

        return registry
    }

    /// A view of `type`, its reports written into `told`.
    private static func view(
        of type: NodeType, in registry: Registry<PlatformView>, told: Told = Told()
    ) -> PlatformView? {
        registry.makeView(
            for: type,
            sending: { event, values in told.events.append("\(event.name) \(values)") },
            reporting: { property, event, value in
                told.values.append("\(property.name) \(event?.name ?? "none") \(value)")
            })
    }

    /// The lamp's view, made by its registration.
    private static func lamp(_ registry: Registry<PlatformView>) throws -> LampView {
        try XCTUnwrap(view(of: LampContract.nodeType, in: registry) as? LampView)
    }

    /// Puts what changed on the lamp's view, the element's current values
    /// being `values`.
    @discardableResult
    private static func apply(
        _ values: [PropertyKey: MemberValue], changed: Set<PropertyKey>, to view: LampView, in registry: Registry<PlatformView>
    ) -> Set<PropertyKey> {
        registry.apply(changed, to: view, of: LampContract.nodeType, reading: { values[$0] })
    }
}

/// A tier the lamp wears: a value and the change it reports, declared apart
/// from the element itself - as a field's words and its text change are.
private enum DialContract: Tier {
    static let name = "TestDial"

    static let setting = ElementProperty<Self, Double>("setting")
    static let settingChanged = ElementEvent<Self, Double>("settingChanged")
    static let settled = ElementEvent<Self, Void>("settled")

    static let members: [any ContractMember] = [setting, settingChanged, settled]
}

/// The same shape, worn by nothing here.
private enum StrayDialContract: Tier {
    static let name = "StrayDial"

    static let setting = ElementProperty<Self, Double>("setting")
    static let settingChanged = ElementEvent<Self, Double>("settingChanged")
    static let settled = ElementEvent<Self, Void>("settled")

    static let members: [any ContractMember] = [setting, settingChanged, settled]
}

/// An element a host realizes, declared the way an application declares its
/// own.
private enum LampContract: ElementContract {
    static let nodeType: NodeType = "Test.RegisteredLamp"
    static let tiers: [any Tier.Type] = [ViewContract.self, DialContract.self]

    static let signal = ElementProperty<Self, Int>("signal")
    static let caption = ElementProperty<Self, String>("caption")
    static let emphasis = ElementProperty<Self, Bool>("emphasis")
    static let unrealized = ElementProperty<Self, Bool>("unrealized")
    static let lampTapped = ElementEvent<Self, Int>("lampTapped")
    static let signalChanged = ElementEvent<Self, Int>("signalChanged")

    static let members: [any ContractMember] = [signal, caption, emphasis, unrealized, lampTapped, signalChanged]
}

/// A child the lamp's view draws itself, wearing no tier - as a map's marker.
private enum BulbContract: ElementContract {
    static let nodeType: NodeType = "Test.Bulb"

    static let color = ElementProperty<Self, String>("color")
    static let bulbTapped = ElementEvent<Self, Void>("bulbTapped")

    static let members: [any ContractMember] = [color, bulbTapped]
}

/// An element wearing no tier.
private enum PlainContract: ElementContract {
    static let nodeType: NodeType = "Test.Plain"

    static let members: [any ContractMember] = []
}
