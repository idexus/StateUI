// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

#if !os(Windows)
final class GuestPreparationTests: XCTestCase {
    private func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("guest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("home"), withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    /// A Linux guest that runs here, in `root`: its `prlctl exec <guest> --current-user <words>` joins the words and
    /// hands them to a shell, as Parallels' `su` does, with `root/home` the user's home and `shell` its shell; its
    /// login shell's `env` says `loginPath`. It shares `root/checkout`.
    private func guest(in root: URL, shell: String = "/bin/bash", loginPath: String = "/usr/bin:/bin") throws -> GuestPreparation {
        let prlctl = root.appendingPathComponent("prlctl")
        try """
            #!/bin/sh
            shift 3
            if [ "$*" = "bash -l -c env" ]; then echo "PATH=\(loginPath)"; exit 0; fi
            HOME='\(root.path)/home' SHELL='\(shell)' exec /bin/sh -c "$*"
            """.write(to: prlctl, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: prlctl.path)
        let guest = ParallelsGuests.Guest(
            id: "id", name: "Guest", os: "ubuntu", system: .linux, state: "running", architecture: .arm64,
            shares: ["checkout": root.appendingPathComponent("checkout").path], macShare: .none, hasTools: true)
        return GuestPreparation(commands: GuestCommands(prlctl: prlctl, guest: guest), stamps: root.appendingPathComponent("stamps"))
    }

    /// A guest with no git - which SwiftPM fetches the tool's packages with - is told so before anything is copied.
    func testAGuestWithNoGitIsToldSoBeforeAnythingIsCopied() async throws {
        let root = try folder()
        let preparation = try guest(in: root, loginPath: "/nowhere")
        do {
            _ = try await preparation.lay(checkout: root.appendingPathComponent("checkout"), reporter: BuildReporter())
            XCTFail("the tool was laid in a guest with no git")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .missingToolchain, error.message)
            XCTAssertTrue(error.message.contains("has no git"), error.message)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("home/stateui-guest/tool").path))
    }

    /// The laid tool is the stateui of a Linux guest's terminals: `~/.local/bin/stateui` links to it, for a login
    /// shell, and the rc file of the user's shell, bash's or zsh's, puts its folder first on each new terminal's
    /// search path - once, after whatever the file held, a last line with no line break included; it is made where
    /// it is not. Another shell is given no line.
    func testALinuxGuestsTerminalsFindTheLaidTool() async throws {
        let root = try folder()
        let home = root.appendingPathComponent("home")
        let places = WorkPlaces(home: home.path, windows: false)
        let lines = "\n# The stateui laid by stateui guest prepare.\nexport PATH=\"\(home.path)/stateui-guest/bin:$PATH\"\n"
        let bashrc = home.appendingPathComponent(".bashrc")
        try "alias ll='ls -l'".write(to: bashrc, atomically: true, encoding: .utf8)

        let bash = try guest(in: root)
        let first = try await bash.linkTerminals(places)
        let again = try await bash.linkTerminals(places)
        XCTAssertEqual([first, again], [bashrc.path, bashrc.path])
        XCTAssertEqual(try String(contentsOf: bashrc, encoding: .utf8), "alias ll='ls -l'" + lines)
        XCTAssertEqual(
            try FileManager.default.destinationOfSymbolicLink(atPath: home.appendingPathComponent(".local/bin/stateui").path),
            places.tool)

        let zsh = try await guest(in: root, shell: "/usr/bin/zsh").linkTerminals(places)
        XCTAssertEqual(zsh, home.appendingPathComponent(".zshrc").path)
        XCTAssertEqual(try String(contentsOf: home.appendingPathComponent(".zshrc"), encoding: .utf8), lines)
        let fish = try await guest(in: root, shell: "/usr/bin/fish").linkTerminals(places)
        XCTAssertNil(fish)
    }
}
#endif
