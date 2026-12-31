// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct RecordDetail: View {
    @State private var ids = [10, 20]
    @State private var selected: Int?
    @State private var opened: Int?

    var body: some View {
        VStack {
            ItemsView(ids) { id in
                Text("Record \(id)").accessibilityIdentifier("record.\(id)")
            }
            .selection($selected)
            .onItemActivated { opened = $0 }
            .height(120)
            Button("Remove open record", action: remove).accessibilityIdentifier("remove")
            Text(opened.map { "Record \($0)" } ?? "No selection").accessibilityIdentifier("detail")
        }
    }

    private func remove() {
        ids.removeAll { $0 == opened }
        selected = nil
        opened = nil
    }
}
