// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The panel behind one group's header and content, in the workspace's panel shape and the theme's colors.
struct SplitPanel: View {
    let shape: BoxShape

    var body: some View {
        Surface(Color(light: Color(hex: 0xF5F5F7), dark: Color(hex: 0x2A2A2D)))
            .shape(shape)
            .stroke(Color(light: Color(hex: 0xD1D1D6), dark: Color(hex: 0x3A3A3C)))
            .lineWidth(1)
    }
}
