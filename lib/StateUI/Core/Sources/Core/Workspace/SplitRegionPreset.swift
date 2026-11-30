// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

struct SplitRegionPreset<Item: SplitItem>: Equatable {
    let key: String?
    let title: String
    let domain: Item.Domain
    let groups: SplitPreset<[Item]>
}
