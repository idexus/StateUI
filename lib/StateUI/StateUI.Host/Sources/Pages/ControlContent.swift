// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A control's own content, read alike by every host.
/// Design: docs/design/host/tree.md#a-controls-content
@_spi(Host) public enum ControlContent {
    /// Whether the control `made` describes stands content in place of its words and picture: what it is made
    /// for from the first, as the differ makes it anew when content comes or goes.
    public static func shows(made: HostPatch?) -> Bool {
        made?.properties[.showsContent]?.bool == true
    }
}
