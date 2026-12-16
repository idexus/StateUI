// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct ValidatedForm: View {
    @State private var field = Control<TextField>()
    @State private var name = ""
    @State private var saved = ""

    var body: some View {
        VStack {
            TextField($name).control(field).accessibilityIdentifier("name")
            Button("Save", policy: .ignoreWhileRunning, action: save).accessibilityIdentifier("save")
            Text(saved).accessibilityIdentifier("saved")
        }
    }

    private func save() async throws {
        guard !name.isEmpty else { _ = try await field.focus(); return }
        saved = name
    }
}
