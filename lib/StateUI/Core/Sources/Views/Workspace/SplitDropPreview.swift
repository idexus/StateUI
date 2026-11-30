// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Where a carried tab or group would stand: the panel it would leave, tinted in the accent color. It takes no input
/// and is no part of what assistive technology reads.
struct SplitDropPreview: View {
    let shape: BoxShape

    var body: some View {
        Surface(.accent)
            .shape(shape)
            .opacity(0.25)
            .ignoresInput(true)
            .accessibilityPresence(.hiddenWithContents)
    }
}
