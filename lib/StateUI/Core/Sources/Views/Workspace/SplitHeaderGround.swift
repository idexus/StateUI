// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The ground under a group's header while its content reaches under it: the `.panelHeader` style's, which is the
/// panel's own ground until the application files its own.
struct SplitHeaderGround: View {
    var body: some View {
        Surface().style(.panelHeader)
    }
}
