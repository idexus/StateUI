// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Converts the path data of an SVG figure into Swift source without loading StateUI.
public enum PathImport {
    /// Returns one PathGeometry expression or throws at the first unreadable argument.
    public static func swift(from data: String) throws -> String {
        var parser = Parser(input: Array(data))
        return try parser.expression()
    }

    private struct Invalid: Error, CustomStringConvertible {
        let position: Int
        var description: String { "Invalid SVG path data at character \(position + 1)." }
    }

    private struct Point: CustomStringConvertible {
        var x = 0.0
        var y = 0.0

        var description: String { "Point(x: \(number(x)), y: \(number(y)))" }
    }

    private static func number(_ value: Double) -> String {
        let text = String(value)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }

    private struct Parser {
        let input: [Character]
        var index = 0
        var current = Point()
        var start = Point()
        var cubic: Point?
        var quadratic: Point?
        var acceptsComma = false

        var next: Character? { index < input.count ? input[index] : nil }
        var invalid: Invalid { Invalid(position: index) }

        mutating func spaces() {
            while next?.isWhitespace == true { index += 1 }
        }

        mutating func argument() {
            spaces()
            if acceptsComma, next == "," {
                index += 1
                spaces()
            }
            acceptsComma = true
        }

        mutating func digits() {
            while let digit = next, digit.isASCII, digit.isNumber { index += 1 }
        }

        mutating func scalar() throws -> Double {
            argument()
            let first = index
            if next == "+" || next == "-" { index += 1 }
            digits()
            if next == "." {
                index += 1
                digits()
            }
            if next == "e" || next == "E" {
                index += 1
                if next == "+" || next == "-" { index += 1 }
                digits()
            }
            guard let value = Double(String(input[first..<index])), value.isFinite else { throw Invalid(position: first) }
            return value
        }

        // Two flags can touch each other and the next coordinate.
        mutating func flag() throws -> Bool {
            argument()
            guard next == "1" || next == "0" else { throw invalid }
            defer { index += 1 }
            return next == "1"
        }

        mutating func point(relative: Bool) throws -> Point {
            let origin = relative ? current : Point()
            return try checked(Point(x: origin.x + scalar(), y: origin.y + scalar()))
        }

        func checked(_ p: Point) throws -> Point {
            guard p.x.isFinite, p.y.isFinite else { throw invalid }
            return p
        }

        func reflected(_ control: Point?) throws -> Point {
            guard let control else { return current }
            return try checked(Point(x: current.x + (current.x - control.x), y: current.y + (current.y - control.y)))
        }

        mutating func expression() throws -> String {
            var lines: [String] = []
            var active: Character?
            spaces()
            guard next == "M" || next == "m" else { throw invalid }
            while let token = next {
                if token.isLetter {
                    guard "MmLlHhVvCcSsQqTtAaZz".contains(token) else { throw invalid }
                    active = token
                    index += 1
                    acceptsComma = false
                }
                guard let command = active else { throw invalid }
                let relative = command.isLowercase
                let kind = command.uppercased()
                let end: Point
                var nextCubic: Point?
                var nextQuadratic: Point?
                let operation: String
                switch kind {
                case "M":
                    end = try point(relative: relative)
                    start = end
                    active = relative ? "l" : "L"
                    operation = "move(to: \(end))"
                case "L", "H", "V":
                    if kind == "L" {
                        end = try point(relative: relative)
                    } else if kind == "H" {
                        end = try checked(Point(x: (relative ? current.x : 0) + scalar(), y: current.y))
                    } else {
                        end = try checked(Point(x: current.x, y: (relative ? current.y : 0) + scalar()))
                    }
                    operation = "line(to: \(end))"
                case "Q", "T":
                    let control = try kind == "Q" ? point(relative: relative) : reflected(quadratic)
                    nextQuadratic = control
                    end = try point(relative: relative)
                    operation = "quadratic(to: \(end), control: \(control))"
                case "C", "S":
                    let first = try kind == "C" ? point(relative: relative) : reflected(cubic)
                    let second = try point(relative: relative)
                    nextCubic = second
                    end = try point(relative: relative)
                    operation = "cubic(to: \(end), control1: \(first), control2: \(second))"
                case "A":
                    let x = try abs(scalar()), y = try abs(scalar()), angle = try scalar()
                    let size = try flag() ? "large" : "small"
                    let sweep = try flag() ? "clockwise" : "counterclockwise"
                    end = try point(relative: relative)
                    operation = "arc(to: \(end), radii: Size(width: \(number(x)), height: \(number(y))), "
                        + "rotation: \(number(angle)), size: .\(size), sweep: .\(sweep))"
                case "Z":
                    end = start
                    active = nil
                    operation = "close()"
                default: throw invalid
                }
                lines.append(lines.isEmpty ? "PathGeometry(from: \(start)) { path in" : "    path.\(operation)")
                current = end
                cubic = nextCubic
                quadratic = nextQuadratic
                spaces()
            }
            if lines.count == 1 { return "PathGeometry(from: \(start))" }
            return (lines + ["}"]).joined(separator: "\n")
        }
    }
}
