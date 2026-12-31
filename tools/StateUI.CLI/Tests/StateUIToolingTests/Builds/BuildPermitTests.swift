// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import Synchronization
import XCTest

final class BuildPermitTests: XCTestCase {
    private func permit() -> BuildPermit {
        BuildPermit(folder: FileManager.default.temporaryDirectory.appendingPathComponent("permit-\(UUID().uuidString)"))
    }

    /// A scratch folder of its own, made.
    private func scratch(_ name: String = "scratch") throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("\(name)-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// One builds in a scratch folder at a time: a second is refused while it is held, and takes it once it is let go.
    func testOneBuildsInAScratchFolderAtATime() throws {
        let (permit, folder) = (permit(), BuildResource.folder(try scratch()))
        let first = try XCTUnwrap(try permit.take(folder, for: "first"))
        XCTAssertNil(try permit.take(folder, for: "second"))
        XCTAssertEqual(permit.holder(of: folder), "first")
        first.release()
        let second = try XCTUnwrap(try permit.take(folder, for: "second"))
        XCTAssertEqual(permit.holder(of: folder), "second")
        second.release()
        XCTAssertNil(permit.holder(of: folder))
    }

    /// Two builds in two scratch folders go on at once: neither waits, neither is told of the other.
    func testTwoScratchFoldersAreBuiltInAtOnce() async throws {
        let permit = permit()
        let (gallery, notes) = (BuildResource.folder(try scratch("gallery")), BuildResource.folder(try scratch("notes")))
        let told = Mutex<[String]>([])
        let first = try await permit.acquire(gallery, for: "a build of Gallery", poll: .milliseconds(20)) { holder in told.withLock { $0.append(holder) } }
        let second = try await permit.acquire(notes, for: "a build of Notes", poll: .milliseconds(20)) { holder in told.withLock { $0.append(holder) } }
        XCTAssertEqual(told.withLock { $0 }, [], "nobody waited")
        XCTAssertEqual(permit.holder(of: gallery), "a build of Gallery")
        XCTAssertEqual(permit.holder(of: notes), "a build of Notes")
        first.release()
        second.release()
    }

    /// A scratch folder is one by every path that names it: a link to it is held with it.
    func testAScratchFolderIsOneByEveryPathThatNamesIt() throws {
        let permit = permit()
        let folder = try scratch()
        let link = FileManager.default.temporaryDirectory.appendingPathComponent("link-\(UUID().uuidString)")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder)
        let held = try XCTUnwrap(try permit.take(.folder(folder), for: "first"))
        XCTAssertNil(try permit.take(.folder(link), for: "second"), "the same folder by another path")
        XCTAssertNil(try permit.take(.folder(folder.appendingPathComponent("../\(folder.lastPathComponent)")), for: "third"))
        held.release()
    }

