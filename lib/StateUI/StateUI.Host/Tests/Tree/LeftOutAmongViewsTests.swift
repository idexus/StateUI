// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// What an element among views leaves out of what was written on it is said alike on every host: a toggle's pictures,
/// which only a menu's entry and a bar's item show.
@MainActor
final class LeftOutAmongViewsTests: XCTestCase {
    private func toggle(_ type: NodeType, _ properties: [PropertyKey: MemberValue]) -> HostPatch {
        var toggle = HostPatch(id: .named("ruler"), type: type)
        toggle.properties = [.text: .string("Ruler")].merging(properties) { _, said in said }
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .arranged([toggle])
        return root
    }

    /// What the tree holds once `patches` are taken, the first whole: whether a toggle among views leaves a picture
    /// out.
    private func leavesOut(_ patches: HostPatch...) -> Bool {
        let runtime = HostRuntime.still()
        for (index, patch) in patches.enumerated() { runtime.tree.apply(patch, complete: index == 0) }
        return runtime.tree.root.map(LeftOutAmongViews.leavesAPictureOut(under:)) ?? false
    }

    /// `properties` written on the toggle a later message, sparse.
    private func later(_ properties: [PropertyKey: MemberValue]) -> HostPatch {
        var toggle = HostPatch(id: .named("ruler"), type: .toggle)
        toggle.properties = properties
        var root = HostPatch(id: .named("root"), type: .stack)
        root.children = .changed([toggle])
        return root
    }

    /// A switch or a box among views given a picture says it is left out, once; a toggle's button shows it, and so do
    /// a menu's and a bar's setting.
    func testASwitchOrABoxAmongViewsSaysItsPictureIsLeftOut() {
        let button = ToggleKind.button.memberValue
        XCTAssertTrue(leavesOut(toggle(.toggle, [.icon: .string("ruler.png")])), "the automatic form, a switch or a box")
        XCTAssertTrue(leavesOut(toggle(.toggle, [.offIcon: .string("ruler.png")])))
        XCTAssertTrue(leavesOut(toggle(.toggle, [.icon: .string("ruler.png"), ToggleContract.kind.token: ToggleKind.switch.memberValue])))
        XCTAssertFalse(leavesOut(toggle(.toggle, [:])), "no picture, nothing said")
        XCTAssertFalse(leavesOut(toggle(.toggle, [.icon: .string("ruler.png"), ToggleContract.kind.token: button])), "a button shows it")
        XCTAssertFalse(leavesOut(toggle(.menuToggle, [.icon: .string("ruler.png")])))
        XCTAssertFalse(leavesOut(toggle(.toolbarToggle, [.icon: .string("ruler.png")])))

        let runtime = HostRuntime.still()
        runtime.tree.apply(toggle(.toggle, [.icon: .string("ruler.png")]), complete: true)
        XCTAssertTrue(hasComplained(LeftOutAmongViews.togglePicture), "said as the tree takes it")
    }

    /// A switch or a box among views given a box's look or a picture's placement says they are left out, once; a
    /// toggle's button stands in its box, and its background stands on every form.
    func testASwitchOrABoxAmongViewsSaysItsBoxIsLeftOut() {
        let button = ToggleKind.button.memberValue
        for written: [PropertyKey: MemberValue] in [
            [BorderElementContract.stroke.token: Brush.solidColor(.red).memberValue],
            [BorderElementContract.lineWidth.token: .number(2)], [.shape: BoxShape.capsule.memberValue],
            [.iconSide: IconSide.top.memberValue], [.iconSpacing: .number(4)], [.iconSize: .number(15)],
            [.padding: Insets(4).memberValue],
        ] {
            XCTAssertTrue(leavesABoxOut(toggle(.toggle, written)), "\(written.keys): the automatic form, a switch or a box")
            XCTAssertFalse(leavesABoxOut(toggle(.toggle, written.merging([ToggleContract.kind.token: button]) { a, _ in a })),
                           "a button stands in it")
        }
        XCTAssertFalse(leavesABoxOut(toggle(.toggle, [.background: Material.color(.red).memberValue])), "a background stands")
        XCTAssertFalse(leavesABoxOut(toggle(.toggle, [:])), "nothing written, nothing said")
        XCTAssertTrue(leavesABoxOut(toggle(.toggle, [ToggleContract.kind.token: button, .iconSize: .number(15)]),
                                    later([ToggleContract.kind.token: ToggleKind.checkbox.memberValue])),
                      "a button made a box leaves its placement out")

        let runtime = HostRuntime.still()
        runtime.tree.apply(toggle(.toggle, [.shape: BoxShape.capsule.memberValue]), complete: true)
        XCTAssertTrue(hasComplained(LeftOutAmongViews.toggleBox), "said as the tree takes it")
    }

    /// What the tree holds once `patches` are taken, the first whole: whether a toggle among views leaves its box out.
    private func leavesABoxOut(_ patches: HostPatch...) -> Bool {
        let runtime = HostRuntime.still()
        for (index, patch) in patches.enumerated() { runtime.tree.apply(patch, complete: index == 0) }
        return runtime.tree.root.map(LeftOutAmongViews.leavesABoxOut(under:)) ?? false
    }

    /// A later message is judged by what the toggle then holds, not by what it carries: a picture written on a
    /// button stands, a picture written on a box is left out, and a button made a box leaves its picture out.
    func testALaterMessageIsJudgedByWhatTheToggleHolds() {
        let button = ToggleKind.button.memberValue
        XCTAssertFalse(leavesOut(toggle(.toggle, [ToggleContract.kind.token: button]), later([.icon: .string("ruler.png")])))
        XCTAssertTrue(leavesOut(toggle(.toggle, [ToggleContract.kind.token: ToggleKind.checkbox.memberValue]),
                                later([.icon: .string("ruler.png")])))
        XCTAssertTrue(leavesOut(toggle(.toggle, [ToggleContract.kind.token: button, .icon: .string("ruler.png")]),
                                later([ToggleContract.kind.token: ToggleKind.switch.memberValue])))
    }
}
