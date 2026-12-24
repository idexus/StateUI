// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

struct RetryPage: View {
    @Environment(\.application) private var app
    @State private var status = "Ready"
    @State private var revision = 0

    var body: some View {
        VStack {
            Text(status).accessibilityIdentifier("result")
            Button("Retry", policy: .ignoreWhileRunning, action: load).accessibilityIdentifier("retry")
            Button("Reset") { revision += 1; status = "Ready" }.accessibilityIdentifier("reset")
        }
        .onCreated { try await load() }
    }

    private func load() async throws {
        revision += 1
        let start = revision
        status = "Loading"
        do {
            let response = try await app.send(HTTPRequest("https://example.test/notes"))
            if start == revision { status = response.status == 200 ? response.text : "Failed" }
        } catch {
            if start == revision { status = "Failed" }
        }
    }
}
