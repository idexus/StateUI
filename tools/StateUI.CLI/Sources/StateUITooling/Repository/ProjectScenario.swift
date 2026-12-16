// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// A named, runnable test in the selected project's inventory.
public struct ProjectScenario: Codable, Sendable {
    /// Stable name within the selected target.
    public let id: String
    /// What a successful run proves.
    public let intent: String
    /// Host of a native scenario. Nil runs the model.
    public let host: HostFamily?
    /// Suite as listed for this host.
    public let suite: String
    /// Exact class and test method.
    public let test: String
    /// Optional test of the initial state alone.
    public let start: String?
    /// Initial conditions described by the test owner.
    public let initial: String
}

extension ToolingService {
    /// Lists the scenarios in the nearest test manifest, without executing the project.
    public func scenarios(in directory: URL, host: HostFamily?) throws -> [ProjectScenario] {
        let records = try TestManifest.nearest(directory)?.scenarios ?? []
        return records.filter { host == nil || host == $0.host }.sorted {
            ($0.id, $0.host?.rawValue ?? "") < ($1.id, $1.host?.rawValue ?? "")
        }
    }

    /// Selects one registered scenario. A native request never falls back to a model test.
    public func scenario(_ id: String, in directory: URL, host: HostFamily?) throws -> ProjectScenario {
        guard let item = try scenarios(in: directory, host: host).first(where: { $0.id == id && $0.host == host }) else {
            throw ToolingError(.invalidConfiguration, "No scenario \(id) for \(host?.rawValue ?? "model"). See stateui preview --list.")
        }
        return item
    }
}
