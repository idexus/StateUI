# Retry a failed request once

<!-- stateui-explain ApplicationSession.send TestResponses.send -->

**The request.** A page fetches a note and says Failed where it cannot. Retry
asks again; two quick presses ask once. Reset returns the page to Ready, and
an answer that comes after it changes nothing.

## What to choose

| A second press while one is under way | Policy |
| --- | --- |
| is let go: a retry, a save | `.ignoreWhileRunning` |
| replaces the first: a search | `.cancelPrevious` |

The late answer needs one thing more. Reset is another button, so no policy
ends the request. `load` keeps the `revision` it began with, Reset raises it,
and an answer to an older one is dropped. The error is caught where the user
reads it ([concurrency](../interface/concurrency.md),
[requests](../interface/asking-the-platform.md#requests-to-a-server)).

A page that also loads as it appears calls the same `load` from `.onCreated`. That
is a second source of the same work, with a run of its own: keep a `Gate` for the
button, and let the `revision` decide whose answer, error and spinner count.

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
    }

    private func load() async throws {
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

Both compile, and neither shows with a fast server.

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
```

Three answers are given in order: a failure, a success, and one the test holds
back until after Reset. `perform(.activate)` ends once its handler has, so the
test waits for `first` before it reads the page: read sooner, *Ready* would pass
whether or not the late answer was refused. `send(.activate)` is a press nobody
waits for, here the second one, and a second request would fail the test by itself.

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
