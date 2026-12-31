// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The part of a field's text that is selected: where it starts and how many characters it holds - none where it
/// is the caret alone.
///
///     @State private var selection = TextSelection()
///
///     TextEditor($draft)
///         .selection($selection)
///
/// Both numbers count characters as a reader sees them, whatever a platform counts its text in. A selection past
/// the text's end is held to the text: `TextSelection(start: 0, count: .max)` selects the lot.
public struct TextSelection: Equatable, Hashable, Sendable, HostRepresentable {
    /// Where the selection starts, and the caret stands, in characters from the text's start.
    public var start: Int

    /// How many characters are selected; nought for the caret alone.
    public var count: Int

    /// A selection of `count` characters from the `start`th; with none said, the caret before the first. A number
    /// below nought is nought.
    public init(start: Int = 0, count: Int = 0) {
        self.start = max(0, start)
        self.count = max(0, count)
    }

    /// The selection back from the two numbers a field reports - its start and its count, each the whole number
    /// nearest. Nil for anything else, so a report that does not read leaves the state alone.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard let numbers = memberValue.numbers, numbers.count == 2,
              let start = Int(nearest: numbers[0]), let count = Int(nearest: numbers[1])
        else { return nil }

        self.init(start: start, count: count)
    }

    /// The start and the count as two numbers, each held to what a number carries whole.
    public var memberValue: MemberValue {
        .numbers([Self.carried(start), Self.carried(count)])
    }

    /// A count as a number that carries it whole: past two to the fifty-third it is that, which no text reaches.
    /// Held as a number, never shifted as a count: a count is thirty-two bits wide on the Web.
    private static func carried(_ count: Int) -> Double {
        min(Double(count), 9_007_199_254_740_992)
    }
}

extension TextSelection: LaneValue {
    /// The start and the count as two lanes.
    public var carried: CarriedForm { .lanes([Self.carried(start), Self.carried(count)]) }

    /// A selection from those two lanes. Nil for any other count, so a report that does not read leaves the state
    /// alone.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == 2,
              let start = Int(nearest: lanes[0]), let count = Int(nearest: lanes[1])
        else { return nil }

        self.init(start: start, count: count)
    }

    /// Two.
    public static var lanes: Int { 2 }
}
