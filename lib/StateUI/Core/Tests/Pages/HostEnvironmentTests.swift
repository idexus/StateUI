// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The STANDARD ENVIRONMENT: the host's providers, seeded into every walk's
// scope and written through `HostBoundary`'s setters.
//
// The mechanism is the providers, StandardEnvironment.swift, the seeding in
// Differ.swift and `Node.built`, and the setters in HostBoundary.swift. The
// promises pinned here:
//
//   - a view resolves a standard provider with NOTHING provided anywhere;
//   - a host's report rebuilds exactly the views that read the changed
//     provider;
//   - an app's own `.environment(fake)` is nearer and wins;
//   - the APPLICATION's slots are filled from the same scope;
//   - every report lands whole, each field on the provider's property.

import XCTest
@_spi(Host) @testable import StateUI

/// Reads the battery - the view a report should rebuild.
private struct BatteryLabel: View {
    @Environment(\.device) var device

    var body: some View {
        AnyView(node: label("\(device.battery.chargeLevel.map { "\(Int($0 * 100))%" } ?? "no charge") \(device.battery.state)"))
    }
}

/// Reads the display through a COMPUTED PROPERTY used as a MODIFIER'S
/// ARGUMENT, inside a container's builder - which is the shape a page's own
/// heading is written in, and a different one from reading a provider
/// straight into a label.
private struct Heading: View {
    @Environment(\.device) var device

    /// Whether the heading fits - the question a page asks of the screen.
    var fits: Bool { device.display.orientation != .landscape }

    var body: some View {
        AnyView(node: label(fits ? "fits" : "too wide"))
    }
}

/// Reads nothing of the environment - the view a report must leave alone.
private struct Bystander: View {
    let builds: Builds

    var body: some View {
        builds.count += 1
        return AnyView(node: label("still"))
    }
}

/// Counts how often a body ran - a class, so the Mirror walk leaves it alone.
private final class Builds {
    var count = 0
}

/// The shape of an application: not a view, built outside any walk, so
/// nothing ever fills its slots - the unfilled-slot fallback is what answers.
@MainActor
private struct AppShaped {
    @Environment(\.device) var device
    @Environment(\.application) var application
}

