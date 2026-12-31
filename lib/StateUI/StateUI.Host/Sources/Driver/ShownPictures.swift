// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The pictures a control shows of its choices, as a driver answers them: a toolkit says the file it drew, and a case asks
/// by the name the tree gave - a PNG's place may be taken by its SVG (`PictureArithmetic.files(for:)`).
@_spi(Host) public enum ShownPictures {
    /// Each file of `shown`, nil or empty for none, by the name `asked` - the choices' `icons` - gives at its place where it
    /// stands for that name.
    public static func named(_ shown: [String?], as asked: MemberValue?) -> MemberValue {
        let names = asked?.values ?? []
        return .values(shown.enumerated().map { place, file in
            guard let file, !file.isEmpty else { return .nothing }
            guard names.indices.contains(place), let name = names[place].string,
                  PictureArithmetic.files(for: name).contains(file)
            else { return .string(file) }
            return .string(name)
        })
    }
}
