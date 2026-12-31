// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

@MainActor final class TaskRow {
    let id: Int
    let title: String
    @State var done = false
    init(_ id: Int, _ title: String) { self.id = id; self.title = title }
}

struct FilteredTasks: View {
    @State private var rows = [TaskRow(1, "Write"), TaskRow(2, "Read")]
    @State private var pendingOnly = false

    var body: some View {
        VStack {
            Toggle("Pending", isOn: $pendingOnly).accessibilityIdentifier("pending")
            Button("Reverse") { rows.reverse() }.accessibilityIdentifier("reverse")
            Button("Remove last") { _ = rows.popLast() }.accessibilityIdentifier("remove")
            ItemsView(rows.filter { !pendingOnly || !$0.done }, id: \.id) { row in
                Toggle(row.title, isOn: row.$done).accessibilityIdentifier("task.\(row.id)")
            }.height(180)
        }
    }
}
