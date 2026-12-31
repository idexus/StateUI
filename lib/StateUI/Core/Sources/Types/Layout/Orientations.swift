// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A flag set, its bits numbered by StateUI: append a flag, never insert one.
// Design: docs/design/types/vocabularies.md#flag-sets-carry-bits

/// The orientations on the screen something takes: across, up and down, both - `.all` - or none, `[]`. A
/// `ScrollView` scrolls along them, and stands at its beginning with none; a view the hand drags by itself follows
/// the hand along them.
///
///     ScrollView { … }.orientations(.horizontal)
///     Rectangle().interaction(.drag(.all))
///
/// A scroller that says none of it scrolls up and down.
public struct Orientations: OptionSet, Sendable {
    /// The orientation bits.
    public let rawValue: Int32

    /// From the raw bits. `.vertical`, `.horizontal` and `.all` are the ordinary way in.
    public init(rawValue: Int32) {
        self.rawValue = rawValue
    }

    /// Sideways.
    public static let horizontal = Orientations(rawValue: 1 << 0)

    /// Up and down - what a scroller does when nothing is said.
    public static let vertical = Orientations(rawValue: 1 << 1)

    /// Both ways at once.
    public static let all: Orientations = [.horizontal, .vertical]
}

extension Orientations: HostRepresentable {}
extension Orientations: StateChoice {}
