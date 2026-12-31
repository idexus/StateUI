// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// How an application uses an element, or a capability many share, start to end: Markdown under the page's example, its own headings from the second
    /// level down, each Swift block self-contained. As long as the element needs and no longer.
    /// Design: docs/design/contracts/dictionary.md#guides
    typealias Guide = (contract: any Contract.Type, text: String)

    /// Every guide, in the files under `Guides`.
    static let guides: [Guide] = [
        actionGuides, valueGuides, pickerGuide, fieldGuides, textGuides, shapeGuides, layoutGuides, scrollingGuides, pageGuides,
        windowGuides, menuGuides, barGuides, tierGuides,
    ].flatMap { $0 }

    /// The elements with no guide, each with why: a page of a part no application writes says so in its description.
    static let unguided: [any ElementContract.Type] = [
        AnchorContract.self,     // stands for a composed view, which the author writes as a view
        TextSpansContract.self,  // the runs a text holds, which its closure writes
    ]

    /// The guide of `contract`'s page and the heading of what follows it; nothing where it has none.
    static func guideBlock(of contract: any Contract.Type) -> [String] {
        guard let guide = guides.first(where: { ObjectIdentifier($0.contract) == ObjectIdentifier(contract) }) else { return [] }
        return [guide.text, "", contract is any ElementContract.Type ? "## On each host" : "## Its members", ""]
    }
}
