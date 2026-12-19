// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWeb

/// A drag between views, in Swift's words: what an element offers and takes, and what its drag listener heard.
/// Design: docs/design/platforms/web/input.md#a-drag-between-views
extension WebRelay {
    /// The element `element`'s drag carries `offered`'s words - its kind alone where it is a part its surface
    /// carries, `part` - and it takes drops as `offered` says; `listener` hears it.
    static func offerDrag(_ element: Int32, _ offered: DragAndDropOffer, part: Bool, _ listener: Int32) {
        utf8(offered.words ?? "") {
            stateui_web_offer_drag(
                element, $0, $1, offered.words == nil ? 0 : 1, offered.takesWords ? 1 : 0, offered.takesFiles ? 1 : 0,
                part ? 1 : 0, listener)
        }
    }

    /// The surface `owner` owns the part `element` drags, as the host layer says; 0 for none.
    static func partOwner(_ element: Int32, _ owner: Int32) {
        stateui_web_part_owner(element, owner)
    }

    /// The surface's proposal refuses its part where it is dragged now, or takes it.
    static func refuseParts(_ element: Int32, _ refusing: Bool) {
        stateui_web_refuse_parts(element, refusing ? 1 : 0)
    }

    /// The element `element`, a local drop surface, takes a part of its own dragged over it.
    static func takeParts(_ element: Int32, _ taking: Bool = true) {
        stateui_web_take_parts(element, taking ? 1 : 0)
    }

    /// What the drag listener being heard heard.
    static var dragHeard: HeardInput? {
        switch Int(stateui_web_event_number(0)) {
        case 0: .dragStarted
        case 1: .dragEnded
        case 2: .dragOver
        case 3: .dragLeft
        case 4: .textDropped(copyRead(length: stateui_web_drag_words()))
        case 5: .filesDropped(files(in: copyRead(length: stateui_web_drag_words())).map {
            ChosenFile(address: String($0.number), name: $0.name)
        })
        case 6...9:
            .drag([6: GesturePhase.began, 7: .changed, 8: .ended, 9: .cancelled][Int(stateui_web_event_number(0))] ?? .cancelled,
                  x: stateui_web_event_number(1), y: stateui_web_event_number(2),
                  from: Point(x: stateui_web_event_number(3), y: stateui_web_event_number(4)))
        default: nil
        }
    }
}
