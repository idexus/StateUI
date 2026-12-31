// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One effect of executing the contract, written once: a page, what the user and the program do to it, and what
/// must follow - on every host alike, whatever it looks like there.
/// Design: docs/design/host/conformance.md#a-case
@_spi(Host) public struct ConformanceCase: Sendable {
    /// How the name of a case that reads a member back from the host ends.
    public static let readsBack = "holdsWhatTheTreeGivesAndChanges"

    /// The case's name, as a test's: what holds.
    public let name: String

    /// The contract's members the case proves: its outcome is their verdict.
    public let proves: [VerdictSubject]

    /// What the case uses without proving it - a button whose click makes the change the case is about: the case
    /// runs only on a host realizing it too, and says nothing of it.
    public let needs: [VerdictSubject]

    /// Whether the case may end by proving its members absent on a host (`CaseHarness.absent`): a – of theirs is then
    /// a run's word, and any other's the register's.
    public let mayProveAbsence: Bool

    /// The case, through a session on the host it runs on.
    public let body: @MainActor (CaseHarness) throws -> Void

    /// A case named `name`, proving `proves` with the help of `needs`.
    @MainActor
    public init(
        _ name: String, proves: [VerdictSubject], needs: [VerdictSubject] = [], mayProveAbsence: Bool = false,
        _ body: @escaping @MainActor (CaseHarness) throws -> Void
    ) {
        self.name = name
        self.proves = proves
        self.needs = needs
        self.mayProveAbsence = mayProveAbsence
        self.body = body
    }
}
