// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

extension ToolingService {
    /// Enables or disables the StateUI authoring guide and returns the path of the project's `AGENTS.md`.
    /// A workspace makes this choice for all its applications at its root.
    public func setAuthoring(enabled: Bool, in folder: URL) async throws -> String {
        let folder = RealPath.of(RealPath.lexical(folder))
        var directory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &directory), directory.boolValue else {
            throw ToolingError(.projectNotFound, "No project folder at \(folder.path).")
        }
        let workspace = try Workspace.nearest(from: folder)
        let owner: URL
        let checkout: URL?
        if let app = ProjectReader.application(holding: folder, below: workspace?.folder) {
            if let workspace, try workspace.applications().contains(where: { RealPath.of($0).path == app.path }) {
                throw ToolingError(.invalidConfiguration,
                    "This application shares its workspace's AGENTS.md. Choose the workflow in \(workspace.folder.path).")
            }
            owner = app
            guard enabled else { return try AuthorInstructions.disable.write(in: app) }
            let project = try await describeProject(containing: app)
            checkout = try project.applications.first?.libraryUri.map(FileURI.url)
        } else if let workspace {
            owner = workspace.folder
            guard enabled else { return try AuthorInstructions.disable.write(in: owner) }
            checkout = workspace.library
        } else {
            throw ToolingError(.projectNotFound, "No StateUI application or workspace found in or above \(folder.path).")
        }
        guard let checkout, Checkout.library(at: checkout) != nil else {
            throw ToolingError(.projectNotFound, "Cannot find the StateUI checkout for \(owner.path).")
        }
        return try AuthorInstructions.enable(checkout).write(in: owner)
    }
}
