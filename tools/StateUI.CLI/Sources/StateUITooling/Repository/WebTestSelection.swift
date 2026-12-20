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

    private struct Method {
        let id: String
        let type: String
        let name: String

        init?(_ id: String, product: String) {
            guard id.hasPrefix(product + ".") else { return nil }
            let parts = id.dropFirst(product.count + 1).split(separator: "/", omittingEmptySubsequences: false)
            guard parts.count == 2, parts.allSatisfy(Self.identifier) else { return nil }
            self.id = id
            type = String(parts[0])
            name = String(parts[1])
        }

        private static func identifier(_ part: Substring) -> Bool {
            guard let first = part.unicodeScalars.first, part != "_" else { return false }
            func symbol(_ scalar: Unicode.Scalar) -> Bool {
                scalar.properties.isEmoji && scalar.properties.generalCategory == .otherSymbol
            }
            guard first == "_" || first.properties.isXIDStart || symbol(first) else { return false }
            return part.unicodeScalars.dropFirst().allSatisfy {
                $0.properties.isXIDContinue || symbol($0) || $0 == "\u{200D}" || $0.properties.isEmojiModifier
            }
        }
    }

    /// The inventory and the commands come from the same matching methods.
    /// Design: docs/design/tooling/tests.md#every-name-matches
    func resolve(_ listed: [String], filter: TestFilter?) -> (missing: [String], runs: (node: [String], browser: [String])) {
        let classes = [plan.conformance] + inBrowser
        var methods: [Method] = []
        var missing: [String] = []
        for id in listed {
            if let method = Method(id, product: plan.product) {
                methods.append(method)
            } else if filter == nil, id.contains("/") {
                missing.append(id)
            }
        }
        var node = filter == nil ? methods.filter { !classes.contains($0.type) }.map(\.id) : []
        var browser: [String] = []
        for name in filter?.names ?? classes {
            let parts = name.split(separator: "/")
            let type = String(parts[0])
            let family = filter != nil && parts.count == 1 && !type.hasSuffix("Tests")
            let matches = methods.filter { method in
                if family {
                    let prefix = "test" + name
                    return method.type == plan.conformance && method.name.hasPrefix(prefix)
                        && method.name.dropFirst(prefix.count).allSatisfy(\.isNumber)
                }
                return method.type == type && (parts.count == 1 || method.name == parts[1])
            }
            guard !matches.isEmpty else { missing.append(name); continue }
            if family || name == plan.conformance {
                browser += matches.map(\.id)
            } else if classes.contains(type) {
                browser.append("\(plan.product).\(name)")
            } else {
                node.append("\(plan.product).\(name)")
            }
        }
        return (missing, (node, browser))
    }
}
