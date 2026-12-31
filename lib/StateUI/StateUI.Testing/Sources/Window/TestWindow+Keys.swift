// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension TestWindow {
    /// Sends a key to the front window and waits for the handlers it started.
    public func perform(_ press: KeyPress) async throws {
        guard clock == nil else {
            throw TestFailure(description: "Use send(_:) and flush() with a manual clock")
        }
        let mark = HostBoundary.runsBegun
        try dispatch(press)
        try await settle(since: mark)
        try failIfHandlersFailed(since: mark, "during \(press)")
    }

    /// Sends a key without waiting. Use flush() or advance the clock to run its handlers.
    public func send(_ press: KeyPress) throws {
        if sentSince == nil { sentSince = HostBoundary.runsBegun }
        try dispatch(press)
    }

    private func dispatch(_ press: KeyPress) throws {
        stepNumber += 1
        guard let window = root?.windows.first else {
            throw TestFailure(code: .windowClosed, description: "no window to receive \(press)")
        }
        let shortcut = KeyboardShortcut(press.key, modifiers: press.modifiers)
        do { try diagnostics.observing { try driver.perform(.pressKeys(shortcut), on: window) } }
        catch let failure as DriverCannot {
            throw TestFailure(code: .unsupportedAction,
                              description: "cannot press \(shortcut): \(failure.because ?? failure.ability)")
        }
    }
}
