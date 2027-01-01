// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUIToolingProtocol

/// The StateUI release this tool belongs to.
public enum Release {
    /// The release, a copy of the library's `ApplicationInfo.libraryVersion`.
    public static let version = "0.9.1"

    /// StateUI's own repository, which releases are read and cloned from.
    public static let repository = "https://github.com/idexus/StateUI.git"

    /// The oldest release the tool can make an application from - before 1.0 the tool builds its own minor version's
    /// releases alone, whose test manifest, WinUI relay header (`Projection.h`) and authoring guide it reads - the
    /// editor's floor too.
    public static let oldestUsable = "0.9.0"

    /// The tooling API versions this tool speaks: 2.0, whose suite phases say their `status` alone - a client of 1.x
    /// reads another shape and is refused at `initialize`.
    public static let apiVersions = [APIVersionRange(major: 2, minMinor: 0, maxMinor: 0)]

    /// The newest API version this tool speaks, which its one-shot answers are written in.
    public static var newestAPIVersion: String { apiVersions[apiVersions.count - 1].newest }
}
