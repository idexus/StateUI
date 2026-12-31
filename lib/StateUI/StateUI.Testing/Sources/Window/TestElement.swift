// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A view of a test's window, found again each time it is used - by its identifier or its handle - so it stays the
/// same view while the page builds again around it.
@MainActor
public struct TestElement {
    /// How the element is found.
    enum Finding {
        /// By the identifier automation knows it by.
        case window(UInt64)
        case identifier(String)
        indirect case descendant(TestElement, String)
        /// By the handle pinned on it: where each view wearing it stands now, the keys from the root down.
        case control(@MainActor () -> [[ElementID]])
    }

    let window: TestWindow
    let finding: Finding

    /// Acts on the view as its user does - `.activate` clicks a button, `.type("Ada")` types into a field - then
    /// waits for what the action began: the handlers it raised, their work and the frames they asked for. It fails
    /// where the action cannot be made, where a handler it raised threw an error nobody caught, and where a run the
    /// action began is still under way after ten seconds.
    ///
    ///     try await button.perform(.activate)
    ///
    /// - Throws: `TestFailure` too in a window a `TestClock` winds: it waits by running frames, and there the test
    ///   moves the time - `send(_:)` the action, then advance the clock.
    public func perform(_ action: UserAction) async throws {
        guard window.clock == nil else {
            throw TestFailure(description: "\(self) cannot perform \(action) and wait for its work: the window's clock "
                + "is wound by hand. Use send(_:), then flush() or advance the clock.")
        }
        let begun = HostBoundary.runsBegun
        try does(action)
        try await window.settle(since: begun)
        try window.failIfHandlersFailed(since: begun, "during \(action) on \(self)")
    }

    /// Does `action` to the view as its user does, and waits for nothing: the handlers it raises run at the next
    /// `flush()` or as the clock advances.
    ///
    ///     try button.send(.activate)
    ///     try await clock.advance(by: .milliseconds(100))
    ///
    /// - Throws: `TestFailure` where the action cannot be made.
    public func send(_ action: UserAction) throws {
        if window.sentSince == nil { window.sentSince = HostBoundary.runsBegun }
        try does(action)
    }

    /// The same, the driver's steps alone running the work it began - on a host's own loop.
    @_spi(Host) public func performNow(_ action: UserAction) throws {
        let begun = HostBoundary.runsBegun
        try does(action)
        try window.settleNow(since: begun)
        try window.failIfHandlersFailed(since: begun, "during \(action) on \(self)")
    }

    /// Does `action` to the view standing now, through the window's driver.
    private func does(_ action: UserAction) throws {
        window.stepNumber += 1
        let element = try mounted()
        let available: Bool = switch action.kind {
        case .cancelPress, .lift: true
        case .focus, .type, .selectText, .submit, .performAccessibilityAction, .adjust: element.acceptsAction
        default: element.acceptsContact
        }
        guard available else {
            let why = element.isEffectivelyEnabled ? "it is inactive" : "it is disabled"
            throw TestFailure(code: .inactive, description: "\(self) cannot \(action): \(why)")
        }
        do {
            try window.diagnostics.observing { try window.driver.perform(action.driven(on: element, pressedAt: window.pressedAt), on: element) }
            switch action.kind {
            case .pressDown(let point), .drag(let point): window.pressedAt = point
            case .lift, .cancelPress: window.pressedAt = nil
            default: break
            }
        } catch let cannot as DriverCannot {
            throw TestFailure(code: .unsupportedAction, description: "\(self) cannot \(action): \(cannot.because ?? cannot.ability)")
        } catch let refused as PressRefused {
            window.pressedAt = nil
            throw TestFailure(code: .unsupportedAction, description: "\(self) cannot \(action): \(refused.because)")
        }
    }

    /// Checks a typed property. Failure identifies the step, target, member and both values.
    public func expect<Owner: WornContract, Value: HostRepresentable & Equatable>(
        _ member: ElementProperty<Owner, Value>, _ expected: Value?
    ) throws {
        window.stepNumber += 1
        let actual = try value(member)
        guard actual != expected else { return }
        let target = "Step \(window.steps), \(self), \(Owner.name).\(member.name)"
        throw TestFailure(code: .mismatch, description: "\(target) expected \(String(describing: expected)), got \(String(describing: actual))")
    }

