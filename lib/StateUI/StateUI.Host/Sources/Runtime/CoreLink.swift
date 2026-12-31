// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A runtime's one line to the running StateUI core; nothing else in a runtime calls it.
/// Design: docs/design/host/runtime.md#core-link
@_spi(Host) @MainActor public struct CoreLink {
    /// The line to the core running in this process.
    public nonisolated init() {}

    // MARK: - Rendering

    /// Whether state changed since the last render.
    public var needsRender: Bool { HostBoundary.needsRender }

    /// Builds the patch against the generation the runtime holds.
    public func render(baseline: Int32) -> HostRender {
        HostBoundary.render(baseline: baseline)
    }

    // MARK: - The inspector

    /// The way the user's language is written, as the host last reported it.
    public var languageDirection: LayoutDirection { HostBoundary.languageDirection }

    /// Whether an inspector records.
    var inspecting: Bool { HostBoundary.inspecting }

    /// Every pass reported on since the last take, as text; the first take starts the recording for good.
    func takeInspectionLog() -> String { HostBoundary.takeInspectionLog() }

    /// Tells the inspector what applying the message of `generation` cost: every scene's part by its key, then the
    /// whole.
    func inspected(_ tally: ApplyTally, generation: Int32) {
        var scenes: [String: Double] = [:]
        for (scene, spent) in tally.scenes {
            if case .named(let name) = scene { scenes[name] = ApplyTally.micros(spent) }
        }
        HostBoundary.inspected(
            generation: generation, scenes: scenes, apply: ApplyTally.micros(ContinuousClock.now - tally.began),
            nodes: tally.nodes, made: tally.made)
    }

    // MARK: - The display cycle

    /// Whether any state or engine waits for a display cycle.
    public var cyclesPending: Bool { HostBoundary.cyclesPending }

    /// Whether a cycle waits on something a turn answers at once, an engine going on of its own aside.
    public var cyclesAsked: Bool { HostBoundary.cyclesAsked }

    /// A runtime brought its frame clock: the cycles' time starts over on it.
    public func clockStarted() { HostBoundary.clockStarted() }

    /// What this process's renders came to - the tally a runtime prints to count leaks.
    public var tally: HostTally { HostBoundary.tally }

    /// A view shows `value` for a property the application reads of it.
    public func shown(_ value: MemberValue, of property: PropertyKey, at place: [ElementID]) {
        HostBoundary.shown(value, of: property, at: place)
    }

    /// Whether a sample changed whose readings wait for this frame to be shown.
    public var readingsWait: Bool { HostBoundary.readingsWait }

    /// The frame at `now` is shown: the core takes the readings of what it shows, and answers the earliest time
    /// one held back by its cadence still waits for.
    public func frameApplied(at now: Double) -> Double? {
        HostBoundary.frameApplied(at: now)
    }

    /// Runs the display's cycle at `now` and returns what it published; a `settling` one is a round of the frame
    /// the last cycle worked out, in which only what was asked runs.
    public func cycle(now: Double, reducesMotion: Bool, settling: Bool = false) -> HostCycleResult {
        HostBoundary.cycle(now: now, reducesMotion: reducesMotion, settling: settling)
    }

    /// Tells the core how to find, for a scene's window named by key, the close handlers its visible pages answer
    /// with, from the front.
    public func readVisibleCloseHandlers(_ read: @escaping (String, String) -> [Int32]?) {
        HostBoundary.visibleCloseHandlers = read
    }

    /// Says, once a process, what an application does that the host layer cannot serve as written - under `code`,
    /// where the complaint has one.
    public func complain(_ message: String, code: Complaint.Code? = nil) {
        HostBoundary.complain(message, code: code)
    }

    /// The law the number on `lane` of the state `number` comes to rest under where nothing names one.
    public func restingLaw(of number: Int32, lane: Int) -> MotionLaw? {
        HostBoundary.restingLaw(of: number, lane: lane)
    }

    /// Whether an engine of the application's animates the state `number`.
    public func engineAnimates(_ number: Int32) -> Bool {
        HostBoundary.engineAnimates(number)
    }

    /// The presentation changes made whose render is still to come.
    var changesToCome: [HostPresentationChange] { HostBoundary.changesToCome }

    /// The movement an engine of the application's makes of the state `number`; nil where none animates it.
    public func engineMovement(of number: Int32) -> (sent: Int, ended: HostMotionResult?)? {
        HostBoundary.engineMovement(of: number)
    }

    /// The complete image of an attached state.
    public func value(for attachment: HostStateAttachment) -> CarriedForm? {
        HostBoundary.value(for: attachment)
    }

    /// Reports a complete text, plain value or feed, and who made it: the user, or the platform measuring.
    @discardableResult
    public func report(_ value: CarriedForm, through attachment: HostStateAttachment, origin: WriteOrigin) -> Bool {
        HostBoundary.report(value, through: attachment, origin: origin)
    }

