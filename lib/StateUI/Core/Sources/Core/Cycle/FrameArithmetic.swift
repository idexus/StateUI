// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The arithmetic that works a frame out - an engine's run, a layout's placements and its own size. It reads and
/// writes states; while one runs, a command to a channel is refused and said: a handler commands a channel.
/// Design: docs/design/core/journeys.md#a-bindings-channel
@MainActor
enum FrameArithmetic {
    /// What works a frame out.
    enum Place {
        case engine, layout

        /// How a complaint names it.
        var said: String {
            switch self {
            case .engine: "an engine"
            case .layout: "a layout's arithmetic"
            }
        }
    }

    /// What runs now; nil outside any.
    private(set) static var running: Place?

    /// Runs `body` as no arithmetic's: a handler begun while a frame is worked out - an event a view raises as
    /// it is measured - is a handler still, and commands a channel as any does.
    static func outside<T>(_ body: () -> T) -> T {
        let outer = running
        running = nil
        defer { running = outer }
        return body()
    }

    /// Runs `arithmetic` as `place`'s.
    static func run<T>(as place: Place, _ arithmetic: () -> T) -> T {
        let outer = running
        running = place
        defer { running = outer }
        return arithmetic()
    }
}
