// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The inspector's colors, measures, words and the one kind of button it has.
@MainActor
enum Look {
    static let ground = Color(light: Color(hex: 0xF7F6FB), dark: Color(hex: 0x1C1A24))
    static let edge = Color(light: Color(hex: 0xD6D2E2), dark: Color(hex: 0x3A3647))
    static let ink = Color(light: Color(hex: 0x1B1A22), dark: Color(hex: 0xECEAF4))
    static let subtle = Color(light: Color(hex: 0x6B6878), dark: Color(hex: 0xA29FB0))
    static let built = Color(light: Color(hex: 0xB4400A), dark: Color(hex: 0xFB923C))
    static let carried = Color(light: Color(hex: 0x15803D), dark: Color(hex: 0x4ADE80))
    static let selected = Color(light: Color(hex: 0xE7E3F3), dark: Color(hex: 0x2E2A3B))

    /// How wide a panel docked at the side stands.
    static let side = 460.0

    /// How far below a window's top a panel at the side begins - the height
    /// of a page's bar, which keeps its buttons clear.
    static let bar = 56.0

    /// One of the inspector's buttons.
    static func action(_ caption: String, _ run: @escaping () -> Void) -> some View {
        Button(caption) { run() }
            .font(.size(12))
            .textColor(ink)
            .background(.transparent)
            .stroke(edge)
            .lineWidth(1)
            .shape(.roundedRectangle(7))
            .padding(horizontal: 10, vertical: 2)
            .margin(start: 0, top: 0, end: 6, bottom: 4)
    }

    /// One of the two pictures at the end of a panel's line along the bottom:
    /// a drawing in a twelve-unit box, the tap, and the word a screen reader
    /// and a script know it by.
    ///
    /// Drawn rather than typed: a font without the glyph draws an empty box.
    ///
    /// - Parameters:
    ///   - picture: the drawing - `expanding`, `folding` or `closing`.
    ///   - words: what it does, in a word.
    ///   - run: what a tap does.
    static func icon(_ picture: PathGeometry, _ words: String, _ run: @escaping () -> Void) -> some View {
        Grid {
            Path(picture)
                .stroke(ink)
                .lineWidth(1.5)
                .lineCap(.round)
                .width(12)
                .height(12)
                .alignment(horizontal: .center, vertical: .center)
                .ignoresInput(true)
        }
        .width(28)
        .height(24)
        .background(.transparent)
        .accessibilityLabel(words)
        .accessibilityIdentifier("stateui.inspector.\(words.lowercased())")
        .onTapped { run() }
    }

    /// Opening a folded panel out: the square a window is enlarged with.
    static let expanding = PathGeometry(from: Point(x: 1.5, y: 1.5)) { path in
        path.line(to: Point(x: 10.5, y: 1.5))
        path.line(to: Point(x: 10.5, y: 10.5))
        path.line(to: Point(x: 1.5, y: 10.5))
        path.close()
    }

    /// Folding it to one line: the bar a window is made small with.
    static let folding = PathGeometry(from: Point(x: 1.5, y: 9)) { path in
        path.line(to: Point(x: 10.5, y: 9))
    }

    /// Closing it: a cross.
    static let closing = PathGeometry(from: Point(x: 2, y: 2)) { path in
        path.line(to: Point(x: 10, y: 10))
        path.move(to: Point(x: 10, y: 2))
        path.line(to: Point(x: 2, y: 10))
    }

    /// One line of the selected render's numbers.
    static func line(_ text: String) -> some View {
        Text(text)
            .font(.size(11))
            .textColor(subtle)
            .lineBreak(.tailTruncation)
    }

    /// How long one scene's part of the host's apply took, where it said.
    static func scene(_ applied: InspectedApply?, at index: Int?) -> Double? {
        guard let applied, let index, index < applied.scenes.count else { return nil }

        return applied.scenes[index]
    }

    /// Microseconds, whole and grouped by thousands.
    static func micros(_ value: Double) -> String {
        let whole = Int(value.rounded())
        var digits = String(whole)
        var grouped = ""

        while digits.count > 3 {
            grouped = " " + digits.suffix(3) + grouped
            digits = String(digits.dropLast(3))
        }

        return digits + grouped + " µs"
    }

    /// Milliseconds as seconds to a tenth.
    static func seconds(_ milliseconds: Double) -> String {
        let tenths = Int((milliseconds / 100).rounded())

        return "\(tenths / 10).\(tenths % 10) s"
    }

    /// A road, in a word.
    static func road(_ road: InspectedPass.Road) -> String {
        switch road {
        case .walk: return "walk"
        case .build: return "build"
        case .complete: return "complete"
        }
    }
}
