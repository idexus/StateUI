// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The typed boundary for a Swift host in this process: the renderer's sparse patch
// as it is.
// Design: docs/design/core/README.md#the-typed-boundary

/// Operations a native Swift host performs on the StateUI runtime.
@_spi(Host) @MainActor public enum HostBoundary {
    /// Whether state changed since the last render.
    public static var needsRender: Bool { Renderer.shared.needsRender }

    /// Updates the appearance used to resolve themed values before rendering.
    public static func setTheme(_ theme: Theme) {
        let turned = StandardEnvironment.application.info.theme != theme
        update(StandardEnvironment.application.info, \.theme, theme)
        if turned { StandardEnvironment.application.themeTurned() }
    }

    /// Updates the accent in force: the user's, or the application's where the platform took it.
    public static func setAccentColor(_ color: Color) {
        update(StandardEnvironment.application.info, \.accentColor, color)
    }

    /// The color the platform writes words in, in `theme`, as the host stated it; nil until it is stated.
    public static func statedTextColor(for theme: Theme) -> Color? {
        theme == .dark ? StandardEnvironment.application.info.textColorDark : StandardEnvironment.application.info.textColorLight
    }

    /// Updates the color the platform writes words in, in `theme` (`Color.text`).
    public static func setTextColor(_ color: Color, for theme: Theme) {
        switch theme {
        case .light: update(StandardEnvironment.application.info, \.textColorLight, color)
        case .dark: update(StandardEnvironment.application.info, \.textColorDark, color)
        }
    }

    /// Replaces the standard device report used by application builds.
    public static func setDeviceInfo(_ info: HostDeviceInfo) {
        let device = StandardEnvironment.device.info
        update(device, \.formFactor, info.formFactor)
        update(device, \.platform, info.platform)
        update(device, \.model, info.model)
        update(device, \.manufacturer, info.manufacturer)
        update(device, \.name, info.name)
        update(device, \.platformVersion, info.platformVersion)
        update(device, \.isVirtual, info.isVirtual)
        update(device, \.searchEdge, info.searchEdge)
    }

    /// Replaces the standard main-display report used by application builds.
    public static func setDisplayInfo(_ info: HostDisplayInfo) {
        let display = StandardEnvironment.device.display
        update(display, \.width, info.width)
        update(display, \.height, info.height)
        update(display, \.density, info.density)
        update(display, \.orientation, info.orientation)
        update(display, \.rotation, info.rotation)
        update(display, \.refreshRate, info.refreshRate)
    }

    /// The application's name, as the host reported it - what a host shows where a sidebar says no title.
    public static var applicationName: String { StandardEnvironment.application.info.name }

    /// The application's session - what `@Environment(\.application)` reads - for a test that sets what the
    /// application writes, its motion.
    public static var application: ApplicationSession { StandardEnvironment.application }

    /// Replaces the standard application-manifest report used by builds.
    public static func setApplicationInfo(_ info: HostApplicationInfo) {
        let app = StandardEnvironment.application.info
        update(app, \.name, info.name)
        update(app, \.packageName, info.packageName)
        update(app, \.version, info.version)
        update(app, \.build, info.build)
    }

    /// Replaces the standard battery report.
    public static func setBatteryInfo(_ info: HostBatteryInfo) {
        let battery = StandardEnvironment.device.battery
        update(battery, \.chargeLevel, info.chargeLevel)
        update(battery, \.state, info.state)
        update(battery, \.powerSource, info.powerSource)
        update(battery, \.energySaver, info.energySaver)
    }

    /// Replaces the standard report of the user's accessibility settings.
    public static func setAccessibilityInfo(_ info: HostAccessibilityInfo) {
        let settings = StandardEnvironment.device.accessibility
        update(settings, \.reducesMotion, info.reducesMotion)
        update(settings, \.prefersHigherContrast, info.prefersHigherContrast)
        update(settings, \.isScreenReaderOn, info.isScreenReaderOn)
        update(settings, \.textScale, info.textScale)
    }

    /// Replaces the standard connectivity report.
    public static func setConnectivityInfo(_ info: HostConnectivityInfo) {
        let connectivity = StandardEnvironment.device.connectivity
        update(connectivity, \.networkAccess, info.networkAccess)
        update(connectivity, \.transports, info.transports)
    }