    /// How many of the user's values the state numbered `state` refused so far: a report that moved it is no event.
    public func refusals(of state: Int32) -> Int { HostBoundary.refusals(of: state) }

    /// How many times what the state numbered `state` holds began anew.
    public func generation(of state: Int32) -> Int { HostBoundary.generation(of: state) }

    /// Whether the state numbered `state` hears the host now, its value no other model's since.
    public func hears(_ state: Int32) -> Bool { HostBoundary.hears(state) }

    /// Reports where a host-animated channel stands on the frame at `time`, and who moved it.
    @discardableResult
    public func report(
        _ standing: HostChannelLanes,
        updating groups: HostChannelLaneGroups,
        through attachment: HostStateAttachment,
        at time: Double,
        origin: WriteOrigin
    ) -> Bool {
        HostBoundary.report(standing, updating: groups, through: attachment, at: time, origin: origin)
    }

    /// Answers the caller awaiting a movement's end with how its run ended.
    @discardableResult
    public func complete(_ completion: Int, as result: HostMotionResult) -> Bool {
        HostBoundary.complete(completion, as: result)
    }

    /// Answers the caller awaiting a presentation change's application.
    @discardableResult
    public func answer(_ completion: Int, applied: Bool) -> Bool {
        HostBoundary.answer(completion, applied: applied)
    }

    /// Answers the caller awaiting a presentation change's end with how its movements ended.
    @discardableResult
    public func answer(_ completion: Int, settled result: PresentationResult) -> Bool {
        HostBoundary.answer(completion, settled: result)
    }

    // MARK: - Events, jobs and acts

    /// Reports a native event and runs its handler.
    @discardableResult
    public func dispatch(_ handler: Int32, payload: [MemberValue] = []) -> Bool {
        HostBoundary.dispatch(handler, payload: payload)
    }

    /// Reports a native event and says `ended` once every run its handler started has - at once where nobody
    /// handles it.
    @discardableResult
    public func dispatch(_ handler: Int32, payload: [MemberValue], ended: (@MainActor () -> Void)?) -> Bool {
        guard let ended else { return dispatch(handler, payload: payload) }

        let known = HostBoundary.dispatch(handler, payload: payload, ended: ended)
        if !known { ended() }
        return known
    }

    /// Claims the calling thread as the UI thread, whose jobs are `MainActor`'s - the host's start, before anything.
    public nonisolated func claimUIThread() { HostBoundary.claimUIThread() }

    /// Runs the jobs waiting on StateUI's UI executor.
    @discardableResult
    public func runJobs() -> Int { HostBoundary.runJobs() }

    /// Says how a turn is put on the UI thread's queue from any thread - for work the UI thread makes, and for a
    /// job queued from any thread. A host whose loop turns by itself says nothing; nil posts no more.
    public func postTurns(with post: (@Sendable () -> Void)?) { HostBoundary.postTurns(with: post) }

    /// Whether a turn has anything to do.
    public var wantsTurn: Bool { HostBoundary.wantsTurn }

    #if os(WASI)
    /// When the page is to call again, in milliseconds; nil with nothing to come.
    public var nextWake: Double? { HostBoundary.nextWake }
    #endif

    /// Takes the act calls queued since the previous pump.
    public func takeActCalls() -> [HostActCall] { HostBoundary.takeActCalls() }

    /// Answers a performed act call with the values it came to.
    @discardableResult
    public func reply(_ completion: Int, with values: [MemberValue]) -> Bool {
        HostBoundary.reply(completion, with: values)
    }

    /// Fails an act call this runtime could not perform.
    @discardableResult
    public func fail(_ completion: Int, reason: String) -> Bool {
        HostBoundary.fail(completion, reason: reason)
    }

    /// Ends an act call something later took over: its caller throws `CancellationError`.
    @discardableResult
    public func cancel(_ completion: Int) -> Bool {
        HostBoundary.cancel(completion)
    }

    /// Raises an application event no control raises, from any thread; its subscriptions hear it on the UI thread.
    public nonisolated func raise<Owner: ApplicationTier, each Value: HostRepresentable>(
        _ event: ElementEvent<Owner, (repeat each Value)>,
        _ value: repeat each Value
    ) {
        HostBoundary.raise(event, repeat each value)
    }

    /// Whether this runtime said it realizes `member`, on any element.
    public func realizes<Owner: Contract, Value>(_ member: ElementProperty<Owner, Value>) -> Bool {
        HostBoundary.realizes(member)
    }

    /// Tells the core what this runtime realizes before its first render: its registry's elements and members,
    /// and every element of the library's but those it names `unrealized`.
    /// Design: docs/design/core/contracts.md#unrealized-names
    public func setRealization(
        _ registry: HostRealization, unrealized: [any ElementContract.Type],
        register: @autoclosure @escaping () -> HostRegister? = nil
    ) {
        let library = Set(LibraryContracts.elements.map { $0.nodeType }).subtracting(unrealized.map { $0.nodeType })
        let realization = HostRealization(elements: library.union(registry.elements), members: registry.members)
        HostBoundary.setRealization(realization)
        if Self.told?.realization != realization { Self.told = (realization, nil) }
        HostBoundary.setRegister(Self.kept(register))
    }

