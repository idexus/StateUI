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
              spec.schemaVersion == 1, Set(spec.classes.map(TestName.init)).count == spec.classes.count,
              spec.classes.allSatisfy({ SwiftIdentifier.accepts($0[...].unicodeScalars) }) else {
            throw ToolingError(.invalidConfiguration, "Invalid browser test order at \(url.path).")
        }
        inBrowser = spec.classes
    }

    func lists(_ id: String) -> Bool {
        id.unicodeScalars.starts(with: (plan.product + ".").unicodeScalars)
    }

    private struct Method {
        let id: String
        let type: String
        let name: String

        init?(_ id: String, product: String) {
            let parts = id.unicodeScalars.dropFirst(product.unicodeScalars.count + 1)
                .split(separator: "/", omittingEmptySubsequences: false)
            guard parts.count == 2, parts.allSatisfy(SwiftIdentifier.accepts) else { return nil }
            self.id = id
            type = String(parts[0])
            name = String(parts[1])
        }
    }

    /// The inventory and the commands come from the same matching methods.
    /// Design: docs/design/tooling/tests.md#every-name-matches
    func resolve(_ listed: [String], filter: TestFilter?) -> (missing: [String], runs: (node: [String], browser: [String])) {
        let classes = [plan.conformance] + inBrowser
        let browserClasses = Set(classes.map(TestName.init))
        var methods: [Method] = []
        var missing: [String] = []
        for id in listed {
            if lists(id), let method = Method(id, product: plan.product) {
                methods.append(method)
            } else if filter == nil, id.unicodeScalars.contains("/") {
                missing.append(id)
            }
        }
        var node = filter == nil ? methods.filter { !browserClasses.contains(TestName($0.type)) }.map(\.id) : []
        var browser: [String] = []
        for name in filter?.names ?? classes {
            let parts = name.unicodeScalars.split(separator: "/").map(String.init)
            let type = String(parts[0])
            let family = filter != nil && parts.count == 1 && !TestFilter.isClass(type)
            let matches = methods.filter { method in
                if family {
                    return TestName(method.type) == TestName(plan.conformance) && TestFilter.matchesFamily(name, method: method.name)
                }
                return TestName(method.type) == TestName(type) && (parts.count == 1 || TestName(method.name) == TestName(parts[1]))
            }
            guard !matches.isEmpty else { missing.append(name); continue }
            if family || TestName(name) == TestName(plan.conformance) {
                browser += matches.map(\.id)
            } else if browserClasses.contains(TestName(type)) {
                browser.append("\(plan.product).\(name)")
            } else {
                node.append("\(plan.product).\(name)")
            }
        }
        return (missing, (node, browser))
    }
}
