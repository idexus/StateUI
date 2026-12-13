// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Synchronization

/// What waits for one part: the last value posted and the changes posted after it, in order, each with its place in
/// the order posted, written through a binding or that part - held only until the job runs.
struct PartPost<Target: PostTarget>: PostEntry where Target.Value: Sendable {
    let target: Target
    var value: (order: UInt64, value: Target.Value)?
    var transforms: [(order: UInt64, change: @Sendable (Target.Value) -> Target.Value)] = []

    var part: PartPath? { target.lent }

    var order: UInt64 { value?.order ?? transforms.first?.order ?? 0 }

    var replaces: Bool { value != nil }

    var reads: Bool { !transforms.isEmpty }

    var steps: [any PostEntry] {
        (value.map { [PartPost(target: target, value: $0)] } ?? [])
            + transforms.map { PartPost(target: target, transforms: [$0]) }
    }

    init(
        target: Target, value: (order: UInt64, value: Target.Value)? = nil,
        transforms: [(order: UInt64, change: @Sendable (Target.Value) -> Target.Value)] = []
    ) {
        self.target = target
        self.value = value
        self.transforms = transforms
    }

    @MainActor
    func land() {
        guard target.reaches() else {
            return complain("A post to an element its collection no longer has - the list shrank before the post's "
                + "job ran - was dropped. Post by the element's identity rather than its index.", code: .elementGone)
        }

        var landing = value?.value ?? target.standing

        for transform in transforms {
            landing = transform.change(landing)
        }

        target.wrappedValue = landing
    }
}