    /// What a window's chrome says of its own controls - back, the sidebar, close, more - in the system's language.
    public static var chromeWords: ChromeWords { LibraryWords.inSystemLanguage.chrome }

    /// What an Edit menu says of the entries a host keeps in it, in the system's language.
    public static var editWords: EditWords { LibraryWords.inSystemLanguage.edit }

    /// What a menu bar a host keeps says of its own menus and entries - File, Edit, Window - in the system's language.
    public static var menuWords: MenuWords { LibraryWords.inSystemLanguage.menu }

    /// What a question says on its own buttons - accepting and cancelling - in the system's language.
    public static var questionWords: QuestionWords { LibraryWords.inSystemLanguage.question }

    /// What a control a host composes says of its own parts - a stepper's step down and up - in the system's language.
    public static var controlWords: ControlWords { LibraryWords.inSystemLanguage.control }

    /// What a file a host names itself is called, in the system's language.
    public static var fileWords: FileWords { LibraryWords.inSystemLanguage.file }

    /// Replaces the standard locale report.
    public static func setUserLocale(_ reported: HostUserLocale) {
        let locale = StandardEnvironment.locale
        update(locale, \.language, reported.language)
        update(locale, \.timeZone, reported.timeZone)
        update(locale, \.uses24HourClock, reported.uses24HourClock)
        update(locale, \.firstDayOfWeek, reported.firstDayOfWeek)
        update(locale, \.isMetric, reported.isMetric)
        update(locale, \.writingDirection, reported.writingDirection)
        update(locale, \.languages, reported.languages)
    }

    /// Takes the device's clock, which a picker of a `Date` asks as it is built and as the user picks.
    public static func setLocalClock(_ clock: HostLocalClock) { DeviceMoment.clock = clock }

    /// The way the user's language is written, as the host last reported it.
    public static var languageDirection: LayoutDirection {
        StandardEnvironment.locale.writingDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }

    /// Hands StateUI a window the platform made, before its first render.
    ///
    /// The platform's first window is the one launch opens. A window it kept
    /// comes as the `windowKind` and the `windowValue` it carried, with its
    /// scene's kept values, which land before that scene builds where it opens
    /// with this window - so `@State(sceneKey:)` never briefly exposes its
    /// declared default. A new window of no kind is one more of the group with
    /// no name. Answers the number of the scene the window opened in, nil where
    /// no scene declares it - the host closes that one.
    /// Design: docs/design/core/scenes.md#what-the-platform-hands-over
    @discardableResult
    public static func connectWindow(
        kind: String? = nil, value: String? = nil, restoring values: [String: MemberValue] = [:]
    ) -> String? {
        OpenScenes.shared.connected(kind: kind, text: value, restoring: values)
    }

    /// Updates the process-wide application session from native lifecycle.
    public static func setApplicationPhase(_ phase: SessionPhase) {
        update(StandardEnvironment.application, \.phase, phase)
    }

    /// Writes a report's field where it differs, so a report that repeats itself asks for no render.
    /// Design: docs/design/types/environment.md#a-report-that-repeats-itself
    private static func update<Provider: AnyObject, Value: Equatable>(
        _ provider: Provider, _ field: ReferenceWritableKeyPath<Provider, Value>, _ value: Value
    ) {
        guard provider[keyPath: field] != value else { return }
        provider[keyPath: field] = value
        environmentChanges += 1
    }

    /// How many fields the host's reports have changed so far: a report repeating what stands leaves it.
    /// Design: docs/design/types/environment.md#a-report-that-repeats-itself
    public private(set) static var environmentChanges = 0

    /// Gives the core the reader of the host's store: a kept key's name and kind to the value the store holds under
    /// it, nil for none. A state kept under a key reads it as it is first made - every key claimed before the reader
    /// came reads it now - so a value is back at the launch it is first needed in.
    /// Design: docs/design/core/state.md#kept-state
    public static func readsKept(_ reader: @escaping @MainActor (_ name: String, _ kind: PersistentKind) -> MemberValue?) {
        PersistentStore.shared.reads(reader)
    }

