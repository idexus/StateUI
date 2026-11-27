// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Why a view is being described, in the author's own names - what
// `debugInfo()` answers.
// Design: docs/design/core/invalidation.md#why-a-view-is-described

/// A state that can say what the author calls it - worn by the storage, the one
/// object that is the state across renders.
@MainActor
protocol AuthorNamed: AnyObject {
    /// What the author calls it, once a reflection walk has said.
    var authorName: String? { get }
}

/// Which view is being described now, and what changed that it had read: one
/// frame per body or bare container's content, pushed around the build.
@MainActor
enum BuildScope {
    /// One view's build, as it stands.
    struct Frame {
        /// The view's Swift type, module-qualified.
        let view: String

        /// How many times this element has been described, this one included.
        let builds: Int

        /// What the element's builds read LAST render - empty the first time.
        let read: Set<ObjectIdentifier>

        /// The state written since the tree on screen was built.
        let changed: Set<ObjectIdentifier>

        /// Those states themselves, by storage identity, to be named.
        let written: [ObjectIdentifier: AnyObject]

        /// Whether this render describes the whole tree.
        let everything: Bool

        /// Where the element being built stands: the keys from the root down to it.
        let place: PathNumber
    }

    /// The build under way; written and read only by the thread that renders.
    static var current: Frame?

    /// Runs a build with its frame in place, answering what the build answered.
    static func within<T>(_ frame: Frame, _ build: () -> T) -> T {
        let outer = current
        current = frame
        defer { current = outer }

        return build()
    }

    /// The sentence `debugInfo()` answers with.
    static func sentence() -> String {
        guard let frame = current else {
            return "nothing is being described here"
        }

        let times = frame.builds == 1 ? "1 build" : "\(frame.builds) builds"

        return "\(short(frame.view)): \(times), \(reason(frame))"
    }

    /// Why this build is happening.
    private static func reason(_ frame: Frame) -> String {
        if frame.builds == 1 {
            return "first time"
        }

        let causes = frame.read.intersection(frame.changed)

        if !causes.isEmpty {
            return "for " + causes
                .map { name(of: frame.written[$0]) }
                .sorted()
                .joined(separator: ", ")
        }

        return frame.everything ? "the whole tree" : "with its parent"
    }

    /// What the author calls a written state: the property a walk named it by,
    /// else its type - worked out only when asked, never as it is written.
    static func name(of state: AnyObject?) -> String {
        guard let state else { return "state" }

        return (state as? AuthorNamed)?.authorName ?? String(describing: type(of: state))
    }

    /// A type without its module, which is what an author calls it.
    private static func short(_ type: String) -> String {
        String(type.split(separator: ".").last ?? "a view")
    }

    /// A state's name as the author reads it: the walk's path without its leading
    /// dot and the wrapper's underscore.
    nonisolated static func readable(_ path: String) -> String {
        var name = Substring(path)

        while name.first == "." || name.first == "_" {
            name = name.dropFirst()
        }

        return name.isEmpty ? path : String(name)
    }
}

extension Element {
    /// Why this view is being described, and how often. This library's own.
    ///
    ///     Text(debugInfo())
    ///
    /// Answers the view's name, how many times the closure this is written in has
    /// been described, and which state this description is for -
    /// `"PlacedSample: 3 builds, for grabbing"`. A view described because an ancestor
    /// was says `with its parent`. Reading it causes no render; outside a body it
    /// says nothing is being described.
    ///
    /// - Returns: what is being described here, how often, and why.
    public func debugInfo() -> String {
        BuildScope.sentence()
    }
}
