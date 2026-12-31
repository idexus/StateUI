// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import Foundation
import MachO
import MachO.dyld.utils
import StateUIToolingProtocol

/// The runpaths and required dynamic libraries of a staged UIKit image.
/// Design: docs/design/tooling/apple-bundles.md#a-uikit-bundle
struct MachOLibraries {
    private(set) var paths = Set<String>()
    private(set) var dependencies: [String] = []

    init(_ image: URL) throws {
        var valid = false
        let result = macho_for_each_slice(image.path) { header, _, size, stop in
            valid = read(UnsafeRawBufferPointer(start: header, count: size))
            if !valid { stop.pointee = true }
        }
        guard result == 0, valid else {
            throw ToolingError(.toolFailed, "Cannot read Mach-O load commands in \(image.path).")
        }
    }

    private mutating func read(_ bytes: UnsafeRawBufferPointer) -> Bool {
        var start = MemoryLayout<mach_header_64>.size
        guard bytes.count >= start else { return false }
        let header = bytes.loadUnaligned(as: mach_header_64.self)
        let end = start + Int(header.sizeofcmds)
        guard header.magic == MH_MAGIC_64, header.ncmds > 0, end <= bytes.count else { return false }
        for _ in 0..<header.ncmds {
            guard end - start >= MemoryLayout<load_command>.size else { return false }
            let command = bytes.loadUnaligned(fromByteOffset: start, as: load_command.self)
            let size = Int(command.cmdsize)
            guard size >= MemoryLayout<load_command>.size, size.isMultiple(of: 8), size <= end - start else { return false }
            defer { start += size }
            let minimum: Int
            switch command.cmd {
            case LC_RPATH: minimum = MemoryLayout<rpath_command>.size
            case UInt32(LC_LOAD_DYLIB), LC_REEXPORT_DYLIB, LC_LOAD_UPWARD_DYLIB: minimum = MemoryLayout<dylib_command>.size
            default: continue
            }
            guard size > minimum else { return false }
            let offset = Int(bytes.loadUnaligned(fromByteOffset: start + MemoryLayout<load_command>.size, as: UInt32.self))
            guard offset >= minimum, offset < size else { return false }
            let name = bytes[(start + offset)..<(start + size)]
            guard let zero = name.firstIndex(of: 0), zero > name.startIndex,
                  let value = String(validating: name[..<zero], as: UTF8.self) else { return false }
            if command.cmd == LC_RPATH {
                paths.insert(value)
            } else if value.hasPrefix("@rpath/"), value.hasSuffix(".dylib") {
                dependencies.append(String(value.dropFirst("@rpath/".count)))
            }
        }
        return start == end
    }
}
#endif