    /// Decodes a complete property-state image for a native motion channel.
    ///
    /// Returns nil for text, plain values, feeds, placement runs and malformed
    /// images. The lane layout remains an implementation detail of StateUI.
    public static func channelLanes(from value: CarriedForm) -> HostChannelLanes? {
        guard case .lanes(let lanes) = value else { return nil }

        let remainder = lanes.count - LawLanes.lanes - 2
        guard remainder > 0, remainder.isMultiple(of: 3) else { return nil }

        let width = remainder / 3
        let lawStart = width * 3
        let completionLane = lanes[lawStart + LawLanes.lanes]
        let stopped = lanes[lawStart + LawLanes.lanes + 1]
        guard lanes.allSatisfy(\.isFinite),
              let completion = Int(exactly: completionLane),
              let stoppedCount = UInt64(exactly: stopped)
        else { return nil }

        return HostChannelLanes(
            value: Array(lanes[0..<width]),
            destination: Array(lanes[width..<(width * 2)]),
            velocity: Array(lanes[(width * 2)..<(width * 3)]),
            law: LawLanes.motion(
                of: Array(lanes[lawStart..<(lawStart + LawLanes.lanes)])),
            completion: completion == 0 ? nil : completion,
            stopped: stoppedCount)
    }

    /// Encodes typed channel lanes as the complete state image a host applies.
    public static func value(of lanes: HostChannelLanes) -> CarriedForm {
        .lanes(
            lanes.value
                + lanes.destination
                + lanes.velocity
                + LawLanes.lanes(of: lanes.law)
                + [Double(lanes.completion ?? 0), Double(lanes.stopped)])
    }

    /// A run's places as a host draws them.
    static func placements(of placements: Placements) -> [HostPlacement] {
        placements.places.map(placement(of:))
    }

    /// One placement as the host is handed it.
    static func placement(of placement: Placement) -> HostPlacement {
        var result = HostPlacement(
            bounds: placement.bounds,
            translationX: placement.transform.x,
            translationY: placement.transform.y,
            rotation: placement.transform.rotation,
            scaleX: placement.transform.width,
            scaleY: placement.transform.height,
            opacity: placement.opacity,
            zIndex: placement.zIndex,
            shade: placement.shade)
        result.measuringOnly = placement.measuringOnly
        return result
    }

    /// Builds and returns a typed patch against the generation the host holds.
    public static func render(baseline: Int32) -> HostRender {
        Renderer.shared.renderHost(baseline: baseline)
    }

    /// The law the number on `lane` of the state `number` comes to rest under where nothing names one - a hand let
    /// go still, a wheel's notch, a hand taken away: what the views declare for it, else the application's; nil
    /// where nothing rides the number or an engine animates it.
    /// Design: docs/design/core/channels.md#a-law-for-a-binding
    public static func restingLaw(of number: Int32, lane: Int) -> MotionLaw? {
        Renderer.shared.storage(of: number)?.restingLaw?(lane)
    }

    /// Whether an engine of the application's animates the state `number` - what the host's runs of it give way to
    /// as its law crosses.
    /// Design: docs/design/core/channels.md#an-engine-that-animates
    public static func engineAnimates(_ number: Int32) -> Bool {
        Renderer.shared.storage(of: number)?.engineAnimates ?? false
    }

    /// The presentation changes made whose render is still to come, in the order made.
    /// Design: docs/design/core/channels.md#a-change-and-what-it-started
    public static var changesToCome: [HostPresentationChange] { Renderer.shared.changes }

    /// The movement an engine of the application's makes of the state `number`: how many destinations it was handed, and
    /// how the last one's ended, nil while it is under way; nil where no engine animates the state.
    /// Design: docs/design/core/channels.md#a-change-and-what-it-started
    public static func engineMovement(of number: Int32) -> (sent: Int, ended: HostMotionResult?)? {
        Renderer.shared.storage(of: number)?.engineMovement?()
    }

    /// Reads the complete image for an outward state attachment.
    ///
    /// Text and plain values arrive in their declared shape. A moving
    /// property carries its channel's complete lanes so a host can retain one motion
    /// channel for every state number.
    public static func value(for attachment: HostStateAttachment) -> CarriedForm? {
        Renderer.shared.hostValue(for: attachment)
    }

