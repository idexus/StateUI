// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// An application's GTK head, laid out from what SwiftPM built: the program, every library SwiftPM laid beside it -
/// which it finds there - and the application's `Resources/Images` as they are, since GTK draws SVG.
/// Design: docs/design/tooling/gtk-heads.md
struct GTKHead {
    var application: URL
    /// The product SwiftPM built: `GalleryGTK`.
    var product: String
    /// The folder SwiftPM laid the product and the libraries in.
    var binaries: URL

    /// Lays the head in `staging`.
    func assemble(in staging: URL) throws {
        let files = FileManager.default
        try files.copyItem(at: binaries.appendingPathComponent(product), to: staging.appendingPathComponent(product))
        for library in try files.contentsOfDirectory(atPath: binaries.path).sorted() where library.hasSuffix(".so") {
            try files.copyItem(at: binaries.appendingPathComponent(library), to: staging.appendingPathComponent(library))
        }
        let images = application.appendingPathComponent("Resources/Images")
        if files.fileExists(atPath: images.path) {
            try copyImages(from: images, to: staging.appendingPathComponent("Images"))
        }
    }

    // Only the image bytes and relative paths belong in the app. A checkout can have a different owner or group.
    private func copyImages(from source: URL, to destination: URL) throws {
        let files = FileManager.default
        try files.createDirectory(at: destination, withIntermediateDirectories: false)
        for name in try files.contentsOfDirectory(atPath: source.path).sorted() {
            let item = source.appendingPathComponent(name)
            let target = destination.appendingPathComponent(name)
            let kind = try item.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            if kind.isSymbolicLink == true {
                try files.copyItem(at: item, to: target)
            } else if kind.isDirectory == true {
                try copyImages(from: item, to: target)
            } else {
                try Data(contentsOf: item).write(to: target)
            }
        }
    }
}

extension GTKHead {
    /// gdb's commands for a GTK head run under it: every GTK critical's stack said and the run going on past it -
    /// `g_return_if_fail_warning`'s domain and expression read from `architecture`'s argument registers - and a
    /// crash's whole stack, every thread's after it; gdb ends with the program's status, a crash's as its signal's.
    /// Design: docs/design/tooling/gtk-heads.md#running
    static func gdbCommands(for architecture: Architecture) -> String {
        let (domain, expression) = architecture == .x86_64 ? ("$rsi", "$rdx") : ("$x1", "$x2")
        return """
            set pagination off
            set confirm off
            set print thread-events off
            set print inferior-events off
            set debuginfod enabled off
            handle SIGPIPE nostop noprint pass
            handle SIGUSR1 nostop noprint pass
            set breakpoint pending on
            break g_return_if_fail_warning
            commands
            silent
            printf "=== CRITICAL %s: %s\\n", (char *)\(domain), (char *)\(expression)
            bt 25
            continue
            end
            run
            if $_isvoid($_exitcode)
            printf "=== STOPPED\\n"
            bt 60
            info threads
            thread apply all bt 12
            quit 128 + $_siginfo.si_signo
            end
            quit $_exitcode

            """
    }
}
