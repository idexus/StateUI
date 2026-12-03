// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The size a group, branch or region takes along its parent's axis, as an archive or a bookmark keeps it: its
/// length - `kind` `fixed`, `automatic` or `proportional`, `value` its points or share - its bounds, and what the user
/// made of it (`adjusted`, nil where they left it). A layout takes back only a size that is one.
/// Design: docs/design/core/workspace.md#an-archive
struct SplitSize: Codable, Hashable, Sendable {
    var kind: String
    var value: Double
    var minimum: Double
    var maximum: Double?
    var adjusted: Adjusted?

    /// The length the user adjusted it to.
    struct Adjusted: Codable, Hashable, Sendable {
        var kind: String
        var value: Double
    }
}
