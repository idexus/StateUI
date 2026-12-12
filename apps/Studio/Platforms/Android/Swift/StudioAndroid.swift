// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StudioUI
import StateUI
import StateUIAndroid

/// Registers Studio and its Android host when the activity loads this library.
@_cdecl("JNI_OnLoad")
public func JNI_OnLoad(_ machine: UnsafeMutableRawPointer?, _ reserved: UnsafeMutableRawPointer?) -> Int32 {
    MainActor.assumeIsolated { StudioApp.register() }
    return AndroidHost.load(machine)
}
