// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The openings a workspace has shown. Their content stays on the surface until the opening closes.
@MainActor
final class SplitWorkspaceMemory {
    private(set) var shown: Set<SplitTabID> = []

    /// Remembers this pass's selected openings and forgets closed ones.
    func show(_ selected: some Sequence<SplitTabID>, open: Set<SplitTabID>) {
        shown.formUnion(selected)
        shown.formIntersection(open)
    }
}
