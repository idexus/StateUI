// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import Synchronization
#if os(Windows)
import WinSDK
#elseif canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// What two builds on one machine cannot use at once.
/// Design: docs/design/tooling/builds.md#builds-side-by-side
public enum BuildResource: Sendable, Hashable {
    /// A folder builds write: a SwiftPM scratch folder - what a build makes there, and what is run or packaged from
    /// it afterwards - or one several builds share, as WinUI's projection.
    case folder(URL)

    /// A device, a simulator or an emulator, by its identifier: what is installed and run on it.
    case device(String)

    /// Another machine this one works on, by its identity: this machine's copy of its work there, which one command
    /// at a time copies and works in.
    case machine(String)

    /// The name of its lock in the state folder: a folder's by where it stands, one for every path naming it,
    /// before it is made and after.
    var key: String {
        switch self {
        case .folder(let folder): "folder-\(BuildContext.digest(RealPath.ofPlace(folder).path))"
        case .device(let identifier): "device-\(BuildContext.digest(identifier))"
        case .machine(let identity): "machine-\(BuildContext.digest(identity))"
        }
    }
}

/// Builds side by side, each in a scratch folder of its own: a lock the system holds on a file of the resource in
/// the user's state folder, which every `stateui` of every checkout takes before it builds there or works on that
/// device - and the system lets go of when the process holding it ends, however it ends.
/// Design: docs/design/tooling/builds.md#builds-side-by-side
public struct BuildPermit: Sendable {
    /// The folder of the locks and of what says who holds each.
    public let folder: URL

    /// The permit of `folder`: the user's own state folder unless given.
    public init(folder: URL = BuildPermit.userFolder) {
        self.folder = folder
    }

    /// The user's state folder of the tool: the folder `STATEUI_STATE` names, else
    /// `~/Library/Application Support/stateui` on macOS, `$XDG_STATE_HOME/stateui` (else `~/.local/state/stateui`)
    /// elsewhere, `%LOCALAPPDATA%\stateui` on Windows.
    public static var userFolder: URL {
        let environment = ProcessInfo.processInfo.environment
        if let named = environment["STATEUI_STATE"], !named.isEmpty {
            return URL(fileURLWithPath: named)
        }
        let home = FileManager.default.homeDirectoryForCurrentUser
        #if os(Windows)
        let base = environment["LOCALAPPDATA"].map { URL(fileURLWithPath: $0) } ?? home.appendingPathComponent("AppData/Local")
        #elseif os(macOS)
        let base = home.appendingPathComponent("Library/Application Support")
        #else
        let base = environment["XDG_STATE_HOME"].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0) }
            ?? home.appendingPathComponent(".local/state")
        #endif
        return base.appendingPathComponent("stateui")
    }

    /// `resource`, taken at once - `nil` while another holds it.
    public func take(_ resource: BuildResource, for owner: String) throws -> Lease? {
        let locks = folder.appendingPathComponent("builds")
        try FileManager.default.createDirectory(at: locks, withIntermediateDirectories: true)
        guard let lock = try Lock(file: locks.appendingPathComponent("\(resource.key).lock")) else { return nil }
        let ownerFile = ownerFile(of: resource)
        try? Data(owner.utf8).write(to: ownerFile)
        return Lease(resource, lock: lock, ownerFile: ownerFile)
    }

    /// `resource`, waited for - `waiting` told who holds it, as the holder said, whenever that changes - until it is
    /// free or the wait is cancelled, which throws `CancellationError`.
    public func acquire(
        _ resource: BuildResource, for owner: String, poll: Duration = .milliseconds(250),
        waiting: @Sendable (String) -> Void = { _ in }
    ) async throws -> Lease {
        var told: String?
        while true {
            if let lease = try take(resource, for: owner) { return lease }
            if let holder = holder(of: resource), holder != told {
                waiting(holder)
                told = holder
            }
            try await Task.sleep(for: poll)
        }
    }

    /// Who holds `resource`, as its holder said; `nil` where nobody said.
    public func holder(of resource: BuildResource) -> String? {
        (try? Data(contentsOf: ownerFile(of: resource))).flatMap { String(data: $0, encoding: .utf8) }
    }

    /// What the holders' own words say is held now, in order: none where nothing is built and no device worked on.
    /// A holder that ended without letting go leaves its words until the next one writes its own - the lock itself
    /// the system let go of - so this is for a test's reading, never for deciding who may build.
    var holders: [String] {
        let locks = folder.appendingPathComponent("builds")
        let files = (try? FileManager.default.contentsOfDirectory(atPath: locks.path)) ?? []
        return files.filter { $0.hasSuffix(".owner") }.sorted()
            .compactMap { try? String(contentsOf: locks.appendingPathComponent($0), encoding: .utf8) }
    }

    private func ownerFile(of resource: BuildResource) -> URL {
        folder.appendingPathComponent("builds").appendingPathComponent("\(resource.key).owner")
    }

    /// `resource` held for `work` - what the holder says it is doing - the reporter told whom it waits for.
    func hold(_ resource: BuildResource, for work: String, reporter: BuildReporter) async throws -> Lease {
        try await acquire(resource, for: "\(work), stateui \(ProcessInfo.processInfo.processIdentifier)") {
            reporter.progress("waiting for \($0)")
        }
    }

    /// A resource held, until `release()` or the lease's end.
    public final class Lease: Sendable {
        /// What is held.
        public let resource: BuildResource
        private let lock: Mutex<Lock?>
        private let ownerFile: URL

        fileprivate init(_ resource: BuildResource, lock: Lock, ownerFile: URL) {
            self.resource = resource
            self.lock = Mutex(lock)
            self.ownerFile = ownerFile
        }

        /// Lets go of the resource; again, nothing.
        public func release() {
            guard let held = lock.withLock({ held in defer { held = nil }; return held }) else { return }
            try? FileManager.default.removeItem(at: ownerFile)
            held.close()
        }

        deinit { release() }
    }
}

