// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The paths SwiftPM selected for one Android target, shared by the APK and the API check.
struct AndroidSDK: Sendable {
    let name: String
    let triple: String
    let ndk: URL
    let root: String
    let resources: String

    var runtime: URL { URL(fileURLWithPath: resources).appendingPathComponent("android") }

    init(name: String, triple: String, ndk: URL, configuration: String) throws {
        func path(_ key: String) throws -> String {
            let prefix = key + ": "
            let line = configuration.split(whereSeparator: \.isNewline).first { $0.hasPrefix(prefix) }
            guard let path = line.map({ String($0.dropFirst(prefix.count)) }), (path as NSString).isAbsolutePath else {
                throw ToolingError(.missingToolchain, "SwiftPM reported no \(key) for \(name) and \(triple).")
            }
            return path
        }
        self.name = name
        self.triple = triple
        self.ndk = ndk
        root = try path("sdkRootPath")
        resources = try path("swiftResourcesPath")
    }
}
