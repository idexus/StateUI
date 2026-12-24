# Retry a failed request once

<!-- stateui-explain ApplicationSession.send TestResponses.send -->

**The request.** A page fetches a note as it opens, and says Failed where it
cannot. Retry asks again; two quick presses ask once. Reset returns the page to
Ready. An answer nobody waits for any more changes nothing: one that comes after
Reset, or the first one after Retry has brought its own.

## What to choose

| A second press while one is under way | Policy |
| --- | --- |
| is let go: a retry, a save | `.ignoreWhileRunning` |
| replaces the first: a search | `.cancelPrevious` |

The late answer needs one thing more. The first load, Retry and Reset are three
handlers, so no policy ends one for another. Every `load` raises the `revision`
before it asks and keeps the number; Reset raises it too. An answer, or an error,
with an older number is dropped. The error is caught where the user reads it
([concurrency](../interface/concurrency.md),
[requests](../interface/asking-the-platform.md#requests-to-a-server)).

## The code

[RetryPage.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RetryPage.swift):

```swift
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
```

## The slip to avoid

| Written instead | What one sees |
| --- | --- |
| `policy: .runConcurrently` | two requests for two quick presses. The test says *Expected no further requests, received sendRequest* |
| no `revision` | Ready turns into an old answer a moment after Reset. The test says *expected Optional("Ready"), got Optional("X")* |
| `revision` raised by Reset alone | the first load, slow and failing, replaces what Retry brought. The test says *expected Optional("OK"), got Optional("Failed")* |

All three compile, and a quick look shows none of them: hold a request open in the test, as below, to see what a second
press does and which answer the page keeps.

## The test

[RetryPageTests.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/RetryPageTests.swift):

```swift quote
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

    func testTheFirstLoadComingLateLeavesTheRetrysAnswer() async throws {
        var replies = TestResponses()
        var pending: CheckedContinuation<HTTPResponse, Never>?
        replies.send { _ in await withCheckedContinuation { pending = $0 } }
        replies.send { _ in HTTPResponse(status: 200, body: [79, 75]) }
        let window = try await TestWindow(configuration: .init(responses: replies)) { RetryPage() }
        let reply = try XCTUnwrap(pending)
        try await window.element("retry").perform(.activate)
        try window.element("result").expect(TextElementContract.text, "OK")
        reply.resume(returning: HTTPResponse(status: 500))
        for _ in 0..<30 { try await window.flush() }
        try window.element("result").expect(TextElementContract.text, "OK")
        try await window.close()
    }
}
```

In the first test three answers are given in order: a failure as the page opens, a
success, and one the test holds back until after Reset. `perform(.activate)` ends
once its handler has, so the test waits for `first` before it reads the page: read
sooner, *Ready* would pass whether or not the late answer was refused.
`send(.activate)` is a press nobody waits for, here the second one, and a second
request would fail the test by itself. The second test holds the first load back
instead, and lets it fail after Retry has succeeded.

## Run it

Copy both files into the application's `Tests/`, then, in its folder:

```sh
stateui test run --suite Notes --filter RetryPageTests
```

In a StateUI checkout the test is there already:

```sh
stateui repo test --suite testing --filter RetryPageTests
```

[All recipes](README.md#recipes)
