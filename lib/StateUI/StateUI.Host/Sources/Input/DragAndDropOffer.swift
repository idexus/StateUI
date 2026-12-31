// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a view offers and takes of a drag: the words a drag of it carries, whether it takes words dropped on it, and
/// the kinds of file it takes dropped from the system - the same on every host.
/// Design: docs/design/host/runtime.md#a-drag-between-views
@_spi(Host) public struct DragAndDropOffer: Equatable, Sendable {
    /// The words a drag of the view carries; nil where it cannot be dragged.
    public let words: String?

    /// Whether the view takes words dropped on it.
    public let takesWords: Bool

    /// The kinds of file the view takes dropped from the system - any file where none is listed; nil where it takes
    /// no files.
    public let fileTypes: [FileType]?

    /// A view whose drag carries `words`, nil for none, which takes words where `takesWords` and files of
    /// `fileTypes` where they are given.
    public init(words: String?, takesWords: Bool, fileTypes: [FileType]? = nil) {
        self.words = words
        self.takesWords = takesWords
        self.fileTypes = fileTypes
    }

    /// Neither dragged nor taking drops.
    public static let none = DragAndDropOffer(words: nil, takesWords: false)

    /// Whether the view takes files dropped on it.
    public var takesFiles: Bool { fileTypes != nil }

    /// Of `files` dropped on the view, those of the kinds it takes, in order: a file of a kind by its name's
    /// extension, any file where it lists no kind.
    /// Design: docs/design/host/runtime.md#files-dropped-on-a-view
    public func taken(_ files: [ChosenFile]) -> [ChosenFile] {
        guard let fileTypes else { return [] }
        guard !fileTypes.isEmpty else { return files }
        let extensions = Set(fileTypes.flatMap(\.extensions))
        return files.filter { file in
            guard let dot = file.name.lastIndex(of: ".") else { return false }
            return extensions.contains(String(file.name[file.name.index(after: dot)...]).lowercased())
        }
    }
}

/// A view that takes drops, as the contract tells what a drag does over it whatever its toolkit repeats or leaves
/// out: over once as a drag comes, however often the toolkit says it is still there; left as it goes without being
/// let go - never after a drop; dropped as it is let go there.
/// Design: docs/design/host/runtime.md#a-drag-between-views
@_spi(Host) public struct DragOver: Sendable {
    private var isOver = false

    /// No drag over the view.
    public init() {}

    /// A drag is over the view: whether the view hears it - only as it comes.
    public mutating func over() -> Bool {
        defer { isOver = true }
        return !isOver
    }

    /// The drag went away without being let go: whether the view hears it - only once it heard it come.
    public mutating func left() -> Bool {
        defer { isOver = false }
        return isOver
    }

    /// The drag was let go over the view: it is over it no more, and no leaving follows.
    public mutating func dropped() {
        isOver = false
    }
}

extension MountedElement {
    /// What the element's view offers and takes of a drag, as its properties say - or as they said when its own drag under way
    /// began: a toolkit given another source as it drags one loses that drag's end, so a change since is offered once it ends.
    /// Design: docs/design/host/runtime.md#a-drag-between-views
    public var dragAndDropOffer: DragAndDropOffer { ownDrag?.offer ?? offerSaid }

    private var offerSaid: DragAndDropOffer {
        DragAndDropOffer(
            words: value(.isDraggable)?.bool == false ? nil : value(.dragText)?.string,
            takesWords: value(.allowsDrop)?.bool == true,
            fileTypes: value(.droppedFileTypes).flatMap([FileType].init(memberValue:)))
    }

    /// The view's own drag began, carrying a value of the application's or words. One whose end never came gives way to it, its
    /// offer standing: that is what the host offers still.
    func ownDragBegan(carriesValue: Bool) {
        ownDrag = (dragAndDropOffer, carriesValue)
    }

    /// The view's own drag ended: what was said meanwhile is offered now.
    func ownDragEnded() {
        guard let ended = ownDrag else { return }
        ownDrag = nil
        guard lifecycle == .active, ended.offer != offerSaid || ended.carriesValue != carriesLocalValue else { return }
        native.applied(changed: [ViewContract.isDraggable.token, ViewContract.dragText.token], wasDescribed: true)
    }

    /// Every element in this subtree whose view takes words or files dropped on it, in the tree's order: what a toolkit asks for under a
    /// drag where a window, not each view, takes it.
    public var takingDrops: [MountedElement] {
        let taking = dragAndDropOffer.takesWords || dragAndDropOffer.takesFiles
        return (taking ? [self] : []) + children.flatMap(\.takingDrops)
    }
}
