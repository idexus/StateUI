// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension SplitPresentation {
    func pointer(_ event: EventKey, over element: MountedElement, finger: Bool) {
        let previousInput = touchInput, previousHover = hovered, previousReveal = revealing
        if event == .pointerPressed || event == .pointerEntered || event == .pointerMoved {
            touchInput = finger
        }
        if element.type == SplitDividerContract.nodeType {
            if event == .pointerEntered || event == .pointerMoved { hovered = finger ? nil : element.id }
            if event == .pointerExited && hovered == element.id { hovered = nil }
        }
        if !finger && (event == .pointerMoved || event == .pointerEntered) {
            lastMotion = .now
            revealing = true
            if idle == nil {
                idle = Task { @MainActor [weak self] in
                    while let deadline = self?.lastMotion.advanced(by: .milliseconds(1200)) {
                        try? await Task.sleep(until: deadline, clock: .continuous)
                        guard !Task.isCancelled, let self else { return }
                        if self.lastMotion.advanced(by: .milliseconds(1200)) <= .now {
                            self.idle = nil
                            self.revealing = false
                            self.publishContexts()
                            return
                        }
                    }
                }
            }
        }
        if touchInput != previousInput || hovered != previousHover || revealing != previousReveal { publishContexts() }
    }

    func focus(_ value: Bool, on element: MountedElement) {
        if value { focused = element.id }
        else if focused == element.id { focused = nil }
        publishContexts()
    }

    func publishContexts() {
        guard !queued else { return }
        queued = true
        Task { @MainActor [weak self] in self?.publish() }
    }

    private func publish() {
        queued = false
        guard let owner, owner.lifecycle == .active, let tree = owner.tree else { return }
        let handles = owner.children.filter { $0.type == SplitDividerContract.nodeType && $0.lifecycle == .active }
        let docking = dropDivider
        let alive = Set(handles.map(\.mount))
        sent = sent.filter { alive.contains($0.key) }
        for handle in handles {
            guard handle.parent === owner, let handler = handle.handler(SplitDividerContract.contextChanged.token) else { continue }
            let valid = dividers[handle.id] != nil
            let over = valid && hovered == handle.id, focus = valid && focused == handle.id
            let resizing = valid && drag?.handle == handle.mount
            let line = dividers[handle.id]?.orientation ?? (orientation == .horizontal ? .vertical : .horizontal)
            let state = SplitDividerContext(orientation: line,
                isHovered: over, isFocused: focus, isResizing: resizing,
                isRevealed: valid && (touchInput || revealing || over || focus || resizing),
                isDropTarget: valid && handle.id == docking, isAdjustable: dividers[handle.id]?.isAdjustable == true)
            if sent[handle.mount] != state {
                sent[handle.mount] = state
                tree.raise(handler, [state.memberValue])
            }
        }
    }
}
