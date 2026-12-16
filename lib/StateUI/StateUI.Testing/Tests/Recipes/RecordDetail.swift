// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct RecordDetail: View {
    @State private var ids = [10, 20]
    @State private var selected: Int?

    var body: some View {
        VStack {
            ItemsView(ids) { id in
                Button("Show \(id)") { selected = id }.accessibilityIdentifier("show.\(id)")
            }.height(120)
            Button("Remove") {
                ids.removeAll { $0 == selected }
                selected = nil
            }.accessibilityIdentifier("remove")
            Text(selected.map { "Record \($0)" } ?? "No selection").accessibilityIdentifier("detail")
        }
    }
}
