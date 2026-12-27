// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

extension ToolingService {
    /// Looks up a public receiver or member in the selected project's own checkout, without downloading a dependency.
    public func explain(
        _ symbol: String, in folder: URL, checkout explicit: URL?, host: HostFamily?
    ) async throws -> SymbolExplanation {
        let projectFolder = RealPath.of(folder)
        let root: URL
        var hosts = HostFamily.allCases
        if let explicit {
            guard let found = Checkout(at: RealPath.of(explicit)) else {
                throw ToolingError(.projectNotFound, "No StateUI checkout at \(explicit.path).")
            }
            root = found.root
        } else if ProjectReader.application(holding: projectFolder) != nil || Checkout.holding(projectFolder) == nil {
            guard try ProjectReader.application(holding: projectFolder) != nil || Workspace.nearest(from: projectFolder) != nil else {
                throw ToolingError(.projectNotFound, "Use --project <folder> or --checkout <StateUI> to select a version.")
            }
            let project = try await describeProject(containing: projectFolder)
            let applications = project.applications.filter { app in host.map { app.declaredHosts.contains($0) } ?? true }
            guard !applications.isEmpty else {
                throw ReferenceIndex.issue("HOST_NOT_IN_PROJECT", "The selected host is not built by this project.")
            }
            let paths = Set(try applications.compactMap { try $0.libraryUri.map(FileURI.url) })
            guard paths.count == 1, let selected = paths.first, applications.allSatisfy({ $0.libraryUri != nil }) else {
                throw ReferenceIndex.issue("UNRESOLVED_LIBRARY", "Select an application with a local StateUI dependency using --project, or its resolved checkout with --checkout.")
            }
            root = selected
            hosts = Array(Set(applications.flatMap(\.declaredHosts))).sorted()
        } else if let checkout = Checkout.holding(projectFolder) {
            root = checkout.root
        } else {
            throw ToolingError(.projectNotFound, "No StateUI checkout. Use --project or --checkout.")
        }
        let library = await Checkout(at: root)?.library(runner: ProcessRunner(), tools: ToolResolver())
        do {
            let index = try ReferenceIndex.load(root)
            let selected = host.map { [$0] } ?? hosts
            do {
                return try index.answer(symbol, hosts: selected.map(\.rawValue), revision: library?.revision)
            } catch var error as ToolingError where error.code.rawValue == "EXPLAIN_UNKNOWN_SYMBOL" {
                if let log = try? String(contentsOf: root.appendingPathComponent("CHANGELOG.md"), encoding: .utf8) {
                    for (line, text) in log.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                        guard text.hasPrefix("<!-- stateui-rename ") else { continue }
                        let parts = text.split(separator: " ")
                        guard parts.count == 5, parts[2] == symbol, parts[4] == "-->",
                              index.declarations.contains(where: { $0.name == parts[3] }) else { continue }
                        error.message += "\nCHANGELOG.md:\(line + 1) — use \(parts[3]) in this checkout."
                        break
                    }
                }
                if symbol == "Rectangle.shape",
                   let corners = try? index.answer("Rectangle.cornerRadius", hosts: [], revision: library?.revision),
                   corners.arguments.contains(where: { $0.signature.contains(": Double)") }) {
                    error.message += "\nTo round the corners, use Rectangle().cornerRadius(12)."
                }
                throw error
            }
        } catch let error as ToolingError { throw error }
        catch { throw ReferenceIndex.issue("INVALID_INDEX", "Could not read the reference at \(root.path): \(error)") }
    }
}
