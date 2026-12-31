// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct NoteReader: View {
    @State private var path: [Int] = []

    var body: some View {
        NavigationStack($path) {
            Button("Read note") { path.append(7) }
                .accessibilityIdentifier("read")
                .safeAreaInset(edge: .top) {
                    Text("Inbox").accessibilityIdentifier("inbox")
                }
                .pageTitle("Notes")
        } destination: { id in
            VStack {
                Text("Note \(id)").accessibilityIdentifier("note")
                Button("Return to inbox") { path.removeAll() }
                    .accessibilityIdentifier("back")
            }
        }
    }
}