    // What a report carries besides its value is who made it - the user, the platform's measurement, the host's
    // animation: never worked out from what moved.
    // Design: docs/design/core/cycle.md#what-the-host-reports

    /// Reports a complete text, plain value, or feed through an inward state
    /// attachment.
    ///
    /// A moving property reports through its host motion channel instead; its
    /// image contains the value, destination, velocity, law and completion,
    /// rather than only the value a user moved.
    ///
    /// - Parameters:
    ///   - value: The whole value.
    ///   - attachment: The inward-capable attachment it is reported through.
    ///   - origin: Who made it: the user on a control, or the platform measuring.
    @discardableResult
    public static func report(
        _ value: CarriedForm,
        through attachment: HostStateAttachment,
        origin: WriteOrigin
    ) -> Bool {
        Renderer.shared.hostReported(value, through: attachment, origin: origin)
    }

    /// How many of the user's values the state numbered `state` refused so far - its own word, or a conversion's with no
    /// such way back: a report that moved it is no event.
    /// Design: docs/design/core/channels.md#the-way-back
    public static func refusals(of state: Int32) -> Int { Renderer.shared.storage(of: state)?.refusals ?? 0 }

    /// How many times what the state numbered `state` holds began anew: another model's, or a place come after one lost.
    /// Design: docs/design/core/state.md#an-observable-model
    public static func generation(of state: Int32) -> Int { Renderer.shared.storage(of: state)?.generation ?? 0 }

    /// Whether the state numbered `state` hears the host now: one whose value came to be another model's hears nothing until
    /// the host is told, since the host's word is of the model before.
    /// Design: docs/design/core/state.md#an-observable-model
    public static func hears(_ state: Int32) -> Bool {
        Renderer.shared.storage(of: state).map { !$0.speaksOfTheModelBefore() } ?? false
    }

    /// Reports the host-owned position of a moving property state.
    ///
    /// A frame normally updates only `value` and `velocity`. Aiming, stopping
    /// and landing also update `destination`, keeping the channel's three
    /// numerical groups coherent without exposing their lane layout.
    ///
    /// - Parameters:
    ///   - lanes: The channel's complete lanes after the host-side change.
    ///   - groups: The groups of lanes the host changed.
    ///   - attachment: Any inward-capable property attachment on this state.
    ///   - time: The frame's time on the display's clock, in milliseconds: the lanes are the channel's sample
    ///     of that frame, which every report of one frame names alike.
    ///   - origin: Who moved it: the host's animation, the user taking the value, or the program stopping it.
    /// - Returns: Whether the current attachment accepted the report.
    @discardableResult
    public static func report(
        _ lanes: HostChannelLanes,
        updating groups: HostChannelLaneGroups,
        through attachment: HostStateAttachment,
        at time: Double,
        origin: WriteOrigin
    ) -> Bool {
        Renderer.shared.hostReported(lanes, updating: groups, through: attachment, at: time, origin: origin)
    }

    /// Answers the waiter of a movement after its host run ends, once.
    ///
    /// - Parameters:
    ///   - completion: The negative continuation id carried by the channel's lanes.
    ///   - result: How the run ended.
    /// - Returns: Whether a continuation still waited under that id.
    @discardableResult
    public static func complete(_ completion: Int, as result: HostMotionResult) -> Bool {
        guard completion < 0 else { return false }
        ReplyBuffer.current = .finished([.number(Double(result.rawValue))])
        return Renderer.shared.dispatch(completion)
    }

    /// Answers the waiter of a presentation change's application, once.
    ///
    /// - Parameters:
    ///   - completion: The change's `applied` waiter.
    ///   - applied: Whether anything shows the handle's view.
    /// - Returns: Whether a continuation still waited under that id.
    @discardableResult
    public static func answer(_ completion: Int, applied: Bool) -> Bool {
        guard completion < 0 else { return false }
        ReplyBuffer.current = .finished([.number(applied ? 1 : 0)])
        return Renderer.shared.dispatch(completion)
    }

    /// Answers the waiter of a presentation change's end, once.
    ///
    /// - Parameters:
    ///   - completion: The change's `settled` waiter.
    ///   - result: How the movements it started ended.
    /// - Returns: Whether a continuation still waited under that id.
    @discardableResult
    public static func answer(_ completion: Int, settled result: PresentationResult) -> Bool {
        guard completion < 0 else { return false }
        ReplyBuffer.current = .finished([.number(PresentationChange.code(of: result))])
        return Renderer.shared.dispatch(completion)
    }

