// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
import UniformTypeIdentifiers
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One view's drags, as UIKit's own interactions: a drag interaction - turned on, as an iPhone leaves it off - carrying
/// the view's words as a string, and a drop interaction taking a drag of words, or of files from the system, copied
/// where the application keeps them. Each tells the host layer what it heard (`HeardInput`), which tells the element
/// by its rules. A private value is dragged the same way, carrying nothing another view takes, its way
/// told as a press dragged.
/// Design: docs/design/platforms/uikit/input.md#a-drag-between-views
@MainActor
final class UIKitDragAndDrop: NSObject, UIDragInteractionDelegate, UIDropInteractionDelegate {
    private weak var view: UIView?
    private let heard: (HeardInput) -> Void
    private var drag: UIDragInteraction?
    private var drop: UIDropInteraction?

    /// What a drag of the view carries and whether it takes drops, as it stands.
    private(set) var offered = DragAndDropOffer.none

    /// Whether the view provides a value for its local drop surface.
    private(set) var carriesPart = false

    /// Where the drag of a part began, in the window and in the view, and where it stands now, in the window.
    private var began: (window: CGPoint, view: Point)?
    private var now = CGPoint.zero

    init(view: UIView, heard: @escaping (HeardInput) -> Void) {
        self.view = view
        self.heard = heard
    }

    /// Puts on the view the interactions `offered` asks for, and takes away those it no longer does.
    func offer(_ offered: DragAndDropOffer, carriesPart: Bool = false) {
        guard let view else { return }
        self.offered = offered
        self.carriesPart = carriesPart
        let drags = offered.words != nil || carriesPart
        if drags, drag == nil {
            let interaction = UIDragInteraction(delegate: self)
            interaction.isEnabled = true
            view.addInteraction(interaction)
            drag = interaction
        } else if !drags, let interaction = drag {
            view.removeInteraction(interaction)
            drag = nil
        }
        let takes = offered.takesWords || offered.takesFiles
        if takes, drop == nil {
            let interaction = UIDropInteraction(delegate: self)
            view.addInteraction(interaction)
            drop = interaction
        } else if !takes, let interaction = drop {
            view.removeInteraction(interaction)
            drop = nil
        }
    }

    func detach() {
        offer(.none)
    }

    /// The kind a part's drag carries: nothing another view takes, the drag's own in this process.
    static let partKind = "org.stateui.local-value"

    /// The view of the surface the part belongs to, as the host layer says (`localDropTarget`); nil for none.
    var owner: () -> UIView? = { nil }

    /// The view of the surface owning the part `source` drags; nil where it drags none.
    static func owner(of source: UIView) -> UIView? {
        source.interactions.lazy.compactMap { ($0 as? UIDragInteraction)?.delegate as? UIKitDragAndDrop }.first?.owner()
    }

    /// What the view hears of a drag, told as UIKit's interactions tell it.
    func hearForTesting(_ input: HeardInput) {
        heard(input)
    }

    // MARK: - The drag of the view

    func dragInteraction(_ interaction: UIDragInteraction, itemsForBeginning session: any UIDragSession) -> [UIDragItem] {
        if carriesPart {
            let item = UIDragItem(itemProvider: NSItemProvider())
            item.localObject = Self.partKind
            session.localContext = view
            return [item]
        }
        guard let words = offered.words else { return [] }
        return [UIDragItem(itemProvider: NSItemProvider(object: words as NSString))]
    }

    /// The view lifted as it stands, cut to its box's outline on nothing - a capsule stays one - rather than on the
    /// system's rectangle.
    func dragInteraction(
        _ interaction: UIDragInteraction, previewForLifting item: UIDragItem, session: any UIDragSession
    ) -> UITargetedDragPreview? {
        liftedPreview()
    }

    /// What `dragInteraction(_:previewForLifting:session:)` lifts: nil where the view is gone.
    func liftedPreview() -> UITargetedDragPreview? {
        guard let view, view.window != nil else { return nil }
        let parameters = UIDragPreviewParameters()
        if let layout = view as? UIKitLayoutView {
            parameters.visiblePath = UIBezierPath(cgPath: layout.box.outlinePath(in: view.bounds))
            parameters.backgroundColor = .clear
        }
        return UITargetedDragPreview(view: view, parameters: parameters)
    }

    func dragInteraction(_ interaction: UIDragInteraction, sessionWillBegin session: any UIDragSession) {
        guard carriesPart else { return heard(.dragStarted) }
        guard let window = view?.window else { return }
        partBegan(at: session.location(in: window))
    }

