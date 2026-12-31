// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if canImport(Darwin)
import CoreFoundation
@_spi(Host) import StateUI

/// The turn an Apple host takes after each pass of the main run loop - before it sleeps, or as a run of it returns -
/// where every write, act and resumed task of the pass has landed.
/// Design: docs/design/host/runtime.md#the-turn-on-apple
@_spi(Host) @MainActor public final class RunLoopTurns {
    private var observers: [CFRunLoopObserver] = []

    /// Turns `pump` after every pass of the main run loop, in every common mode, from now until `stop()`; `laidOut`,
    /// where given, runs after the same pass, once Core Animation's commit has laid out and drawn what it changed.
    public init(_ pump: Pump, laidOut: (@MainActor () -> Void)? = nil) {
        observe(at: Self.order) { [weak pump] in pump?.turnIfWanted() }
        if let laidOut { observe(at: Self.afterCommit, laidOut) }
    }

    private func observe(at order: CFIndex, _ body: @escaping @MainActor () -> Void) {
        let observer = CFRunLoopObserverCreateWithHandler(
            nil, CFRunLoopActivity.beforeWaiting.rawValue | CFRunLoopActivity.exit.rawValue, true, order
        ) { _, _ in
            MainActor.assumeIsolated { body() }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        if let observer { observers.append(observer) }
    }

    /// Ahead of Core Animation's commit, which shows what the turn changed in the same pass.
    private static let order: CFIndex = 1_000_000

    /// After Core Animation's commit, which lays the pass out.
    private static let afterCommit: CFIndex = 2_000_001

    /// Takes no more turns.
    public func stop() {
        for observer in observers { CFRunLoopObserverInvalidate(observer) }
        observers = []
    }

    isolated deinit {
        stop()
    }
}
#endif