/// How the device a launch installs and starts on is held: every launch says, so none works on a device another
/// run's tests stand on.
/// Design: docs/design/tooling/builds.md#builds-side-by-side
enum DeviceUse: Sendable {
    /// Leased from the permit, from the install until the application has started.
    case leased(BuildPermit)

    /// Held already by the operation the launch is a step of: a suite's whole run on the device.
    case held

    /// The lease of `device` the launch takes itself for `work`; nil where its operation holds the device.
    func lease(_ device: String, for work: String, reporter: BuildReporter) async throws -> BuildPermit.Lease? {
        switch self {
        case .leased(let permit): try await permit.hold(.device(device), for: work, reporter: reporter)
        case .held: nil
        }
    }
}

/// An exclusive lock the system holds on an open file, let go of when the file is closed or the process ends.
struct Lock: Sendable {
    #if os(Windows)
    private let handle: UInt
    #else
    private let descriptor: Int32
    #endif

    /// The lock of `file`, taken at once; `nil` while another holds it.
    init?(file: URL) throws {
        #if os(Windows)
        let opened = file.path.withCString(encodedAs: UTF16.self) {
            CreateFileW($0, DWORD(GENERIC_READ) | DWORD(GENERIC_WRITE), DWORD(FILE_SHARE_READ) | DWORD(FILE_SHARE_WRITE), nil,
                        DWORD(OPEN_ALWAYS), DWORD(FILE_ATTRIBUTE_NORMAL), nil)
        }
        guard let opened, opened != INVALID_HANDLE_VALUE else {
            throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: file.path])
        }
        var overlapped = OVERLAPPED()
        guard LockFileEx(opened, DWORD(LOCKFILE_EXCLUSIVE_LOCK) | DWORD(LOCKFILE_FAIL_IMMEDIATELY), 0, 1, 0, &overlapped) else {
            CloseHandle(opened)
            return nil
        }
        handle = UInt(bitPattern: opened)
        #else
        let opened = open(file.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
        guard opened >= 0 else { throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: file.path]) }
        guard flock(opened, LOCK_EX | LOCK_NB) == 0 else {
            _ = closeDescriptor(opened)
            return nil
        }
        descriptor = opened
        #endif
    }

    /// Lets go of the lock.
    func close() {
        #if os(Windows)
        CloseHandle(HANDLE(bitPattern: handle))
        #else
        _ = closeDescriptor(descriptor)
        #endif
    }
}

#if !os(Windows)
private func closeDescriptor(_ descriptor: Int32) -> Int32 {
    #if canImport(Darwin)
    Darwin.close(descriptor)
    #else
    Glibc.close(descriptor)
    #endif
}
#endif
