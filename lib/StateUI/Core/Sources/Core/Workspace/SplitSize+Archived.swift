// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitSize {
    init(_ size: SplitLayoutSize) {
        let declared = size.length.archived
        self.init(kind: declared.kind, value: declared.value, minimum: size.minimum, maximum: size.maximum,
                  adjusted: size.adjusted.map { Adjusted(kind: $0.archived.kind, value: $0.archived.value) })
    }

}

extension SplitLayoutSize {
    /// The size `archived` keeps, or nil for one no declaration and divider can make.
    init?(archived: SplitSize) {
        guard let declared = GridLength(archived: archived.kind, archived.value) else { return nil }
        self.init(length: declared, minimum: archived.minimum, maximum: archived.maximum)
        if let adjusted = archived.adjusted {
            guard let value = GridLength(archived: adjusted.kind, adjusted.value) else { return nil }
            self.adjusted = value
        }
        guard flaw == nil else { return nil }
    }
}
