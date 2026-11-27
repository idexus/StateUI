// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The objects a road passed when it was last asked, known weakly: what tells a part of another model, or a part
/// reached through another object, from the part as it stood.
/// Design: docs/design/core/state.md#an-observable-model
@MainActor
struct PassedObjects {
    private let objects: [Passed]

    init(_ objects: [AnyObject] = []) {
        self.objects = objects.map(Passed.init)
    }

    /// The model the part belongs to: the last object passed, while it lives.
    var model: AnyObject? { objects.last?.object }

    /// Whether every object passed still lives - one gone can say nothing more.
    var stands: Bool { !objects.isEmpty && objects.allSatisfy { $0.object != nil } }

    /// Whether `others` are the very objects passed, each in its place.
    func passes(_ others: [AnyObject]) -> Bool {
        objects.count == others.count && zip(objects, others).allSatisfy { $0.object === $1 }
    }
}

/// One object passed, kept by nobody here.
private struct Passed {
    weak var object: AnyObject?

    init(_ object: AnyObject) {
        self.object = object
    }
}
