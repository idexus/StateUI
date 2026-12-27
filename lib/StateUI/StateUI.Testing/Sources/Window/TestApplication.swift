// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A model application with several windows of its default WindowGroup.
/// Opening a second window preserves the scene and existing window state.
@MainActor public final class TestApplication {
    private let session: TestWindow

    /// Acknowledges one refusal raised in this application, including any of its windows.
    @discardableResult
    public func expectComplaint(_ code: Complaint.Code) throws -> Complaint {
        try session.expectComplaint(code)
    }

    /// Starts the application and its first window.
    public init<App: Application>(_ application: @escaping @MainActor () -> App) async throws {
        session = try await TestWindow(application: application)
    }

    /// The first open window in scene order.
    public func firstWindow() throws -> TestApplicationWindow {
        guard let window = session.root?.windows.first else {
            throw TestFailure(code: .windowClosed, description: "The application has no open window.")
        }
        return TestApplicationWindow(session: session, mount: window.mount)
    }

    /// Opens another window in the default window group.
    public func openWindow() async throws -> TestApplicationWindow {
        guard let runtime = (session.driver as? ToolkitlessDriver)?.runtime, let root = session.root else {
            throw TestFailure(code: .windowClosed, description: "The application has closed.")
        }
        let before = Set(root.windows.map(\.mount))
        _ = runtime.connectWindow()
        try await session.settle(since: nil)
        guard let added = session.root?.windows.first(where: { !before.contains($0.mount) }) else {
            throw TestFailure(description: "The default window group created no window.")
        }
        return TestApplicationWindow(session: session, mount: added.mount)
    }

    /// Cleans up the entire test session without asking for consent.
    public func close() async throws { try await session.close() }
}

/// One model window, scoped to the instance that opened it.
@MainActor public struct TestApplicationWindow {
    let session: TestWindow
    let mount: UInt64

    /// Finds a control inside this window alone.
    public func element(_ identifier: String) throws -> TestElement {
        try TestElement(window: session, finding: .window(mount)).element(identifier)
    }

    /// Asks this window to close and waits for its page's answer.
    public func requestClose() async throws -> Bool {
        let window = try TestElement(window: session, finding: .window(mount)).mounted()
        return try await session.requestClose(window)
    }
}