    /// A FOLDER NOT MADE YET IS THE ONE IT BECOMES: held before its first build makes it, it is still held once it
    /// stands - its real path then reads otherwise (`/var` is `/private/var` on a Mac), and its key must not.
    func testAFolderNotMadeYetIsTheOneItBecomes() throws {
        let permit = permit()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("unmade-\(UUID().uuidString)/.build/uikit")
        let held = try XCTUnwrap(try permit.take(.folder(folder), for: "the first build"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        XCTAssertNil(try permit.take(.folder(folder), for: "a second build"), "the folder the first build made")
        XCTAssertEqual(permit.holder(of: .folder(folder)), "the first build")
        held.release()
    }

    /// A device runs one build's work at a time, whatever folder each was built in; another device is free.
    func testADeviceRunsOneBuildsWorkAtATime() throws {
        let permit = permit()
        let (gallery, notes) = (try XCTUnwrap(try permit.take(.folder(try scratch("gallery")), for: "Gallery")),
                                try XCTUnwrap(try permit.take(.folder(try scratch("notes")), for: "Notes")))
        let phone = try XCTUnwrap(try permit.take(.device("190a991d"), for: "Gallery on the phone"))
        XCTAssertNil(try permit.take(.device("190a991d"), for: "Notes on the phone"), "built elsewhere, the same device")
        XCTAssertEqual(permit.holder(of: .device("190a991d")), "Gallery on the phone")
        let emulator = try XCTUnwrap(try permit.take(.device("emulator-5554"), for: "Notes on the emulator"))
        [gallery, notes, phone, emulator].forEach { $0.release() }
    }

    /// A waiter is told who holds what it waits for, takes it the moment it is let go, and a cancelled wait takes
    /// nothing.
    func testAWaiterIsToldWhoHoldsItAndTakesItWhenFree() async throws {
        let (permit, folder) = (permit(), BuildResource.folder(try scratch()))
        let held = try XCTUnwrap(try permit.take(folder, for: "a build of Gallery"))
        let told = Mutex<[String]>([])
        let waiting = Task {
            try await permit.acquire(folder, for: "a build of Notes", poll: .milliseconds(20)) { holder in told.withLock { $0.append(holder) } }
        }
        try await Task.sleep(for: .milliseconds(150))
        held.release()
        let lease = try await waiting.value
        XCTAssertEqual(told.withLock { $0 }, ["a build of Gallery"])
        XCTAssertEqual(permit.holder(of: folder), "a build of Notes")

        let cancelled = Task { try await permit.acquire(folder, for: "a third", poll: .milliseconds(20)) }
        try await Task.sleep(for: .milliseconds(80))
        cancelled.cancel()
        do {
            _ = try await cancelled.value
            XCTFail("a cancelled wait took the folder")
        } catch is CancellationError {}
        XCTAssertEqual(permit.holder(of: folder), "a build of Notes")
        lease.release()
    }

    /// A launch that leases its device holds it until it lets go; one whose operation holds the device takes none.
    func testALaunchLeasesItsDeviceUnlessItsOperationHoldsIt() async throws {
        let permit = permit()
        let leased = try await DeviceUse.leased(permit).lease("190a991d", for: "Gallery starting", reporter: BuildReporter())
        XCTAssertNotNil(leased)
        XCTAssertNil(try permit.take(.device("190a991d"), for: "a suite"), "the device is the launch's")
        leased?.release()
        XCTAssertNotNil(try permit.take(.device("190a991d"), for: "a suite"))

        let other = self.permit()
        let held = try await DeviceUse.held.lease("190a991d", for: "a suite's own launch", reporter: BuildReporter())
        XCTAssertNil(held, "its operation holds the device")
        XCTAssertEqual(other.holders, [])
    }

    /// EVERY BUILD HOLDS THE FOLDER IT BUILDS IN: a source of the tool that runs SwiftPM's `build` or `test` runs it
    /// through `TestRun.swift` or `TestRun.status`, which take the lease or are handed it, or holds the scratch folder
    /// itself.
    func testEverySourceBuildingHoldsItsScratchFolder() throws {
        let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/StateUITooling")
        // Built in a guest's own copy through the guest's shell, where this machine holds nothing; and SwiftPM asked
        // only where a build's products stand, which builds nothing.
        let elsewhere: Set<String> = ["GuestPreparation.swift", "ProductFolder.swift"]
        var unheld: [String] = []
        var read = 0
        for path in (FileManager.default.enumerator(atPath: sources.path)?.allObjects as? [String] ?? []).sorted()
        where path.hasSuffix(".swift") {
            let text = try String(contentsOf: sources.appendingPathComponent(path), encoding: .utf8)
            read += 1
            guard text.contains(#/\["(build|test)"/#), !elsewhere.contains(URL(fileURLWithPath: path).lastPathComponent) else { continue }
            let leased = text.contains("TestRun.swift(") || text.contains("TestRun.status(")
            if !leased && !text.contains("permit.hold(.folder(") && !text.contains("scratch: scratch") {
                unheld.append(path)
            }
        }
        XCTAssertGreaterThan(read, 100, "the scan read almost nothing")
        XCTAssertEqual(unheld, [], "a source building in a scratch folder nobody holds")
    }
}