    func dragInteraction(_ interaction: UIDragInteraction, sessionDidMove session: any UIDragSession) {
        guard carriesPart, let window = view?.window else { return }
        partMoved(to: session.location(in: window))
    }

    func dragInteraction(_ interaction: UIDragInteraction, session: any UIDragSession, didEndWith operation: UIDropOperation) {
        guard carriesPart else { return heard(.dragEnded) }
        partEnded(taken: operation == .move)
    }

    /// A part's drag began at `start`, in the window.
    func partBegan(at start: CGPoint) {
        guard let view else { return }
        let local = view.convert(start, from: nil)
        began = (start, Point(x: Double(local.x), y: Double(local.y)))
        now = start
        dragged(.began, x: 0, y: 0, from: began?.view ?? .zero)
    }

    /// A part's drag stands at `point`, in the window.
    func partMoved(to point: CGPoint) {
        guard let began else { return }
        now = point
        dragged(.changed, x: Double(point.x - began.window.x), y: Double(point.y - began.window.y), from: began.view)
    }

    /// A part let go where it stands: where its local surface took it, the drag ends there; anywhere else, or taken away,
    /// it is cancelled.
    func partEnded(taken: Bool) {
        guard let began else { return }
        self.began = nil
        dragged(taken ? .ended : .cancelled, x: Double(now.x - began.window.x), y: Double(now.y - began.window.y),
                from: began.view)
    }

    /// A part's drag at `phase`, `x` across and `y` down from where it began, `from`, in the view's points.
    func dragged(_ phase: GesturePhase, x: Double, y: Double, from: Point) {
        heard(.drag(phase, x: x, y: y, from: from))
    }

    // MARK: - A drag over the view

    /// Whether the drag carries a value of the application's own: no words and no file.
    private func carriesPart(_ session: any UIDropSession) -> Bool {
        session.items.contains { ($0.localObject as? String) == Self.partKind }
    }

    func dropInteraction(_ interaction: UIDropInteraction, canHandle session: any UIDropSession) -> Bool {
        guard !carriesPart(session) else { return false }
        return (offered.takesWords && session.canLoadObjects(ofClass: NSString.self))
            || (offered.takesFiles && carriesFiles(session))
    }

    /// Whether the drag carries files - items that are no plain words, or a view taking no words.
    private func carriesFiles(_ session: any UIDropSession) -> Bool {
        guard offered.takesWords else { return session.hasItemsConforming(toTypeIdentifiers: [UTType.item.identifier]) }
        return session.items.contains { !$0.itemProvider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) }
    }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidUpdate session: any UIDropSession) -> UIDropProposal {
        heard(.dragOver)
        return UIDropProposal(operation: .copy)
    }

    func dropInteraction(_ interaction: UIDropInteraction, sessionDidExit session: any UIDropSession) {
        heard(.dragLeft)
    }

    func dropInteraction(_ interaction: UIDropInteraction, performDrop session: any UIDropSession) {
        guard !carriesPart(session) else { return }
        if offered.takesFiles, carriesFiles(session) {
            let providers = session.items.map(\.itemProvider)
            Task { @MainActor [weak self] in
                var files: [ChosenFile] = []
                for provider in providers {
                    if let file = await Self.kept(provider) { files.append(file) }
                }
                self?.heard(.filesDropped(files))
            }
            return
        }
        _ = session.loadObjects(ofClass: NSString.self) { [weak self] loaded in
            let words = loaded.first.map { String(describing: $0) } ?? ""
            MainActor.assumeIsolated { self?.heard(.textDropped(words)) }
        }
    }

    /// The file `provider` holds, copied to a folder of the application's own - UIKit's copy lasts only while it
    /// hands it over - under the name the user knows it by; nil where it holds none.
    private static func kept(_ provider: NSItemProvider) async -> ChosenFile? {
        let type = provider.registeredTypeIdentifiers.first ?? UTType.data.identifier
        let suggested = provider.suggestedName
        return await withCheckedContinuation { done in
            _ = provider.loadFileRepresentation(forTypeIdentifier: type) { url, _ in
                guard let url else { return done.resume(returning: nil) }
                var name = suggested ?? url.lastPathComponent
                if (name as NSString).pathExtension.isEmpty, !url.pathExtension.isEmpty { name += "." + url.pathExtension }
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                let file = folder.appendingPathComponent(name)
                do {
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    try FileManager.default.copyItem(at: url, to: file)
                    done.resume(returning: ChosenFile(address: file.path, name: name))
                } catch {
                    done.resume(returning: nil)
                }
            }
        }
    }
}
#endif
