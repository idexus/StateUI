// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

struct CollectedFrames: Equatable {
    var revision: UInt64 = 0
    var frames: [AnyHashable: Rect] = [:]
    var visible: [AnyHashable: Rect] = [:]
    var mounts: [AnyHashable: UInt64] = [:]
    var repeated: Set<AnyHashable> = []
}

extension MountedElement {
    func collectFrames() {
        guard lifecycle == .active else { return }
        if type == .itemsView { cells?.reportVisible() }
        guard let request = frameRequest, let kind = request.collects, let deliver = request.deliver,
              let origin = native.frameNumbers(), origin.count >= 6 else { return }
        var result = CollectedFrames()
        result.revision = collectedFrames?.revision ?? 0

        func intersection(_ a: Rect, _ b: Rect) -> Rect {
            let x = max(a.x, b.x), y = max(a.y, b.y)
            return Rect(x: x, y: y, width: max(0, min(a.x + a.width, b.x + b.width) - x),
                        height: max(0, min(a.y + a.height, b.y + b.height) - y))
        }
        func visit(_ item: MountedElement, clip: Rect) {
            guard item.lifecycle == .active, item.standsShown else { return }
            let tag = item.frameRequest
            var inside = clip
            let clips = item.type == .scrollView || item.type == .itemsView || item.bool(.clipsContent) == true
            if clips || tag?.kind == kind {
                guard let numbers = item.native.frameNumbers(), numbers.count >= 6 else { return }
                let rect = Rect(x: numbers[4] - origin[4], y: numbers[5] - origin[5], width: numbers[2], height: numbers[3])
                let shown = intersection(clip, rect)
                if tag?.kind == kind, let key = tag?.key {
                    if result.mounts.updateValue(item.mount, forKey: key) != nil {
                        result.repeated.insert(key)
                        result.frames[key] = nil
                        result.visible[key] = nil
                    } else {
                        result.frames[key] = rect
                        if shown.width > 0 && shown.height > 0 { result.visible[key] = shown }
                    }
                }
                if clips { inside = shown }
            }
            if tag?.collects == kind { return }
            for child in item.children { visit(child, clip: inside) }
        }
        if standsInSight {
            let room = Rect(x: 0, y: 0, width: origin[2], height: origin[3])
            for child in children { visit(child, clip: room) }
        }
        guard result != collectedFrames else { return }
        result.revision &+= 1
        collectedFrames = result
        if !result.repeated.isEmpty { CoreLink().complain("Duplicate frame keys were omitted from the layout snapshot.") }
        deliver(result.revision, result.frames, result.visible)
    }
}
