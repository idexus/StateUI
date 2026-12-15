// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct ReviewDesk: View {
    @State private var draft = "A👩🏽‍💻B"
    @State private var selection = TextSelection()
    @State private var userChanges = 0

    var body: some View {
        VStack {
            TextEditor($draft)
                .selection($selection)
                .onEvent(TextInputContract.selectionChanged) { _ in
                    userChanges += 1
                }
                .accessibilityIdentifier("note")

            Text("Selected \(selection.count), changes \(userChanges)")
                .accessibilityIdentifier("status")

            Button("Go to end") { selection = TextSelection(start: draft.count) }
                .accessibilityIdentifier("end")
        }
    }
}
