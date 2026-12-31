// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// What a test's window does on a host, walked through the host's own driver: a click counted, words typed and a
/// switch turned reaching their states, a view found by its handle - so an application's test reads alike on every
/// host and with no toolkit.
/// Design: docs/design/host/testing.md#the-same-test-on-every-host
@_spi(Host) @MainActor public enum TestWindowWalk {
    static var form: TestScenario<FormPage> {
        TestScenario(id: "form.greeting", intent: "Type a name and turn on the lamp", page: { FormPage() }, steps: [
            .perform(.type("Ada"), on: "form.name"),
            .perform(.toggle, on: "form.lamp"),
            .expect("form.greeting", TextElementContract.text, "Hello, Ada - lit")
        ])
    }

    static var drag: TestScenario<DragPage> {
        TestScenario(id: "drag.local", intent: "Carry one value and finish exactly once", page: { DragPage() }, steps: [
            .perform(.pressDown(at: Point(x: 4, y: 4)), on: "drag.source"),
            .perform(.drag(to: Point(x: 54, y: 24)), on: "drag.source"),
            .perform(.lift, on: "drag.source"),
            .expect("drag.result", TextElementContract.text, "17 once")
        ])
    }

    /// What went otherwise than the walk expects on the host `driver` drives; none where everything held.
    public static func failures(on driver: any HostDriver) -> [String] {
        var failures: [String] = []
        func expect<Value: Equatable>(_ held: Value?, _ wanted: Value, _ what: String) {
            if held != wanted { failures.append("\(what): \(wanted) expected, \(held.map { "\($0)" } ?? "none") held") }
        }
        do {
            let counter = TestWindow(driver: driver, motionLaw: .none) { CounterPage() }
            let button = try counter.element("counter.add")
            try button.performNow(.activate)
            try button.performNow(.activate)
            expect(try button.value(TextElementContract.text), "Clicked 2 times", "a click counted")

            try form.run(on: driver)
            let model = driver as? ToolkitlessDriver
            let previous = model?.layout
            model?.layout = TestLayout(size: Size(width: 320, height: 240))
            defer { model?.layout = previous }
            try drag.run(on: driver)

            let page = HandlePage()
            var disappeared = false
            var destroyed = 0
            let handled = TestWindow(driver: driver, motionLaw: .none) {
                page.onDisappearing { disappeared = true }.onDestroying { destroyed += 1 }
            }
            let field = try handled.element(page.name)
            try field.performNow(.type("Grace"))
            expect(try field.value(TextElementContract.text), "Grace", "a view found by its handle")

            try handled.closeNow()
            try handled.closeNow()
            expect(disappeared, true, "the page heard its window closed")
            expect(destroyed, 1, "the page was destroyed once")
            if (try? field.value(TextElementContract.text)) != nil { failures.append("a closed window still held a view") }
        } catch {
            failures.append("\(error)")
        }
        return failures
    }
}

/// A button counting its clicks.
struct CounterPage: View {
    @State private var clicks = 0

    var body: some View {
        Button("Clicked \(clicks) time\(clicks == 1 ? "" : "s")") { clicks += 1 }
            .accessibilityIdentifier("counter.add")
    }
}

/// A field, a switch, and the greeting both make - and two views of one identifier.
struct FormPage: View {
    @State private var name = ""
    @State private var lit = false

    var body: some View {
        VStack {
            TextField($name).accessibilityIdentifier("form.name")
            Toggle($lit).accessibilityIdentifier("form.lamp")
            Text("Hello, \(name) - \(lit ? "lit" : "dark")").accessibilityIdentifier("form.greeting")
            Text("One").accessibilityIdentifier("form.twice")
            Text("Two").accessibilityIdentifier("form.twice")
        }
    }
}

/// A field, and the handle of it the page keeps.
struct HandlePage: View {
    @State var name = Control<TextField>()
    @State private var words = ""

    var body: some View {
        TextField($words).control(name)
    }
}
