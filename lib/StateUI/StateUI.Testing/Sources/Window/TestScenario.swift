// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A repeatable set of actions and typed expectations against a fresh page.
@MainActor public struct TestScenario<Page: View> {
    /// Stable identifier for selecting the scenario.
    public let id: String
    /// The observable behavior this scenario checks.
    public let intent: String
    private let page: @MainActor () -> Page
    private let steps: [TestStep]

    /// Defines one ordered sequence. An empty scenario fails when run.
    public init(id: String, intent: String, page: @escaping @MainActor () -> Page, steps: [TestStep]) {
        self.id = id
        self.intent = intent
        self.page = page
        self.steps = steps
    }

    /// Runs every step in a new model window. Stops at the first failure and closes the window.
    @discardableResult public func run(configuration: TestConfiguration = .init()) async throws -> [TestStep.Result] {
        let window = try await TestWindow(configuration: configuration, motionLaw: .none, page)
        do {
            try validate()
            var results: [TestStep.Result] = []
            for (index, step) in steps.enumerated() {
                do { try await step.model(window) }
                catch { throw failure(index, step, error) }
                results.append(.init(number: index + 1, target: step.target, source: .model))
            }
            try await window.close()
            return results
        } catch {
            try? await window.close()
            throw error
        }
    }

    private func validate() throws {
        guard !id.isEmpty, !intent.isEmpty, !steps.isEmpty else {
            throw TestFailure(description: "A scenario needs an identifier, an intent and at least one step")
        }
    }

    private func failure(_ index: Int, _ step: TestStep, _ error: Error) -> TestFailure {
        TestFailure(code: (error as? TestFailure)?.code,
                    description: "\(id) step \(index + 1), \(step.target): \(error)")
    }

    /// Runs the same sequence on a native test driver. Driver input is distinct from physical input.
    @_spi(Host) @discardableResult public func run(on driver: any HostDriver) throws -> [TestStep.Result] {
        try validate()
        let window = TestWindow(driver: driver, motionLaw: .none, page)
        var results: [TestStep.Result] = []
        for (index, step) in steps.enumerated() {
            do { try step.native(window) }
            catch {
                try? window.closeNow()
                throw failure(index, step, error)
            }
            results.append(.init(number: index + 1, target: step.target, source: driver is ToolkitlessDriver ? .model : .driver))
        }
        try window.closeNow()
        return results
    }
}
