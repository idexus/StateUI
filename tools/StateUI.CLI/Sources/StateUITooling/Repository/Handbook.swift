// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The handbook and Gallery checks selected by the checkout.
/// Design: docs/design/tooling/repository.md#the-handbooks-own-outputs
struct Handbook {
    let checkout: URL
    let tools: ToolResolver
    var permit = BuildPermit()

    /// The dictionary and the platform contract held to the marks, or rendered from them where `update`.
    func documents(update: Bool, reporter: BuildReporter) async throws -> SuiteResult.Phase {
        let base = ProcessEnvironment.inherited.removing("STATEUI_UPDATE_EXPORTS", "STATEUI_STALE_ONLY")
        let environment = update ? base.setting("STATEUI_UPDATE_DOCS", to: "1") : base.removing("STATEUI_UPDATE_DOCS")
        reporter.progress(update ? "rendering the control dictionary and the platform contract" : "holding the documents to the marks")
        let passed = try await TestRun.swift(
            tools.swift, TestManifest(checkout).arguments(for: "docs.check"), environment, reporter,
            scratch: .leased(permit))
        return SuiteResult.Phase(name: update ? "documents rendered" : "documents held", passed: passed)
    }

    /// The samples' listings and the handbook's held to the code they are cut from, every sample's review standing -
    /// or the listings and the review's fingerprints written where `update`, once the notes were read.
    func samples(update: Bool, reporter: BuildReporter) async throws -> SuiteResult.Phase {
        let base = ProcessEnvironment.inherited
        let environment = update ? base.setting("STATEUI_UPDATE_SAMPLES", to: "1") : base.removing("STATEUI_UPDATE_SAMPLES")
        reporter.progress(update ? "writing the samples' listings and their review" : "holding the samples' listings to their code")
        let tests = try TestManifest(checkout).arguments(for: update ? "samples.update" : "samples.check")
        let passed = try await TestRun.swift(
            tools.swift, tests, environment, reporter,
            scratch: .leased(permit))
        return SuiteResult.Phase(name: update ? "samples written" : "samples held", passed: passed)
    }
}
