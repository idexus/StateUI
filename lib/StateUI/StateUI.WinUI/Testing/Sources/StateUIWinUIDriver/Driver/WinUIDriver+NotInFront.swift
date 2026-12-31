// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import WinSDK

extension WinUIDriver {
    /// The case's window did not come in front of the others, so the system's keys were not sent. It names what stood
    /// in front as it was made, so a refused run says why.
    /// Design: docs/design/host/conformance.md#the-systems-input
    struct NotInFront: Error, CustomStringConvertible {
        /// What stood in front: nothing, or a window of a class and a program.
        let front = NotInFront.named(GetForegroundWindow())

        var description: String {
            "the window did not come in front of the others; the system's keys were not sent - in front stood \(front)"
        }

        /// `window` as a reader tells it: "nothing" where none stands, else "a <class> window of <program>", the
        /// program by its file's name, or by its process's number where the system does not say it.
        static func named(_ window: HWND?) -> String {
            guard let window else { return "nothing" }
            var kind = [WCHAR](repeating: 0, count: 256)
            let length = Int(GetClassNameW(window, &kind, Int32(kind.count)))
            var process: DWORD = 0
            GetWindowThreadProcessId(window, &process)
            return "a \(String(decoding: kind.prefix(length), as: UTF16.self)) window of \(program(process))"
        }

        /// The file name of the program `process` runs, or its number where the system does not say it.
        private static func program(_ process: DWORD) -> String {
            guard let handle = OpenProcess(DWORD(PROCESS_QUERY_LIMITED_INFORMATION), false, process) else {
                return "process \(process)"
            }
            defer { CloseHandle(handle) }
            var path = [WCHAR](repeating: 0, count: 1024)
            var size = DWORD(path.count)
            guard QueryFullProcessImageNameW(handle, 0, &path, &size) else { return "process \(process)" }
            let file = String(decoding: path.prefix(Int(size)), as: UTF16.self)
            return file.split(separator: "\\").last.map(String.init) ?? file
        }
    }
}
