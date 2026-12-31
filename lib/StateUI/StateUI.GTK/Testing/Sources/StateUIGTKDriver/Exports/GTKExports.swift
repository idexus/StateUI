// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIConformance

/// What this host's runs write into the library's `exports` folder: what its runtime realizes, and what its passing
/// tests proved - held to the file, or written into it on a run with STATEUI_UPDATE_EXPORTS=1, then read in the
/// diff.
enum GTKExports {
    /// The repository, seven folders above this file's.
    static let repository = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()    // Exports
        .deletingLastPathComponent()    // StateUIGTKDriver
        .deletingLastPathComponent()    // Sources
        .deletingLastPathComponent()    // Testing
        .deletingLastPathComponent()    // StateUI.GTK
        .deletingLastPathComponent()    // StateUI
        .deletingLastPathComponent()    // lib
        .deletingLastPathComponent()    // the repository

    /// The folder the files stand in: `lib/StateUI/exports`.
    static let folder = repository.appendingPathComponent("lib/StateUI/exports")

    /// The revisions the families' verdicts stand at.
    static let revisionFile = repository.appendingPathComponent("lib/StateUI/StateUI.Conformance/revisions.txt")

    /// The revision `family`'s verdicts on this host stand at.
    /// Design: docs/design/contracts/dictionary.md#fresh-verdicts
    static func revision(of family: String) -> String {
        HostVerdict.revision(of: family, on: "gtk", in: revisions)
    }

    /// Whether the run leaves `family` out: it is asked for the stale families alone (STATEUI_STALE_ONLY=1), and
    /// the verdict file at `path` here stands at the family's revision.
    static func skips(_ family: String, at path: String) -> Bool {
        guard ProcessInfo.processInfo.environment["STATEUI_STALE_ONLY"] == "1" else { return false }
        let held = try? String(contentsOf: folder.appendingPathComponent(path), encoding: .utf8)
        return !HostVerdict.isStale(held, family: family, on: "gtk", in: revisions)
    }

    /// The revision file's lines.
    static var revisions: String {
        // No file is no revision: every family would read as standing at 1, whatever was raised.
        guard let text = try? String(contentsOf: revisionFile, encoding: .utf8) else {
            preconditionFailure("no \(revisionFile.path)")
        }
        return text
    }

    /// This host's verdict file named `name`; nil where there is none.
    static func marks(_ name: String) -> String? {
        try? String(contentsOf: folder.appendingPathComponent("marks/gtk/\(name).txt"), encoding: .utf8)
    }

    /// Holds `text` to `path` here - or writes it there, where the run is asked to.
    static func hold(_ text: String, at path: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let url = folder.appendingPathComponent(path)
        if ProcessInfo.processInfo.environment["STATEUI_UPDATE_EXPORTS"] == "1" {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
            return
        }
        // The revision a run was made at is the run's own: two runs at other revisions compare by their verdicts.
        let held = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        XCTAssertEqual(
            HostVerdict.withoutRevision(text), HostVerdict.withoutRevision(held),
            "\(path) in \(folder.path) says otherwise: what this run says changed - run the suite again with "
                + "STATEUI_UPDATE_EXPORTS=1 and read the diff - or something stopped working.",
            file: file, line: line)
    }

    /// The families whose cases write the selection or the clipboard, which own them only in an active window.
    /// Design: docs/design/platforms/gtk/conformance.md#a-cases-window-comes-active-late
    static let writesSelections: Set<String> = ["TextInput", "Application"]

    /// Runs `family` on GTK, and holds its verdicts to the family's file of GTK's marks here.
    @MainActor
    static func conform(_ family: any ConformanceFamily.Type, file: StaticString = #filePath, line: UInt = #line) {
        let path = "marks/gtk/\(family.name).txt"
        guard !skips(family.name, at: path) else { return }
        let verdicts = Conformance.run(
            family, on: GTKDriver(awaitsActivity: writesSelections.contains(family.name)),
            report: { XCTFail($0.message, file: $0.file, line: $0.line) })
        XCTAssertNoThrow(
            try hold(HostVerdict.text(verdicts, revision: revision(of: family.name)), at: path), file: file, line: line)
    }
}
