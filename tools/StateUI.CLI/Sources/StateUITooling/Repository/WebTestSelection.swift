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

    func lists(_ id: String) -> Bool {
        id.utf8.starts(with: (plan.product + ".").utf8)
    }

    private struct Method {
        let id: String
        let type: String
        let name: String

        init?(_ id: String, product: String) {
            let parts = id.unicodeScalars.dropFirst(product.unicodeScalars.count + 1)
                .split(separator: "/", omittingEmptySubsequences: false)
            guard parts.count == 2, parts.allSatisfy(Self.identifier) else { return nil }
            self.id = id
            type = String(parts[0])
            name = String(parts[1])
        }

        /// Swift's ordinary identifier heads and continuation scalars.
        /// Design: docs/design/tooling/tests.md#every-name-matches
        private static func identifier(_ scalars: Substring.UnicodeScalarView) -> Bool {
            guard let first = scalars.first, head(first.value), first != "_" || scalars.count > 1 else { return false }
            return scalars.dropFirst().allSatisfy {
                switch $0.value {
                case 48...57, 0x300...0x36F, 0x1DC0...0x1DFF, 0x20D0...0x20FF, 0xFE20...0xFE2F: true
                default: head($0.value)
                }
            }
        }

        private static func head(_ value: UInt32) -> Bool {
            switch value {
            case 65...90, 95, 97...122,
                 0xA8, 0xAA, 0xAD, 0xAF, 0xB2...0xB5, 0xB7...0xBA, 0xBC...0xBE, 0xC0...0xD6, 0xD8...0xF6,
                 0xF8...0x2FF, 0x370...0x167F, 0x1681...0x180D, 0x180F...0x1DBF, 0x1E00...0x1FFF,
                 0x200B...0x200D, 0x202A...0x202E, 0x203F...0x2040, 0x2054, 0x2060...0x20CF, 0x2100...0x218F,
                 0x2460...0x24FF, 0x2776...0x2793, 0x2C00...0x2DFF, 0x2E80...0x2FFF, 0x3004...0x3007,
                 0x3021...0x302F, 0x3031...0x303F, 0x3040...0xD7FF, 0xF900...0xFD3D, 0xFD40...0xFDCF,
                 0xFDF0...0xFE1F, 0xFE30...0xFE44, 0xFE47...0xFFFD: true
            case 0x10000...0xEFFFD: value & 0xFFFF <= 0xFFFD
            default: false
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
            if lists(id), let method = Method(id, product: plan.product) {
                methods.append(method)
            } else if filter == nil, id.unicodeScalars.contains("/") {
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