    /// Runs the display's cycle and returns the state values it published. A `settling` one is a round of the
    /// frame the last cycle worked out, at that frame's instant: what the cycle's own writes made the host say
    /// may stir an engine, and only what was asked runs - an engine going on of its own waits for the next frame.
    /// Design: docs/design/core/cycle.md#a-frame-settles
    public static func cycle(now: Double, reducesMotion: Bool, settling: Bool = false) -> HostCycleResult {
        Renderer.shared.hostCycle(now: now, reducesMotion: reducesMotion, settling: settling)
    }

    /// Whether any state or engine is waiting for a host cycle.
    public static var cyclesPending: Bool { Renderer.shared.cycleAwake() }

    /// Says, once a process, what the host layer found an application doing that it cannot serve as written -
    /// under `code`, where the complaint has one.
    public static func complain(_ message: String, code: Complaint.Code? = nil) {
        StateUI.complain(message, code: code)
    }

    /// The host shows `value` for a property the application reads on the view at `place`
    /// (`HostRender.shownReadings`): said as the value it shows changes, and once as the reading begins.
    ///
    /// - Parameters:
    ///   - value: what the view shows of the property now.
    ///   - property: the property read.
    ///   - place: where the view stands, the keys from the root down.
    /// - Returns: whether anything reads that property there.
    @discardableResult
    public static func shown(_ value: MemberValue, of property: PropertyKey, at place: [ElementID]) -> Bool {
        Renderer.shared.shown(value, of: property, at: place)
    }

    /// Whether a sample changed since a frame was last shown, with a reading that waits for the frame showing
    /// it: the host says `frameApplied(at:)` once it has shown this one.
    public static var readingsWait: Bool { Renderer.shared.board.readingsWait }

    /// The host has shown the frame at `now`: the readings of what it shows are taken.
    ///
    /// - Parameter now: the frame's time, on the display's clock.
    /// - Returns: the earliest time a reading held back by its cadence waits for - one frame is owed at or past
    ///   it, and none meanwhile; nil where none waits.
    @discardableResult
    public static func frameApplied(at now: Double) -> Double? {
        Renderer.shared.board.applied(at: now)
    }

    /// Whether a handler was told what it awaited is over and has not run a line since: work on its way that no
    /// turn sees yet.
    public static var resumesWaiting: Bool { Renderer.shared.resumesPending > 0 }

    /// How many runs have begun so far - a handler's, a task's through a gate: the mark a test takes before an act,
    /// to wait on the runs the act began alone.
    public static var runsBegun: Int { HandlerRun.begun }

    /// Whether the pages of a window are being asked whether it may close - from the request to the close or the
    /// refusal: what a test's window waits for after it asked as its user does.
    /// Design: docs/design/core/scenes.md#a-close-that-is-asked
    public static var closeBeingAsked: Bool { OpenScenes.shared.closesBeingAsked }

    /// The active host's visible page handlers in closing order. Nil until the window is mounted.
    public static var visibleCloseHandlers: ((String, String) -> [Int32]?)?

    /// How many runs under way or waiting their turn descend from one begun after `mark`, a count `runsBegun` gave:
    /// the handlers an act after the mark raised and what they began; what a run begun before began is left out.
    public static func runsUnderWay(since mark: Int) -> Int { GateRuns.underWay(since: mark) }

    /// Keeps what handlers throw uncaught, from now on in this process: a test's window fails an act by what the
    /// runs it began threw. An application's own process never asks, and keeps none.
    public static func keepHandlerFailures() { Renderer.shared.handlerFailures.keep() }

    /// What the runs descending from one begun after `mark` - a count `runsBegun` gave - threw uncaught, oldest
    /// first, each given once: the handlers an act after the mark raised and what they began, as
    /// `runsUnderWay(since:)` counts them. None before `keepHandlerFailures()` asked.
    public static func takeHandlerFailures(since mark: Int) -> [String] {
        Renderer.shared.handlerFailures.take(since: mark)
    }