@MainActor
final class HostEnvironmentTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
    }

    /// WHAT THE HOST HAS NOT SAID IS NONE: a battery's charge and a screen's numbers start as nil - never a number
    /// that reads as a fact - and so does a charge where no battery stands.
    func testWhatTheHostHasNotSaidIsNone() {
        XCTAssertNil(Battery().chargeLevel)
        XCTAssertNil(UserLocale().language)
        let display = DeviceDisplay()
        XCTAssertEqual([display.width, display.height, display.density, display.refreshRate], [nil, nil, nil, nil])

        HostBoundary.setBatteryInfo(HostBatteryInfo(
            chargeLevel: nil, state: .notPresent, powerSource: .ac, energySaver: .off))
        XCTAssertNil(StandardEnvironment.device.battery.chargeLevel)
    }

    override func tearDown() async throws {
        // The providers are process-wide on purpose, so every mutation here
        // is put back - a later test reading the headless defaults must find
        // them.
        StandardEnvironment.device.battery.chargeLevel = nil
        StandardEnvironment.device.battery.state = .unknown
        StandardEnvironment.device.battery.powerSource = .unknown
        StandardEnvironment.device.battery.energySaver = .unknown
        StandardEnvironment.device.connectivity.networkAccess = .unknown
        StandardEnvironment.device.connectivity.transports = []
        StandardEnvironment.device.info.formFactor = .unknown
        StandardEnvironment.device.info.platform = ""
        StandardEnvironment.device.info.model = ""
        StandardEnvironment.device.info.manufacturer = ""
        StandardEnvironment.device.info.name = ""
        StandardEnvironment.device.info.platformVersion = ""
        StandardEnvironment.device.info.isVirtual = nil
        StandardEnvironment.application.info.name = ""
        StandardEnvironment.application.info.packageName = ""
        StandardEnvironment.application.info.version = ""
        StandardEnvironment.application.info.build = ""
        StandardEnvironment.application.info.theme = .light
        StandardEnvironment.application.phase = .active

        // Display providers are process-wide. Restore every field so a later
        // test starts from the headless environment rather than this test's
        // screen.
        StandardEnvironment.device.display.width = nil
        StandardEnvironment.device.display.height = nil
        StandardEnvironment.device.display.density = nil
        StandardEnvironment.device.display.orientation = .unknown
        StandardEnvironment.device.display.rotation = .unknown
        StandardEnvironment.device.display.refreshRate = nil
        StandardEnvironment.locale.language = nil
        StandardEnvironment.locale.timeZone = nil
        StandardEnvironment.locale.uses24HourClock = false
        StandardEnvironment.locale.firstDayOfWeek = .sunday
        StandardEnvironment.locale.isMetric = true
        StandardEnvironment.locale.writingDirection = .leftToRight
        Renderer.shared.clearInvalidation()
    }

    private var changed: Set<ObjectIdentifier> { Renderer.shared.pendingChanges }

    // MARK: - Resolution

    func testAStandardProviderResolvesWithNothingProvided() {
        let renders = Renders()

        let patch = renders.render(stack([BatteryLabel().node], id: "root"))

        XCTAssertEqual(
            patch.child(.numbered(1))?.properties["text"], .string("no charge unknown"),
            "the headless defaults - nothing was provided anywhere")
    }

    func testAHostReportRebuildsExactlyTheReader() {
        let renders = Renders()
        let builds = Builds()

        renders.render(stack([
            BatteryLabel().node,
            Bystander(builds: builds).node,
        ], id: "root"))
        XCTAssertEqual(builds.count, 1)

        HostBoundary.setBatteryInfo(HostBatteryInfo(
            chargeLevel: 0.87, state: .charging, powerSource: .ac, energySaver: .on))

        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(
            patch.child(.numbered(1))?.properties["text"], .string("87% charging"))
        XCTAssertEqual(builds.count, 1, "a view that reads no battery is left alone")
    }

    /// A report that says again what the host said changes no state and asks for no render: a platform
    /// that reports on every tick of its battery or its network costs nothing between real changes.
    func testAReportThatChangesNothingAsksForNoRender() {
        let renders = Renders()
        renders.render(stack([BatteryLabel().node], id: "root"))
        let battery = HostBatteryInfo(chargeLevel: 0.5, state: .charging, powerSource: .usb, energySaver: .off)
        let network = HostConnectivityInfo(networkAccess: .internet, transports: [.wifi])
        let locale = HostUserLocale(
            language: "ar-EG", timeZone: "Africa/Cairo", uses24HourClock: false,
            firstDayOfWeek: .saturday, isMetric: true, writingDirection: .rightToLeft)
        HostBoundary.setBatteryInfo(battery)
        HostBoundary.setConnectivityInfo(network)
        HostBoundary.setUserLocale(locale)
        renders.revisit(changed: changed)
        Renderer.shared.clearInvalidation()

        HostBoundary.setBatteryInfo(battery)
        HostBoundary.setConnectivityInfo(network)
        HostBoundary.setUserLocale(locale)

        XCTAssertTrue(changed.isEmpty, "\(changed.count) states written with what they held")
        XCTAssertFalse(HostBoundary.needsRender)
    }

    /// A page decides whether its heading fits from the screen's orientation,
    /// and a turn of the device has to reach it - through a computed property
    /// read as a modifier's argument, which is where a page asks.
    func testAReportReachesAReaderBehindAComputedProperty() {
        let renders = Renders()

        let first = renders.render(stack([Heading().node], id: "root"))

        XCTAssertEqual(
            first.child(.numbered(1))?.properties["text"], .string("fits"),
            "the headless default is not landscape")

        HostBoundary.setDisplayInfo(HostDisplayInfo(
            width: 2400, height: 1080, density: 3,
            orientation: .landscape, rotation: .quarter, refreshRate: 60))

        XCTAssertEqual(
            StandardEnvironment.device.display.orientation, .landscape,
            "the provider took the report")

        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(
            patch.child(.numbered(1))?.properties["text"], .string("too wide"),
            "the heading learned it no longer fits")
    }

    func testAFakeProvidedNearerWins() {
        let renders = Renders()
        let fake = Device()
        fake.battery.chargeLevel = 0.07
        fake.battery.state = .discharging

        Renderer.shared.clearInvalidation()
        let patch = renders.render(
            stack([BatteryLabel().environment(fake).node], id: "root"))

        XCTAssertEqual(
            patch.child(.numbered(1))?.properties["text"], .string("7% discharging"),
            "an app's own .environment() is nearer than the seed and wins")
    }

    func testTheStructuralBuiltResolvesTheStandardProviders() {
        let tree = stack([BatteryLabel().node], id: "root").built

        XCTAssertEqual(tree.children[0].properties[.text], .string("no charge unknown"))
    }

    func testAnUnfilledSlotOfAStandardTypeAnswersTheProvider() {
        let app = AppShaped()

        XCTAssertTrue(app.device === StandardEnvironment.device,
                      "the application resolves the very objects the views do")
        XCTAssertTrue(app.application === StandardEnvironment.application)
    }

    // MARK: - The phase

    func testTheApplicationPhaseFollowsTheHost() {
        XCTAssertEqual(StandardEnvironment.application.phase, .active)

        HostBoundary.setApplicationPhase(.background)
        XCTAssertEqual(StandardEnvironment.application.phase, .background)

        HostBoundary.setApplicationPhase(.inactive)
        XCTAssertEqual(StandardEnvironment.application.phase, .inactive)
    }

    func testEachFactNamesAndInvalidatesOnlyItsOwnReaders() {
        let battery = Battery()
        let (_, chargeReads) = ReadScope.collect { battery.chargeLevel }
        let (_, stateReads) = ReadScope.collect { battery.state }
        XCTAssertEqual(chargeReads.count, 1)
        XCTAssertEqual(stateReads.count, 1)
        XCTAssertTrue(chargeReads.isDisjoint(with: stateReads))
        let reads = chargeReads.union(stateReads)
        Renderer.shared.reading(reads)
        defer { Renderer.shared.unreading(reads) }
        Renderer.shared.clearInvalidation()

        battery.chargeLevel = 0.5
        XCTAssertEqual(Renderer.shared.pendingChanges, chargeReads)
        XCTAssertEqual(Renderer.shared.pendingWrites.values.map { BuildScope.name(of: $0) }, ["chargeLevel"])
        Renderer.shared.clearInvalidation()

        battery.state = .charging
        XCTAssertEqual(Renderer.shared.pendingChanges, stateReads)
        XCTAssertEqual(Renderer.shared.pendingWrites.values.map { BuildScope.name(of: $0) }, ["state"])
    }

    func testSamplingTheThemeCreatesNoReader() {
        let (theme, reads) = ReadScope.collect { ThemeInForce.current }
        XCTAssertTrue(reads.isEmpty)
        XCTAssertEqual(theme.theme, StandardEnvironment.application.info.theme)
        XCTAssertEqual(theme.accent, StandardEnvironment.application.info.accentColor)
    }

    // MARK: - The provider schema

    /// Every report lands whole: each field on the provider's property of the
    /// same name. Naming every public provider property here makes a rename or
    /// a shape change an explicit contract change instead of following one
    /// platform API.
    func testEveryReportLandsOnItsProvidersProperties() {
        HostBoundary.setBatteryInfo(HostBatteryInfo(
            chargeLevel: 0.42, state: .discharging, powerSource: .battery, energySaver: .off))
        XCTAssertEqual(StandardEnvironment.device.battery.chargeLevel, 0.42)
        XCTAssertEqual(StandardEnvironment.device.battery.state, .discharging)
        XCTAssertEqual(StandardEnvironment.device.battery.powerSource, .battery)
        XCTAssertEqual(StandardEnvironment.device.battery.energySaver, .off)

        HostBoundary.setAccessibilityInfo(HostAccessibilityInfo(
            reducesMotion: true, prefersHigherContrast: true, isScreenReaderOn: true, textScale: 1.3))
        XCTAssertTrue(StandardEnvironment.device.accessibility.reducesMotion)
        XCTAssertTrue(StandardEnvironment.device.accessibility.prefersHigherContrast)
        XCTAssertTrue(StandardEnvironment.device.accessibility.isScreenReaderOn)
        XCTAssertEqual(StandardEnvironment.device.accessibility.textScale, 1.3)
        HostBoundary.setAccessibilityInfo(HostAccessibilityInfo(
            reducesMotion: false, prefersHigherContrast: false, isScreenReaderOn: false, textScale: 1))

        HostBoundary.setConnectivityInfo(HostConnectivityInfo(
            networkAccess: .constrainedInternet, transports: [.wifi, .ethernet]))
        XCTAssertEqual(StandardEnvironment.device.connectivity.networkAccess, .constrainedInternet)
        XCTAssertEqual(StandardEnvironment.device.connectivity.transports, [.wifi, .ethernet])

        HostBoundary.setDisplayInfo(HostDisplayInfo(
            width: 2_400, height: 1_080, density: 2,
            orientation: .landscape, rotation: .half, refreshRate: 120))
        XCTAssertEqual(StandardEnvironment.device.display.width, 2_400)
        XCTAssertEqual(StandardEnvironment.device.display.height, 1_080)
        XCTAssertEqual(StandardEnvironment.device.display.density, 2)
        XCTAssertEqual(StandardEnvironment.device.display.orientation, .landscape)
        XCTAssertEqual(StandardEnvironment.device.display.rotation, .half)
        XCTAssertEqual(StandardEnvironment.device.display.refreshRate, 120)

        HostBoundary.setUserLocale(HostUserLocale(
            language: "pl-PL", timeZone: "Europe/Warsaw",
            uses24HourClock: true, firstDayOfWeek: .monday, isMetric: true, writingDirection: .rightToLeft))
        XCTAssertEqual(StandardEnvironment.locale.language, "pl-PL")
        XCTAssertEqual(StandardEnvironment.locale.language?.region, "PL")
        XCTAssertEqual(StandardEnvironment.locale.timeZone, "Europe/Warsaw")

        HostBoundary.setUserLocale(HostUserLocale(
            language: "pl-PL", timeZone: nil,
            uses24HourClock: true, firstDayOfWeek: .monday, isMetric: true, writingDirection: .rightToLeft))
        XCTAssertNil(StandardEnvironment.locale.timeZone, "a zone the host has not said is none, never an empty name")
        XCTAssertTrue(StandardEnvironment.locale.uses24HourClock)
        XCTAssertEqual(StandardEnvironment.locale.firstDayOfWeek, .monday)
        XCTAssertTrue(StandardEnvironment.locale.isMetric)
        XCTAssertEqual(StandardEnvironment.locale.writingDirection, .rightToLeft)

        HostBoundary.setDeviceInfo(HostDeviceInfo(
            formFactor: .desktop, platform: "macOS", model: "Mac14,9", manufacturer: "Apple",
            name: "Studio", platformVersion: "26.0", isVirtual: false))
        XCTAssertEqual(StandardEnvironment.device.info.formFactor, .desktop)
        XCTAssertEqual(StandardEnvironment.device.info.platform, "macOS")
        XCTAssertEqual(StandardEnvironment.device.info.model, "Mac14,9")
        XCTAssertEqual(StandardEnvironment.device.info.manufacturer, "Apple")
        XCTAssertEqual(StandardEnvironment.device.info.name, "Studio")
        XCTAssertEqual(StandardEnvironment.device.info.platformVersion, "26.0")
        XCTAssertEqual(StandardEnvironment.device.info.isVirtual, false)

        HostBoundary.setApplicationInfo(HostApplicationInfo(
            name: "Gallery", packageName: "com.example.gallery", version: "1.2", build: "34"))
        HostBoundary.setTheme(.dark)
        XCTAssertEqual(StandardEnvironment.application.info.name, "Gallery")
        XCTAssertEqual(StandardEnvironment.application.info.packageName, "com.example.gallery")
        XCTAssertEqual(StandardEnvironment.application.info.version, "1.2")
        XCTAssertEqual(StandardEnvironment.application.info.build, "34")
        XCTAssertEqual(StandardEnvironment.application.info.theme, .dark)

        HostBoundary.setApplicationPhase(.inactive)
        XCTAssertEqual(StandardEnvironment.application.phase, .inactive)
    }

    func testSupportIsForTheDeclaredTypeKindAndReceiver() {
        let device = Device()
        HostBoundary.setRealization(HostRealization(
            elements: ["Text", "Slider", "Button"],
            members: [
                HostRealizedMember(element: "Text", owner: "Text", member: "maximumLines"),
                HostRealizedMember(element: "Text", owner: "TextElement", member: "text"),
            ]))
        defer {
            HostBoundary.setRegister(nil)
            HostBoundary.setRealization(HostRealization())
        }
        let heard = WindowDiagnostics()
        heard.observing {
            XCTAssertTrue(device.honors(TextContract.maximumLines))
            XCTAssertTrue(device.honors(TextElementContract.text, on: TextContract.self))
            XCTAssertFalse(device.honors(TextElementContract.text, on: ButtonContract.self))
            XCTAssertFalse(device.honors(TextElementContract.text, on: SliderContract.self))
            XCTAssertFalse(device.honors(ElementProperty<TextContract, String>("maximumLines")))
            XCTAssertFalse(device.honors(ElementEvent<TextContract, Void>("maximumLines")))
            XCTAssertFalse(device.honors(ElementAct<TextContract, Void, Void>("maximumLines")))
            HostBoundary.setRegister(HostRegister(records: [
                .complete(TextElementContract.text, on: TextContract.self),
            ]))
            XCTAssertTrue(device.honors(TextElementContract.text, on: TextContract.self))
            XCTAssertFalse(device.honors(ElementProperty<TextElementContract, Int>("text"), on: TextContract.self))
            XCTAssertFalse(device.honors(ElementEvent<TextElementContract, String>("text"), on: TextContract.self))
        }
        XCTAssertTrue(heard.complaints.isEmpty)
    }

    /// The device says whether the platform honors a member - a property, an event, an act: what its host
    /// realizes, and nothing it leaves out.
    func testTheDeviceSaysWhatThePlatformHonors() {
        HostBoundary.setRealization(HostRealization(
            elements: ["Picker", "Map"],
            members: [
                HostRealizedMember(element: "Picker", owner: "PopupElement", member: "isOpen"),
                HostRealizedMember(element: "Map", owner: "Map", member: "moveToRegion"),
            ]))
        defer { HostBoundary.setRealization(HostRealization()) }
        let device = Device()

        XCTAssertTrue(device.honors(PopupElementContract.isOpen))
        XCTAssertFalse(device.honors(PlaceholderElementContract.placeholder), "a member its host leaves out")
        XCTAssertFalse(device.honors(PopupElementContract.opened), "an event its host raises not")
        XCTAssertTrue(device.honors(MapContract.moveToRegion), "an act its host performs")
        XCTAssertFalse(device.honors(WebViewContract.goBack), "and one it does not")
    }

    /// A member one form of an element never has is honored on the element - its other form has it - and by the
    /// tier: a form's record says nothing of the element as a whole.
    func testTheDeviceHonorsAMemberOneFormHasNot() {
        HostBoundary.setRealization(HostRealization(
            elements: ["Toggle"],
            members: [HostRealizedMember(element: "Toggle", owner: "TintElement", member: "tint")]))
        HostBoundary.setRegister(HostRegister(records: [
            .notPlanned(TintElementContract.tint, where: ToggleContract.kind, is: .switch, reason: "The accent."),
        ]).and([.complete(TintElementContract.tint, on: ToggleContract.self)]))
        defer {
            HostBoundary.setRegister(nil)
            HostBoundary.setRealization(HostRealization())
        }
        let device = Device()

        XCTAssertTrue(device.honors(TintElementContract.tint, on: ToggleContract.self), "the check box takes it")
        XCTAssertTrue(device.honors(TintElementContract.tint), "honored by the tier")
    }

    /// A tier's member is honored element by element: one wearer realizes it, another's family never has it.
    func testTheDeviceSaysWhatThePlatformHonorsOnOneElement() {
        HostBoundary.setRealization(HostRealization(
            elements: ["Picker", "DatePicker"],
            members: [HostRealizedMember(element: "Picker", owner: "PopupElement", member: "isOpen")]))
        HostBoundary.setRegister(HostRegister(records: [
            .complete(PopupElementContract.isOpen, on: PickerContract.self),
            .notPlanned(PopupElementContract.isOpen, on: DatePickerContract.self, reason: "no calendar opens"),
        ]))
        defer {
            HostBoundary.setRegister(nil)
            HostBoundary.setRealization(HostRealization())
        }
        let device = Device()

        XCTAssertTrue(device.honors(PopupElementContract.isOpen, on: PickerContract.self))
        XCTAssertFalse(device.honors(PopupElementContract.isOpen, on: DatePickerContract.self), "never on its family")
        XCTAssertTrue(device.honors(PopupElementContract.isOpen), "honored by the tier, on one wearer at least")
    }

    /// Where the host hands its register, the register answers - what the platform contract shows: a member the
    /// host judges its family never has is not honored, though its runtime registered it.
    func testTheDeviceAnswersFromTheHostsRegister() {
        HostBoundary.setRealization(HostRealization(
            elements: ["Picker"],
            members: [HostRealizedMember(element: "Picker", owner: "VisualElement", member: "tooltip")]))
        HostBoundary.setRegister(HostRegister(records: [
            .notPlanned(VisualElementContract.tooltip, reason: "no pointer"),
            .partial(PopupElementContract.isOpen, missing: "its closing"),
        ]))
        defer {
            HostBoundary.setRegister(nil)
            HostBoundary.setRealization(HostRealization())
        }
        let device = Device()

        XCTAssertFalse(device.honors(VisualElementContract.tooltip), "never on this family")
        XCTAssertTrue(device.honors(PopupElementContract.isOpen), "in part")
        XCTAssertFalse(device.honors(PlaceholderElementContract.placeholder), "said nowhere")
    }

    /// An element the host leaves to the application is honored as the application registers it: the members its own
    /// control takes, and none where it registers nothing.
    func testTheDeviceHonorsWhatTheApplicationRegistersItself() {
        HostBoundary.setRegister(HostRegister(records: [.complete(TextElementContract.text)], byApplication: [MapContract.self]))
        defer {
            HostBoundary.setRegister(nil)
            HostBoundary.setRealization(HostRealization())
        }
        let device = Device()

        HostBoundary.setRealization(HostRealization(elements: ["Text"], members: []))
        XCTAssertFalse(device.honors(MapContract.region), "the application registers no map")

        HostBoundary.setRealization(HostRealization(
            elements: ["Text", "Map"],
            members: [
                HostRealizedMember(element: "Map", owner: "Map", member: "region"),
                HostRealizedMember(element: "Map", owner: "VisualElement", member: "tooltip"),
            ]))
        XCTAssertTrue(device.honors(MapContract.region), "its own map takes a region")
        XCTAssertFalse(device.honors(MapContract.showsTraffic), "and leaves the traffic out")
        XCTAssertTrue(device.honors(VisualElementContract.tooltip, on: MapContract.self), "a tier's member on it")
    }

    /// A tier's member the register records element by element - realized on one wearer, never on another - is
    /// honored in part: the device answers as it did before the register came.
    func testTheDeviceHonorsATierMemberSomeElementsRealize() {
        HostBoundary.setRealization(HostRealization(
            elements: ["Slider", "Toggle"],
            members: [HostRealizedMember(element: "Slider", owner: "TintElement", member: "tint")]))
        let device = Device()
        XCTAssertTrue(device.honors(TintElementContract.tint), "before the register")

        HostBoundary.setRegister(HostRegister(records: [
            .complete(TintElementContract.tint, on: SliderContract.self),
            .notPlanned(TintElementContract.tint, on: ToggleContract.self, reason: "no tint"),
        ]))
        defer {
            HostBoundary.setRegister(nil)
            HostBoundary.setRealization(HostRealization())
        }

        XCTAssertTrue(device.honors(TintElementContract.tint), "after it, the same answer")
    }
}
