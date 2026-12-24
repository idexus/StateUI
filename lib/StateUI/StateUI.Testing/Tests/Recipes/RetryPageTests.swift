// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class RetryPageTests: XCTestCase {
    func testBehavior() async throws {
        var replies = TestResponses()
        replies.send { _ in HTTPResponse(status: 500) }
        replies.send { _ in HTTPResponse(status: 200, body: [79, 75]) }
        var pending: CheckedContinuation<HTTPResponse, Never>?
        replies.send { _ in await withCheckedContinuation { pending = $0 } }
        let window = try await TestWindow(configuration: .init(responses: replies)) { RetryPage() }
        let retry = try window.element("retry")
        try await retry.perform(.activate)
        try window.element("result").expect(TextElementContract.text, "Failed")
        try await retry.perform(.activate)
        try window.element("result").expect(TextElementContract.text, "OK")
        let first = Task { try await retry.perform(.activate) }
        for _ in 0..<30 {
            guard pending == nil else { break }
            try await window.flush()
        }
        let reply = try XCTUnwrap(pending)
        try retry.send(.activate)
        try await window.flush()
        try await window.element("reset").perform(.activate)
        reply.resume(returning: HTTPResponse(status: 200, body: [88]))
        try await first.value
        try window.element("result").expect(TextElementContract.text, "Ready")
        try await window.close()
    }
}