    /// What this process's renders came to, for a host that prints the tally.
    public static var tally: HostTally {
        let renderer = Renderer.shared
        return HostTally(
            renders: renderer.renders, empty: renderer.emptyRenders,
            refused: renderer.refusedWrites, alive: renderer.liveNodes, runs: GateRuns.underWay,
            built: renderer.built, walks: renderer.walks, texts: renderer.texts, visited: renderer.visited)
    }

    /// Reports a native event: its handlers start at once on `MainActor`, each
    /// through its gate; false for an unknown id.
    @discardableResult
    public static func dispatch(_ handler: Int32, payload: [MemberValue] = []) -> Bool {
        EventBuffer.current = payload
        return Renderer.shared.dispatch(Int(handler))
    }

    /// Reports a native event as `dispatch(_:payload:)` does, and says once every run it started has ended -
    /// a handler that awaits when it does, one its gate let go at once: what a host waits for where the
    /// application's answer decides what it shows next. False for an unknown id, which says nothing.
    /// Design: docs/design/core/runs.md#an-event-that-says-when-its-runs-ended
    @discardableResult
    public static func dispatch(
        _ handler: Int32, payload: [MemberValue] = [], ended: @escaping @MainActor () -> Void
    ) -> Bool {
        EventBuffer.current = payload
        return Renderer.shared.dispatch(Int(handler), ended: ended)
    }

    /// Raises an event of the application's - one no control raises - with
    /// the values its contract declares, as the platform reported them, from
    /// any thread: every `HostEvents.on` subscription to the member hears them
    /// in a job of the UI thread's soon after, in the order raised. Typed at the
    /// call: the values are the member's, so a raise of another shape does not
    /// compile. A raise nobody hears is an ordinary one.
    ///
    ///     HostBoundary.raise(GalleryContract.batteryChanged, level, charging)
    ///
    /// - Parameters:
    ///   - event: the member, written with its contract.
    ///   - value: what it carries, in the order its contract declares.
    public nonisolated static func raise<Owner: ApplicationTier, each Value: HostRepresentable>(
        _ event: ElementEvent<Owner, (repeat each Value)>,
        _ value: repeat each Value
    ) {
        RaisedEvents.shared.raise(event.token, MemberValues.encode(repeat each value))
    }

    /// Tells the core what this host realizes - its `Registry.realization` -
    /// replacing what it said before. Until a host says, the core knows of
    /// nothing realized.
    ///
    /// - Parameter realization: the elements and members this host realizes.
    public static func setRealization(_ realization: HostRealization) {
        HostRealizations.current = realization
    }

    /// Tells the core what the host judges it realizes, member by member - what `Device.honors` answers from. The
    /// register is read when first asked, not as it is told: building it costs, and a host tells it at each start.
    ///
    /// - Parameter register: the host's register, its runtime's realization behind its own records.
    public static func setRegister(_ register: @autoclosure @escaping () -> HostRegister?) {
        HostRealizations.registerSource = register
    }

    /// Whether this host makes a view for an element.
    ///
    /// - Parameter contract: the element's contract.
    /// - Returns: whether the host said it realizes the element.
    public static func realizes(_ contract: any ElementContract.Type) -> Bool {
        HostRealizations.current.elements.contains(contract.nodeType)
    }

    /// Whether this host realizes a property, on any element.
    ///
    /// - Parameter member: the property, written with its contract.
    /// - Returns: whether the host said it realizes the property.
    public static func realizes<Owner: Contract, Value>(
        _ member: ElementProperty<Owner, Value>
    ) -> Bool {
        HostRealizations.realizes(member.token.key, of: member.owner)
    }

    /// Whether this host raises an event, on any element.
    ///
    /// - Parameter member: the event, written with its contract.
    /// - Returns: whether the host said it raises the event.
    public static func realizes<Owner: Contract, Payload>(_ member: ElementEvent<Owner, Payload>) -> Bool {
        HostRealizations.realizes(member.token.key, of: member.owner)
    }

    /// Claims the calling thread as the UI thread, whose jobs are `MainActor`'s, and runs what waits - what a host's
    /// start does first, before anything starts a task.
    /// Design: docs/design/core/concurrency.md#mainactor-on-every-platform
    public nonisolated static func claimUIThread() {
        UIThreadExecutor.install()
        stateUIRunJobs()
    }

