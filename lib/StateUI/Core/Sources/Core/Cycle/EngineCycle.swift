// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What one run of an engine is handed, on the display's frame. This library's own.
public struct EngineCycle: Sendable {
    /// Seconds on the display's clock, as the host tells them; never before the last cycle's.
    public var nowSeconds: Double { now / 1000 }

    /// Seconds since this engine last ran - nought or more, never more than
    /// `mostElapsedSeconds`. Per engine: one that did not run is told the time it missed.
    public var elapsedSeconds: Double { elapsed / 1000 }

    /// The display's clock, in the host's milliseconds.
    let now: Double

    /// Milliseconds since this engine last ran.
    let elapsed: Double

    /// The most one cycle is told elapsed: a tenth of a second. A longer gap is an
    /// application that was asleep, and an animation interrupted that long arrives.
    public static let mostElapsedSeconds = mostElapsedMilliseconds / 1000

    /// The same, on the host's clock.
    static let mostElapsedMilliseconds = 100.0

    /// How many cycles this board has run, this one included.
    public let count: UInt64

    /// Whether the user asked for less motion, which every engine that draws motion
    /// answers.
    public let reducesMotion: Bool
}
