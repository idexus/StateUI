// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The host-specific part of the checkout’s test manifest.
struct HostTestPlan: Sendable {
    let entry: TestManifest.Suite
    let package: URL
    let product: String
    let conformance: String
    let apiModules: [String]

    init(_ checkout: URL, _ host: HostFamily) throws {
        entry = try TestManifest(checkout).suite("host:" + host.rawValue)
        guard entry.runner == .host, let path = entry.package, let product = entry.product,
              let conformance = entry.conformance, let modules = entry.apiModules,
              !modules.isEmpty, Set(modules).count == modules.count,
              modules.allSatisfy({ $0.wholeMatch(of: /[A-Za-z_][A-Za-z0-9_]*/) != nil }) else {
            throw ToolingError(.invalidConfiguration, "Missing test configuration for \(host.rawValue).")
        }
        package = checkout.appendingPathComponent(path)
        apiModules = modules
        self.product = product
        self.conformance = conformance
    }

    func filter(_ families: [String]?) -> String {
        ((families ?? [conformance]) + [entry.declarations].compactMap { $0 }).joined(separator: ",")
    }
}
