// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `BackgroundElementContract` on a host, on each element wearing the tier, in the place it stands.
@_spi(Host) public enum BackgroundElementFamily: ConformanceFamily {
    public static let name = "BackgroundElement"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.holds(BackgroundElementContract.background, on: "TextSpan", .color(.yellow), then: .color(.cyan)),
        ] + (
            WindowFamily.written + TextSpanFamily.written + BarItemElementCases.written + PageElementFamily.written
                + VisualElementFamily.written
        ).proving(BackgroundElementContract.self)
    }
}
