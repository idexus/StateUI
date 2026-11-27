// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What an engine sampling a state compares: how many times the sample changed, came or went.
/// Design: docs/design/core/channels.md#two-reader-sets
@MainActor
final class PresentationWatch: EngineWatch, AuthorNamed {
    /// How many times the sample changed, came or went, or a run showed the value elsewhere.
    var revision = 0

    private weak var state: (any AuthorNamed)?

    init(of state: any AuthorNamed) {
        self.state = state
    }

    var stamp: Int { revision }

    var reports: Int { 0 }

    /// What a build's reason calls it: the state by its name, and what of it was read.
    var authorName: String? {
        state?.authorName.map { "\(BuildScope.readable($0)) as shown" }
    }
}