    /// What the view holds of `member` now - its words, its value, whether it is enabled - as the window shows it;
    /// nil where it holds none. It fails where no view, or two, is the one it names, as `perform` does, and where
    /// the view wears no contract of the member's.
    ///
    ///     XCTAssertEqual(try button.value(TextElementContract.text), "Clicked 1 time")
    public func value<Owner: WornContract, Value: HostRepresentable>(
        _ member: ElementProperty<Owner, Value>
    ) throws -> Value? {
        let element = try mounted()
        guard WornMembers.element(element.type, takes: member) else {
            throw TestFailure(code: .unsupportedAction,
                description: "\(self) does not declare \(Owner.name).\(member.name) with that type.")
        }
        do {
            return try window.driver.held(member.token, on: element).flatMap { Value(memberValue: $0) }
        } catch let cannot as DriverCannot {
            throw TestFailure(description: "\(self) cannot read \(member.name): \(cannot.because ?? cannot.ability)")
        }
    }

    /// Whether this exact control holds the keyboard.
    public func hasFocus() throws -> Bool {
        do { return try window.driver.focused(mounted()) }
        catch let cannot as DriverCannot {
            throw TestFailure(code: .unsupportedAction, description: "\(self) cannot read focus: \(cannot.ability)")
        }
    }

    /// Finds exactly one descendant by automation identifier, resolving this path again at every use.
    public func element(_ identifier: String) throws -> TestElement {
        let child = TestElement(window: window, finding: .descendant(self, identifier))
        _ = try child.mounted()
        return child
    }

    /// Counts matching descendants, optionally only those accepting contact. A missing parent throws.
    public func count(_ identifier: String, activeOnly: Bool = false) throws -> Int {
        try TestElement(window: window, finding: .descendant(self, identifier)).countMatches(activeOnly)
    }

    func countMatches(_ activeOnly: Bool) throws -> Int {
        try matches().count { !activeOnly || $0.acceptsContact }
    }

    /// The view standing now: the one element the finding names.
    func mounted() throws -> MountedElement {
        let found = try matches()
        guard found.count == 1 else {
            throw TestFailure(code: found.isEmpty ? .notFound : .ambiguous,
                              description: found.isEmpty ? "no view is \(self)" : "\(found.count) views are \(self)")
        }
        return found[0]
    }

    private func matches() throws -> [MountedElement] {
        guard let root = window.root else { throw TestFailure(code: .windowClosed, description: "no view is \(self)") }
        switch finding {
        case .window(let mount):
            guard let window = root.windows.first(where: { $0.mount == mount }) else {
                throw TestFailure(code: .windowClosed, description: "The test window has closed.")
            }
            return [window]
        case .identifier(let identifier):
            return Self.all(in: root) { $0.value(.accessibilityIdentifier)?.string == identifier }
        case .descendant(let parent, let identifier):
            let target = try parent.mounted()
            return Self.all(in: target) { $0 !== target && $0.value(.accessibilityIdentifier)?.string == identifier }
        case .control(let places):
            return places().compactMap { root.element(at: $0) }
        }
    }

    /// Every element under `element`, itself first, that `matches` - its children and the parts it holds.
    private static func all(in element: MountedElement, _ matches: (MountedElement) -> Bool) -> [MountedElement] {
        (matches(element) ? [element] : []) + (element.children + element.slots).flatMap { all(in: $0, matches) }
    }
}

extension TestElement: @MainActor CustomStringConvertible {
    /// How a failure names the element: by its identifier - written as a Swift literal, so a quote it holds is
    /// escaped and a reader finds where the name ends - or as the view its handle is pinned on.
    public var description: String {
        switch finding {
        case .window(let mount): "window \(mount)"
        case .identifier(let identifier): "the view \(String(reflecting: identifier))"
        case .descendant(let parent, let name): "\(parent) → the view \(String(reflecting: name))"
        case .control: "the view the handle is pinned on"
        }
    }
}
