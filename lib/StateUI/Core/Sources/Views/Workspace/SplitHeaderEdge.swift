// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The line at the foot of a group's header's ground while rows pass under it, in the panel's outline color.
struct SplitHeaderEdge: View {
    var body: some View {
        Surface().style(.panelHeaderEdge)
    }
}
