// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The panel behind one group's header and content, in the workspace's panel shape and the theme's colors.
struct SplitPanel: View {
    let shape: BoxShape

    var body: some View {
        // Its ground and outline are the `.panel` style's: the library's until the application files its own.
        Surface().style(.panel).shape(shape)
    }
}
