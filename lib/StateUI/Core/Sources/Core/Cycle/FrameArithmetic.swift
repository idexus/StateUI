// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The arithmetic that works a frame out - an engine's run, a layout's placements and its own size. It reads and
/// writes states; while one runs, a command to a channel is refused and said: a handler commands a channel.
/// Design: docs/design/core/channels.md#a-bindings-channel
@MainActor
enum FrameArithmetic {
    /// What works a frame out.
    enum Worker {
        case engine, layout, canvas

        /// How a complaint names it.
        var said: String {
            switch self {
            case .engine: "an engine"
            case .canvas: "a canvas drawing"
            case .layout: "a layout's arithmetic"
            }
        }
    }

    // A nonisolated post must check where it was requested, before the next turn loses that context.
    @TaskLocal nonisolated private static var drawing = false

    nonisolated static func admitsWrite() -> Bool {
        guard drawing else { return true }
        complain("A canvas drawing cannot write state. Change the state in an event handler.", code: .stateWriteRefused)
        return false
    }

    /// What runs now; nil outside any.
    private(set) static var running: Worker?

    /// The engine whose run it is, by its number: what a write of a host-animated state is that engine's by.
    private(set) static var engine: Int?

    /// Runs `body` as no arithmetic's: a handler begun while a frame is worked out - an event a view raises as
    /// it is measured - is a handler still, commands a channel as any does and writes as itself.
    static func outside<T>(_ body: () -> T) -> T {
        mark(nil, engine: nil, body)
    }

    /// Runs `arithmetic` as `place`'s.
    static func run<T>(as place: Worker, _ arithmetic: () -> T) -> T {
        mark(place, engine: nil, arithmetic)
    }

    /// Runs `arithmetic` as the engine `id`'s.
    static func run<T>(engine id: Int, _ arithmetic: () -> T) -> T {
        mark(.engine, engine: id, arithmetic)
    }

    private static func mark<T>(_ place: Worker?, engine id: Int?, _ body: () -> T) -> T {
        let outer = (running, engine)
        (running, engine) = (place, id)
        defer { (running, engine) = outer }
        if place == .canvas { return $drawing.withValue(true, operation: body) }
        if place == nil && drawing { return $drawing.withValue(false, operation: body) }
        return body()
    }
}
