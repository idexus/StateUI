// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// Browser-only classes in execution order. All other tests run in Node.
struct WebTestSelection {
    let plan: HostTestPlan
    let inBrowser: [String]

    private struct Browser: Decodable {
        let schemaVersion: Int
        let classes: [String]
    }

    init(_ plan: HostTestPlan) throws {
        self.plan = plan
        guard let file = plan.entry.browser else {
            throw ToolingError(.invalidConfiguration, "Missing browser configuration.")
        }
        let url = try FolderFiles.place(file, in: plan.package)
        guard let data = try? Data(contentsOf: url), let spec = try? JSONDecoder().decode(Browser.self, from: data),
              spec.schemaVersion == 1, Set(spec.classes).count == spec.classes.count,
              spec.classes.allSatisfy({ $0.wholeMatch(of: /[A-Za-z_][A-Za-z0-9_]*/) != nil }) else {
            throw ToolingError(.invalidConfiguration, "Invalid browser test order at \(url.path).")
        }
        inBrowser = spec.classes
    }

    /// The tests `listed` split where they run - the browser's the conformance families and the host's classes that
    /// need one, Node's the rest - or, `filter`ed, the class, test or family it names where it belongs.
    func split(_ listed: [String], filter: TestFilter?) -> (node: [String], browser: [String]) {
        let conformance = "\(plan.product).\(plan.conformance)"
        let browserClasses = [conformance] + inBrowser.map { "\(plan.product).\($0)" }
        let needsBrowser = { (test: String) in browserClasses.contains { test == $0 || test.hasPrefix($0 + "/") } }
        guard let filter else {
            return (listed.filter { !needsBrowser($0) }, listed.filter { $0.hasPrefix(conformance + "/") } + inBrowser.map { "\(plan.product).\($0)" })
        }
        var node: [String] = []
        var browser: [String] = []
        for name in filter.names {
            // The conformance class whole is every family, each a program of its own, as an unfiltered run has them:
            // one program holding them all strands the handlers its later families resume.
            if "\(plan.product).\(name)" == conformance {
                browser += listed.filter { $0.hasPrefix(conformance + "/") }
                continue
            }
            // A family's name selects its test, or each of its parts: `testVisualElement1`, …
            let family = listed.filter { test in
                test.hasPrefix("\(conformance)/test\(name)") && test.dropFirst("\(conformance)/test\(name)".count).allSatisfy(\.isNumber)
            }
            let named = "\(plan.product).\(name)"
            if !family.isEmpty { browser += family } else if needsBrowser(named) { browser.append(named) } else { node.append(named) }
        }
        return (node, browser)
    }

    /// What `filter` asks for that `listed` holds no test of - a family, a class or a test; unfiltered, the
    /// conformance class and every class the browser runs, so an empty listing lacks them and a class gone from the
    /// package is said, never run as none.
    func missing(_ listed: [String], filter: TestFilter?) -> [String] {
        let conformance = "\(plan.product).\(plan.conformance)"
        // A class the manifest names is a class with a test listed; a family stands only for a name a filter gives.
        func holds(_ name: String, family: Bool) -> Bool {
            let named = "\(plan.product).\(name)"
            let test = "\(conformance)/test\(name)"
            return listed.contains { listed in
                listed == named || listed.hasPrefix(named + "/")
                    || family && listed.hasPrefix(test) && listed.dropFirst(test.count).allSatisfy(\.isNumber)
            }
        }
        guard let filter else { return ([plan.conformance] + inBrowser).filter { !holds($0, family: false) } }
        return filter.names.filter { !holds($0, family: true) }
    }
}