    /// Runs jobs waiting on StateUI's UI executor on the calling thread.
    @discardableResult
    public nonisolated static func runJobs() -> Int { stateUIRunJobs() }

    /// Says how a turn is put on the UI thread's queue from any thread: the core posts one through `post` when the
    /// UI thread makes work, and when a job is queued from any thread, on that thread. A host whose loop turns by
    /// itself says nothing; nil posts no more - between a host's tests. One turn is posted at once, for what came
    /// before.
    /// Design: docs/design/core/concurrency.md#the-doorbell
    public static func postTurns(with post: (@Sendable () -> Void)?) {
        UIThreadExecutor.shared.postTurns(with: post)
    }

    /// Whether a turn has anything to do: jobs on the UI executor, acts or saves not taken, a render, a cycle
    /// asked for - a write, an engine armed or stirred; an engine going on of its own waits for the display's frame.
    /// Design: docs/design/host/runtime.md#the-turn-on-apple
    public static var wantsTurn: Bool {
        let renderer = Renderer.shared
        return UIThreadExecutor.shared.pendingCount > 0 || renderer.actCallsPending > 0 || renderer.needsRender
            || renderer.cycleAsked()
    }

    /// Whether a cycle waits on something a turn answers at once - a write, an engine armed or woken - rather than
    /// on an engine going on of its own, which the display's frame serves.
    public static var cyclesAsked: Bool { Renderer.shared.cycleAsked() }

    /// A runtime brought its frame clock: the cycles take their time from it from its start, the first a start.
    /// Design: docs/design/core/cycle.md#a-start-is-a-gap
    public static func clockStarted() {
        Renderer.shared.clockStarted()
    }

    #if os(WASI)
    /// When the page is to call again, in milliseconds - at once where jobs, acts or a render wait, else when a job
    /// kept for later comes due; nil with nothing to come. A display frame serves a cycle.
    /// Design: docs/design/core/concurrency.md#webassembly
    public static var nextWake: Double? {
        let renderer = Renderer.shared
        if UIThreadExecutor.shared.pendingCount > 0 || renderer.actCallsPending > 0 || renderer.needsRender { return 0 }
        guard let due = UIThreadExecutor.shared.nextDue else { return nil }
        return max(0, Double(due.components.seconds) * 1000 + Double(due.components.attoseconds) / 1e15)
    }
    #endif

    /// Takes the act calls queued since the previous host pump, in the order
    /// the application made them.
    public static func takeActCalls() -> [HostActCall] {
        Renderer.shared.takeActCalls()
    }

    /// Answers a performed act call with the values it came to.
    ///
    /// The awaiting `application.call` resumes with exactly these values - none
    /// for an act that returns nothing.
    ///
    /// - Parameters:
    ///   - completion: The negative id the act call carried.
    ///   - values: What the act came to, in the order it declares them.
    /// - Returns: Whether a caller still waited under that id.
    @discardableResult
    public static func reply(_ completion: Int, with values: [MemberValue]) -> Bool {
        guard completion < 0 else { return false }
        ReplyBuffer.current = .finished(values)
        return Renderer.shared.dispatch(completion)
    }

    /// Fails an act call the host could not perform.
    ///
    /// The awaiting `application.call` throws `StateUIError` carrying `reason`.
    ///
    /// - Parameters:
    ///   - completion: The negative id the act call carried.
    ///   - reason: Why the host could not perform it.
    /// - Returns: Whether a caller still waited under that id.
    @discardableResult
    public static func fail(_ completion: Int, reason: String) -> Bool {
        guard completion < 0 else { return false }
        ReplyBuffer.current = .failed(reason)
        return Renderer.shared.dispatch(completion)
    }

    /// Ends an act call that something later took over before it came to its answer: a scroll another scroll or the
    /// user took the list from.
    ///
    /// The awaiting `application.call` throws `CancellationError`.
    ///
    /// - Parameter completion: The negative id the act call carried.
    /// - Returns: Whether a caller still waited under that id.
    @discardableResult
    public static func cancel(_ completion: Int) -> Bool {
        guard completion < 0 else { return false }
        ReplyBuffer.current = .cancelled
        return Renderer.shared.dispatch(completion)
    }
}
