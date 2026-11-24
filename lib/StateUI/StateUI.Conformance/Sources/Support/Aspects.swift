// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The cases a member of one kind owes on every element it is written on, written once: a property holds the value
/// the tree gives it, and the value the tree changes it to.
/// Design: docs/design/host/conformance.md#a-members-aspects
@MainActor
@_spi(Host) public enum Aspects {
    /// `member` of `element` holds the value the tree gives it, and then the one the tree changes it to; the
    /// specimen wears `with` too, on `page` - waited for where the value comes `late`, as a bar's after its layout.
    /// A second aspect of the same member is a case of its own `aspect`.
    public static func holds<Owner: WornContract, Value: HostRepresentable & Sendable & Equatable, Capability>(
        _ member: ContractProperty<Owner, Value, Capability>, on element: String, _ first: Value, then second: Value,
        with worn: [any Worn] = [],
        page: @escaping @MainActor (String, [any Worn], [any View]) -> AnyView = Specimens.page(_:_:beside:),
        late: Bool = false, aspect: String = "holdsWhatTheTreeGivesAndChanges"
    ) -> ConformanceCase {
        ConformanceCase("\(element).\(member.name).\(aspect)", proves: [
            Covered(member, on: element),
        ], needs: [Covered(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let value = State(wrappedValue: first)
            s.start {
                page(element, worn + [Write(member, value.wrappedValue)], [
                    Button("Change").onClicked { value.wrappedValue = second }.id("change"),
                ])
            }
            let specimen = try s.specimen(element)
            if late { try s.settle { try s.held(member, on: specimen) == first } }
            s.expect(try s.held(member, on: specimen), first, "the value the tree gave")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { try s.held(member, on: specimen) == second }
            s.expect(try s.held(member, on: specimen), second, "the value the tree changed it to")
        }
    }

    /// `member` of `element` holds the number the tree gives it, and then the one the tree changes it to, each to a
    /// millionth; the specimen wears `with` too.
    public static func holds<Owner: WornContract, Capability>(
        _ member: ContractProperty<Owner, Double, Capability>, on element: String, _ first: Double, then second: Double,
        with worn: [any Worn] = []
    ) -> ConformanceCase {
        ConformanceCase("\(element).\(member.name).holdsWhatTheTreeGivesAndChanges", proves: [
            Covered(member, on: element),
        ], needs: [Covered(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
            let value = State(wrappedValue: first)
            s.start {
                Specimens.page(element, worn + [Write(member, value.wrappedValue)], beside: [
                    Button("Change").onClicked { value.wrappedValue = second }.id("change"),
                ])
            }
            let specimen = try s.specimen(element)
            s.expect(try s.held(member, on: specimen), first, within: 1e-6, "the number the tree gave")

            try s.perform(.activate, on: s.element("change"))
            try s.settle { abs((try s.held(member, on: specimen) ?? .nan) - second) <= 1e-6 }
            s.expect(try s.held(member, on: specimen), second, within: 1e-6, "the number the tree changed it to")
        }
    }

    /// `element` made with nothing written on it, alone on a page: the host stands it in the window, laid out at a
    /// size. What says the host makes the element, whatever else of it the host realizes or its driver reads.
    public static func standsAlone(_ element: String) -> ConformanceCase {
        ConformanceCase("standsAloneOnAPage", proves: [
            Covered(member: nil, element: element, tier: nil),
        ], needs: [Covered(ViewContract.layoutFrameChanged, on: element)]) { s in
            let frames = Received<[Double]>()
            s.start { Specimens.view(element, [Hear(ViewContract.layoutFrameChanged) { frames.values.append($0) }]) }
            s.settle { laidOut(frames) }
            s.expect(laidOut(frames), true, "laid out in the window, at a size")
        }
    }

    /// Whether the last frame a view reported gives it a size.
    public static func laidOut(_ frames: Received<[Double]>) -> Bool {
        frames.values.last.map(FrameReport.size).map { size in size.count == 2 && size.allSatisfy { $0 > 0 } } == true
    }

    /// `member` holds, on every element wearing its tier, the value the tree gives it and then the one the tree
    /// changes it to.
    public static func holdsOnEveryWearer<
        Owner: WornContract, Value: HostRepresentable & Sendable & Equatable, Capability
    >(
        _ member: ContractProperty<Owner, Value, Capability>, _ first: Value, then second: Value
    ) -> [ConformanceCase] {
        Specimens.wearing(Owner.self).map { holds(member, on: $0, first, then: second) }
    }

    /// `member` holds, on every element wearing its tier, the number the tree gives it and then the one the tree
    /// changes it to.
    public static func holdsOnEveryWearer<Owner: WornContract, Capability>(
        _ member: ContractProperty<Owner, Double, Capability>, _ first: Double, then second: Double
    ) -> [ConformanceCase] {
        Specimens.wearing(Owner.self).map { holds(member, on: $0, first, then: second) }
    }
}