    /// The register last built, and the realization it was told with: a host tells the same at every start - a
    /// test's every case - and building it costs, so it is built once a realization, when first asked.
    private static var told: (realization: HostRealization, register: HostRegister??)?

    /// The register kept for the realization told, else the one `register` builds, kept.
    private static func kept(_ register: () -> HostRegister?) -> HostRegister? {
        if let kept = told?.register { return kept }
        let built = register()
        told?.register = .some(built)
        return built
    }

    // MARK: - The application, its scenes and its kept values

    /// Reports the theme the system asks for; themed values resolve against the theme in force (`HostTheme`).
    public func setTheme(_ theme: Theme) {
        HostBoundary.setTheme(HostTheme.report(system: theme))
    }

    /// Reports the accent the platform draws in: the user's, or its own where the user chooses none.
    public func setAccentColor(_ color: Color) { HostBoundary.setAccentColor(HostAccent.report(system: color)) }

    /// The color the platform writes words in, in `theme`: what its own words stand in, unstyled.
    public func setTextColor(_ color: Color, for theme: Theme) { HostBoundary.setTextColor(color, for: theme) }

    /// Takes the application's accent its platform took, nil for none.
    public func holdAccentColor(_ accent: Color?) { HostBoundary.setAccentColor(HostAccent.hold(accent)) }

    /// Takes the theme the application holds, nil for the system's; themed values resolve against the theme in force.
    public func holdTheme(_ theme: Theme?) {
        HostBoundary.setTheme(HostTheme.hold(theme))
    }

    /// Reports the device the application runs on.
    public func setDeviceInfo(_ info: HostDeviceInfo) { HostBoundary.setDeviceInfo(info) }


    /// Reports the main display.
    public func setDisplayInfo(_ info: HostDisplayInfo) { HostBoundary.setDisplayInfo(info) }

    /// Reports the application's manifest.
    public func setApplicationInfo(_ info: HostApplicationInfo) {
        HostBoundary.setApplicationInfo(info)
    }

    /// The application's name, as the host reported it.
    public var applicationName: String { HostBoundary.applicationName }

    /// Reports the battery.
    public func setBatteryInfo(_ info: HostBatteryInfo) { HostBoundary.setBatteryInfo(info) }

    /// Reports the user's accessibility settings.
    public func setAccessibilityInfo(_ info: HostAccessibilityInfo) { HostBoundary.setAccessibilityInfo(info) }

    /// How many fields the host's reports have changed so far: a report repeating what stands leaves it.
    public var environmentChanges: Int { HostBoundary.environmentChanges }

    /// Reports the network.
    public func setConnectivityInfo(_ info: HostConnectivityInfo) {
        HostBoundary.setConnectivityInfo(info)
    }

    /// Reports the user's locale.
    public func setUserLocale(_ reported: HostUserLocale) { HostBoundary.setUserLocale(reported) }

    /// Takes the device's clock, which a picker of a `Date` asks.
    public func setLocalClock(_ clock: HostLocalClock) { HostBoundary.setLocalClock(clock) }

    /// What a window's chrome says of its own controls, in the system's language.
    public var chromeWords: ChromeWords { HostBoundary.chromeWords }

    /// What an Edit menu says of the entries a host keeps in it, in the system's language.
    public var editWords: EditWords { HostBoundary.editWords }

    /// What a control a host composes says of its own parts, in the system's language.
    public var controlWords: ControlWords { HostBoundary.controlWords }

    /// What a file a host names itself is called, in the system's language.
    public var fileWords: FileWords { HostBoundary.fileWords }

    /// What a menu bar a host keeps says of its own menus and entries, in the system's language.
    public var menuWords: MenuWords { HostBoundary.menuWords }

    /// What a question says on its own buttons, in the system's language.
    public var questionWords: QuestionWords { HostBoundary.questionWords }

    /// Reports the application's lifecycle phase.
    public func setApplicationPhase(_ phase: SessionPhase) {
        HostBoundary.setApplicationPhase(phase)
    }

    /// Hands a platform window to StateUI - through `HostRuntime.connectWindow`, which lets the turns held for it run.
    @discardableResult
    func connectWindow(
        kind: String? = nil, value: String? = nil, restoring values: [String: MemberValue] = [:]
    ) -> String? {
        HostBoundary.connectWindow(kind: kind, value: value, restoring: values)
    }

    /// Gives the core the reader of the platform's store: a kept key's name and kind to its value, nil for none.
    public func readsKept(_ reader: @escaping @MainActor (_ name: String, _ kind: PersistentKind) -> MemberValue?) {
        HostBoundary.readsKept(reader)
    }
}
