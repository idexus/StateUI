// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

@MainActor
final class AppKitMotionTests: XCTestCase {
    @MainActor
    func testAPropertyTransitionBeginsAtItsStandingValueAndLandsExactly() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("label"), type: .text)
        initial.properties[.opacity] = .number(0.25)
        host.applyForTesting(initial)

        var changed = HostPatch(id: .named("label"), type: .text)
        changed.properties[.opacity] = .number(0.75)
        changed.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        let label = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        XCTAssertEqual(label.alphaValue, 0.25, accuracy: 0.000_001)
        XCTAssertTrue(host.describedMotionActiveForTesting)

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(label.alphaValue, 0.5, accuracy: 0.000_001)

        now = 200
        host.advanceAnimationsForTesting()
        XCTAssertEqual(label.alphaValue, 0.75, accuracy: 0.000_001)
        XCTAssertFalse(host.describedMotionActiveForTesting)

        now = 300
        host.advanceAnimationsForTesting()
        XCTAssertEqual(label.alphaValue, 0.75, accuracy: 0.000_001)
    }

    @MainActor
    func testANewMovingPropertyStartsAtItsNativeDefault() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        host.applyForTesting(HostPatch(id: .named("label"), type: .text))

        var changed = HostPatch(id: .named("label"), type: .text)
        changed.properties[.opacity] = .number(0)
        changed.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        let label = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        XCTAssertEqual(label.alphaValue, 1, accuracy: 0.000_001)

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(label.alphaValue, 0.5, accuracy: 0.000_001)
    }

    @MainActor
    func testNewPlanarTransformPropertiesStartAtIdentityTogether() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        host.applyForTesting(HostPatch(id: .named("label"), type: .text))

        var changed = HostPatch(id: .named("label"), type: .text)
        changed.properties[.translationX] = .number(10)
        changed.properties[.scale] = .number(2)
        changed.describedMotions[.translationX] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        changed.describedMotions[.scale] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        let label = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        var transform = try XCTUnwrap(label.layer).affineTransform()
        XCTAssertEqual(transform.tx, 0, accuracy: 0.000_001)
        XCTAssertEqual(transform.a, 1, accuracy: 0.000_001)

        now = 100
        host.advanceAnimationsForTesting()
        transform = try XCTUnwrap(label.layer).affineTransform()
        XCTAssertEqual(transform.tx, 5, accuracy: 0.000_001)
        XCTAssertEqual(transform.a, 1.5, accuracy: 0.000_001)
    }

    @MainActor
    func testNewStackGeometryStartsAtZeroTogether() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        host.applyForTesting(HostPatch(id: .named("stack"), type: .stack))

        var changed = HostPatch(id: .named("stack"), type: .stack)
        changed.properties[.padding] = .numbers([20, 40, 60, 80])
        changed.properties[StackElementContract.spacing.token] = .number(10)
        changed.describedMotions[.padding] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        changed.describedMotions[StackElementContract.spacing.token] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        let stack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        XCTAssertEqual(stack.padding.top, 0, accuracy: 0.000_001)
        XCTAssertEqual(stack.padding.start, 0, accuracy: 0.000_001)
        XCTAssertEqual(stack.padding.bottom, 0, accuracy: 0.000_001)
        XCTAssertEqual(stack.padding.end, 0, accuracy: 0.000_001)
        XCTAssertEqual(stack.spacing, 0, accuracy: 0.000_001)

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(stack.padding.top, 20, accuracy: 0.000_001)
        XCTAssertEqual(stack.padding.start, 10, accuracy: 0.000_001)
        XCTAssertEqual(stack.padding.bottom, 40, accuracy: 0.000_001)
        XCTAssertEqual(stack.padding.end, 30, accuracy: 0.000_001)
        XCTAssertEqual(stack.spacing, 5, accuracy: 0.000_001)
    }

    @MainActor
    func testOnePropertyFrameArrangesEachChangedAncestorOnce() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var label = HostPatch(id: .named("label"), type: .text)
        label.properties[.opacity] = .number(0)
        label.properties[.translationX] = .number(0)
        var initial = HostPatch(id: .named("stack"), type: .stack)
        initial.properties[.padding] = .numbers([0, 0, 0, 0])
        initial.properties[StackElementContract.spacing.token] = .number(0)
        initial.children = .arranged([label])
        host.applyForTesting(initial)

        var movingLabel = HostPatch(id: .named("label"), type: .text)
        movingLabel.properties[.opacity] = .number(1)
        movingLabel.properties[.translationX] = .number(10)
        movingLabel.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        movingLabel.describedMotions[.translationX] = HostDescribedMotion(
            law: .eased(.milliseconds(200), curve: .linear))
        var moving = HostPatch(id: .named("stack"), type: .stack)
        moving.properties[.padding] = .numbers([20, 40, 60, 80])
        moving.properties[StackElementContract.spacing.token] = .number(10)
        moving.describedMotions[.padding] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        moving.describedMotions[StackElementContract.spacing.token] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        moving.children = .changed([movingLabel])
        host.applyForTesting(moving)

        let stack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let nativeLabel = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        let arrangementsBeforeFrame = stack.arrangementCountForTesting

        now = 100
        host.advanceAnimationsForTesting()

        XCTAssertEqual(
            stack.arrangementCountForTesting - arrangementsBeforeFrame,
            1)
        XCTAssertEqual(stack.padding.top, 20, accuracy: 0.000_001)
        XCTAssertEqual(stack.padding.start, 10, accuracy: 0.000_001)
        XCTAssertEqual(stack.spacing, 5, accuracy: 0.000_001)
        XCTAssertEqual(nativeLabel.alphaValue, 0.5, accuracy: 0.000_001)
        XCTAssertEqual(
            try XCTUnwrap(nativeLabel.layer).affineTransform().tx,
            5,
            accuracy: 0.000_001)
    }

    @MainActor
    func testAnOrdinaryViewMotionFrameDoesNotResynchronizeTheWindowShell() {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        func tree(children: HostChildrenUpdate) -> HostPatch {
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.children = children
            var page = HostPatch(id: .named("page"), type: .page)
            page.children = .arranged([stack])
            var window = HostPatch(id: .named("window"), type: .window)
            window.children = .arranged([page])
            return windowTree(window)
        }

        var initialBox = HostPatch(id: .named("box"), type: .rectangle)
        initialBox.properties[VisualElementContract.width.token] = .number(120)
        host.applyForTesting(tree(children: .arranged([initialBox])))

        var changedBox = HostPatch(id: .named("box"), type: .rectangle)
        changedBox.properties[VisualElementContract.width.token] = .number(300)
        changedBox.describedMotions[VisualElementContract.width.token] = HostDescribedMotion(
            law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(tree(children: .changed([changedBox])))
        let synchronizationsBeforeFrame = host.windowSynchronizationCountForTesting

        now = 100
        host.advanceAnimationsForTesting()

        XCTAssertEqual(
            host.windowSynchronizationCountForTesting,
            synchronizationsBeforeFrame)
    }

    @MainActor
    func testAPropertySizeMotionReusesItsNativeConstraintAcrossFrames() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("box"), type: .rectangle)
        initial.properties[VisualElementContract.width.token] = .number(120)
        host.applyForTesting(initial)

        var changed = HostPatch(id: .named("box"), type: .rectangle)
        changed.properties[VisualElementContract.width.token] = .number(300)
        changed.describedMotions[VisualElementContract.width.token] = HostDescribedMotion(
            law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        let box = try XCTUnwrap(host.viewForTesting(id: .named("box")))
        let standing = try XCTUnwrap(box.constraints.first {
            $0.firstAttribute == .width && $0.relation == .equal
        })
        XCTAssertEqual(standing.constant, 120, accuracy: 0.001)

        now = 100
        host.advanceAnimationsForTesting()

        let moving = try XCTUnwrap(box.constraints.first {
            $0.firstAttribute == .width && $0.relation == .equal
        })
        XCTAssertTrue(moving === standing)
        XCTAssertEqual(moving.constant, 210, accuracy: 0.001)
    }

    @MainActor
    func testDrivenStatesFromOneFrameArrangeTheirCommonAncestorOnce() throws {
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }

        func child(_ id: String, state: Int32) -> HostPatch {
            var child = HostPatch(id: .named(id), type: .rectangle)
            child.properties[VisualElementContract.height.token] = .number(40)
            child.driven = .replace([
                VisualElementContract.height.token: HostStateAttachment(
                    state: state, direction: .inOut, door: .animated, laneKind: .number),
            ])
            return child
        }

        var stack = HostPatch(id: .named("stack"), type: .stack)
        stack.children = .arranged([
            child("first", state: handMadeState(81)),
            child("second", state: handMadeState(82)),
        ])
        host.applyForTesting(stack)

        let nativeStack = try XCTUnwrap(
            host.viewForTesting(id: .named("stack")) as? AppKitStackView)
        let arrangementsBeforeFrame = nativeStack.arrangementCountForTesting
        func landed(_ value: Double) -> CarriedForm {
            HostBoundary.value(of: HostChannelLanes(
                value: [value],
                destination: [value],
                velocity: [0],
                law: .none,
                completion: nil,
                stopped: 0))
        }

        host.applyStatesForTesting([handMadeState(81): landed(70), handMadeState(82): landed(90)])

        XCTAssertEqual(
            nativeStack.arrangementCountForTesting - arrangementsBeforeFrame,
            1)
    }

    @MainActor
    func testAnUnrelatedSparsePropertyLeavesMotionRunning() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("label"), type: .text)
        initial.properties[.opacity] = .number(0)
        host.applyForTesting(initial)

        var moving = HostPatch(id: .named("label"), type: .text)
        moving.properties[.opacity] = .number(1)
        moving.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(moving)

        now = 50
        host.advanceAnimationsForTesting()
        let label = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        XCTAssertEqual(label.alphaValue, 0.25, accuracy: 0.000_001)

        var unrelated = HostPatch(id: .named("label"), type: .text)
        unrelated.properties[.text] = .string("still moving")
        host.applyForTesting(unrelated)
        XCTAssertTrue(host.describedMotionActiveForTesting)

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(label.alphaValue, 0.5, accuracy: 0.000_001)
    }

    @MainActor
    func testAPropertyMotionDoesNotRewriteTheUsersScrollPosition() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var content = HostPatch(id: .named("content"), type: .rectangle)
        content.properties[VisualElementContract.width.token] = .number(100)
        content.properties[VisualElementContract.height.token] = .number(500)
        var initial = HostPatch(id: .named("scroll"), type: .scrollView)
        initial.properties[.orientations] = .enumeration(Orientations.vertical.rawValue)
        initial.properties[.scrollOffset] = .numbers([0, 0])
        initial.properties[.opacity] = .number(0)
        initial.children = .arranged([content])
        host.applyForTesting(initial)

        let scroll = try XCTUnwrap(
            host.viewForTesting(id: .named("scroll")) as? AppKitScrollView)
        scroll.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        scroll.layoutSubtreeIfNeeded()
        scroll.beginMovementForTesting()
        scroll.moveAsUserForTesting(to: NSPoint(x: 0, y: 120))
        XCTAssertEqual(scroll.offset.y, 120, accuracy: 0.001)

        var moving = HostPatch(id: .named("scroll"), type: .scrollView)
        moving.properties[.opacity] = .number(1)
        moving.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(moving)
        XCTAssertEqual(scroll.offset.y, 120, accuracy: 0.001)

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(scroll.offset.y, 120, accuracy: 0.001)
    }

    @MainActor
    func testReducedMotionAssignsThePropertyTargetImmediately() throws {
        var initial = HostPatch(id: .named("label"), type: .text)
        initial.properties[.opacity] = .number(0)
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { 0 },
            reducesMotion: { true })
        defer { host.finish() }
        host.applyForTesting(initial)

        var changed = HostPatch(id: .named("label"), type: .text)
        changed.properties[.opacity] = .number(1)
        changed.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        let label = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        XCTAssertEqual(label.alphaValue, 1, accuracy: 0.000_001)
        XCTAssertFalse(host.describedMotionActiveForTesting)
    }

    @MainActor
    func testEnablingReducedMotionLandsAnActivePropertyTransition() throws {
        var now = 0.0
        var reduced = false
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { reduced })
        defer { host.finish() }

        var initial = HostPatch(id: .named("label"), type: .text)
        initial.properties[.opacity] = .number(0)
        host.applyForTesting(initial)

        var changed = HostPatch(id: .named("label"), type: .text)
        changed.properties[.opacity] = .number(1)
        changed.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        now = 50
        host.advanceAnimationsForTesting()
        let label = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        XCTAssertEqual(label.alphaValue, 0.25, accuracy: 0.000_001)

        reduced = true
        now = 60
        host.advanceAnimationsForTesting()

        XCTAssertEqual(label.alphaValue, 1, accuracy: 0.000_001)
        XCTAssertFalse(host.describedMotionActiveForTesting)
    }

    @MainActor
    func testAPropertyWithoutATransitionInterruptsTheActiveChannel() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("label"), type: .text)
        initial.properties[.opacity] = .number(0)
        host.applyForTesting(initial)

        var moving = HostPatch(id: .named("label"), type: .text)
        moving.properties[.opacity] = .number(1)
        moving.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(moving)

        now = 100
        host.advanceAnimationsForTesting()
        let label = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        XCTAssertEqual(label.alphaValue, 0.5, accuracy: 0.000_001)

        var snapped = HostPatch(id: .named("label"), type: .text)
        snapped.properties[.opacity] = .number(0.25)
        host.applyForTesting(snapped)
        XCTAssertEqual(label.alphaValue, 0.25, accuracy: 0.000_001)
        XCTAssertFalse(host.describedMotionActiveForTesting)

        now = 300
        host.advanceAnimationsForTesting()
        XCTAssertEqual(label.alphaValue, 0.25, accuracy: 0.000_001)
    }

    @MainActor
    func testClearingAPropertyInterruptsMotionAndRestoresItsNativeDefault() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("label"), type: .text)
        initial.properties[.opacity] = .number(0.2)
        host.applyForTesting(initial)

        var moving = HostPatch(id: .named("label"), type: .text)
        moving.properties[.opacity] = .number(0.8)
        moving.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(moving)

        now = 100
        host.advanceAnimationsForTesting()
        let label = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        XCTAssertEqual(label.alphaValue, 0.5, accuracy: 0.000_001)

        var cleared = HostPatch(id: .named("label"), type: .text)
        cleared.clearedProperties = [.opacity]
        host.applyForTesting(cleared)
        XCTAssertEqual(label.alphaValue, 1, accuracy: 0.000_001)
        XCTAssertFalse(host.describedMotionActiveForTesting)

        now = 300
        host.advanceAnimationsForTesting()
        XCTAssertEqual(label.alphaValue, 1, accuracy: 0.000_001)
    }

    @MainActor
    func testAPropertyRetargetCarriesItsCurrentVelocity() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("label"), type: .text)
        initial.properties[.opacity] = .number(0)
        host.applyForTesting(initial)

        var first = HostPatch(id: .named("label"), type: .text)
        first.properties[.opacity] = .number(1)
        first.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(first)

        now = 100
        host.advanceAnimationsForTesting()
        let label = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        XCTAssertEqual(label.alphaValue, 0.5, accuracy: 0.000_001)

        var second = HostPatch(id: .named("label"), type: .text)
        second.properties[.opacity] = .number(0.2)
        second.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(second)
        XCTAssertEqual(label.alphaValue, 0.5, accuracy: 0.000_001)

        now = 101
        host.advanceAnimationsForTesting()
        XCTAssertGreaterThan(label.alphaValue, 0.5)

        now = 300
        host.advanceAnimationsForTesting()
        XCTAssertEqual(label.alphaValue, 0.2, accuracy: 0.000_001)
        XCTAssertFalse(host.describedMotionActiveForTesting)
    }

    @MainActor
    func testEqualAuthoredIDsInDifferentBranchesOwnDifferentChannels() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        func label(opacity: Double) -> HostPatch {
            var label = HostPatch(id: .named("same"), type: .text)
            label.properties[.opacity] = .number(opacity)
            return label
        }

        func branch(_ id: String, child: HostPatch) -> HostPatch {
            var branch = HostPatch(id: .named(id), type: .stack)
            branch.properties[StackContract.orientation.token] = Orientation.horizontal.memberValue
            branch.children = .arranged([child])
            return branch
        }

        var initial = HostPatch(id: .named("root"), type: .stack)
        initial.children = .arranged([
            branch("first", child: label(opacity: 0)),
            branch("second", child: label(opacity: 1)),
        ])
        host.applyForTesting(initial)

        func changedLabel(opacity: Double) -> HostPatch {
            var label = HostPatch(id: .named("same"), type: .text)
            label.properties[.opacity] = .number(opacity)
            label.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
            return label
        }

        func changedBranch(_ id: String, child: HostPatch) -> HostPatch {
            var branch = HostPatch(id: .named(id), type: .stack)
            branch.properties[StackContract.orientation.token] = Orientation.horizontal.memberValue
            branch.children = .changed([child])
            return branch
        }

        var changed = HostPatch(id: .named("root"), type: .stack)
        changed.children = .changed([
            changedBranch("first", child: changedLabel(opacity: 1)),
            changedBranch("second", child: changedLabel(opacity: 0)),
        ])
        host.applyForTesting(changed)

        now = 50
        host.advanceAnimationsForTesting()
        let labels = host.viewsForTesting(id: .named("same"))
        XCTAssertEqual(labels.count, 2)
        XCTAssertEqual(labels[0].alphaValue, 0.25, accuracy: 0.000_001)
        XCTAssertEqual(labels[1].alphaValue, 0.75, accuracy: 0.000_001)
    }

    @MainActor
    func testRemovingAMovingElementDropsItsHostChannel() {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { 0 },
            reducesMotion: { false })
        defer { host.finish() }

        var label = HostPatch(id: .named("label"), type: .text)
        label.properties[.opacity] = .number(0)
        var initial = HostPatch(id: .named("root"), type: .stack)
        initial.children = .arranged([label])
        host.applyForTesting(initial)

        var movingLabel = HostPatch(id: .named("label"), type: .text)
        movingLabel.properties[.opacity] = .number(1)
        movingLabel.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        var moving = HostPatch(id: .named("root"), type: .stack)
        moving.children = .changed([movingLabel])
        host.applyForTesting(moving)
        XCTAssertTrue(host.describedMotionActiveForTesting)

        var removed = HostPatch(id: .named("root"), type: .stack)
        removed.children = .arranged([])
        host.applyForTesting(removed)
        XCTAssertFalse(host.describedMotionActiveForTesting)
    }

    @MainActor
    func testReplacingAMovingElementDoesNotAdoptItsPresentation() throws {
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { 0 },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("label"), type: .text)
        initial.properties[.opacity] = .number(0)
        host.applyForTesting(initial)
        let original = try XCTUnwrap(host.viewForTesting(id: .named("label")))

        var moving = HostPatch(id: .named("label"), type: .text)
        moving.properties[.opacity] = .number(1)
        moving.describedMotions[.opacity] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(moving)
        XCTAssertTrue(host.describedMotionActiveForTesting)

        var replacement = HostPatch(id: .named("label"), type: .text)
        replacement.replace = true
        replacement.properties[.opacity] = .number(0.4)
        host.applyForTesting(replacement)

        let replaced = try XCTUnwrap(host.viewForTesting(id: .named("label")))
        XCTAssertFalse(replaced === original)
        XCTAssertEqual(replaced.alphaValue, 0.4, accuracy: 0.000_001)
        XCTAssertFalse(host.describedMotionActiveForTesting)
    }

    @MainActor
    func testANumberListKeepsItsShapeWhileItMoves() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("box"), type: .rectangle)
        initial.properties[.cornerRadius] = .numbers([0, 10, 20, 30])
        host.applyForTesting(initial)

        var changed = HostPatch(id: .named("box"), type: .rectangle)
        changed.properties[.cornerRadius] = .numbers([20, 30, 40, 50])
        changed.describedMotions[.cornerRadius] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        now = 100
        host.advanceAnimationsForTesting()
        let box = try XCTUnwrap(
            host.viewForTesting(id: .named("box")) as? AppKitShapeView)
        XCTAssertEqual(box.cornersForTesting, [10, 20, 40, 30], "clockwise from the top left")
    }

    @MainActor
    func testNewStructuredCornerRadiiStartAtZeroWithoutChangingShape() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        host.applyForTesting(HostPatch(id: .named("box"), type: .rectangle))

        var changed = HostPatch(id: .named("box"), type: .rectangle)
        changed.properties[.cornerRadius] = .numbers([10, 20, 30, 40])
        changed.describedMotions[.cornerRadius] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        let box = try XCTUnwrap(
            host.viewForTesting(id: .named("box")) as? AppKitShapeView)
        XCTAssertEqual(box.cornersForTesting, [0, 0, 0, 0])

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(box.cornersForTesting, [5, 10, 20, 15], "clockwise from the top left")
    }

    @MainActor
    func testASliderTransitionBeginsAtTheUsersLiveNativeValue() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("slider"), type: .slider)
        initial.properties[.value] = .number(0)
        host.applyForTesting(initial)

        let slider = try XCTUnwrap(
            host.viewForTesting(id: .named("slider"))?.standingControl as? AppKitSliderView)
        slider.doubleValue = 0.8

        var changed = HostPatch(id: .named("slider"), type: .slider)
        changed.properties[.value] = .number(1)
        changed.describedMotions[.value] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)
        XCTAssertEqual(slider.doubleValue, 0.8, accuracy: 0.000_001)

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(slider.doubleValue, 0.9, accuracy: 0.000_001)
    }

    @MainActor
    func testAProgressTransitionBeginsAtItsClampedNativeValue() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("progress"), type: .progressBar)
        initial.properties[.progress] = .number(-1)
        host.applyForTesting(initial)

        var changed = HostPatch(id: .named("progress"), type: .progressBar)
        changed.properties[.progress] = .number(1)
        changed.describedMotions[.progress] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        let progress = try XCTUnwrap(
            host.viewForTesting(id: .named("progress")) as? AppKitProgressBarView)
        XCTAssertEqual(progress.doubleValue, 0, accuracy: 0.000_001)

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(progress.doubleValue, 0.5, accuracy: 0.000_001)
    }

    @MainActor
    func testAWindowWidthTransitionStartsAtTheUsersLiveContentSizeAndPreservesHeight() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = testWindow()
        initial.properties[WindowContract.width.token] = .number(600)
        initial.properties[WindowContract.height.token] = .number(400)
        host.applyForTesting(windowTree(initial))

        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 800, height: 500))

        var changed = HostPatch(id: .named("window"), type: .window)
        changed.properties[WindowContract.width.token] = .number(1_000)
        changed.describedMotions[WindowContract.width.token] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(windowChange(changed))

        XCTAssertEqual(window.contentRect(forFrameRect: window.frame).size.width, 800, accuracy: 0.001)
        XCTAssertEqual(window.contentRect(forFrameRect: window.frame).size.height, 500, accuracy: 0.001)

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(window.contentRect(forFrameRect: window.frame).size.width, 900, accuracy: 0.001)
        XCTAssertEqual(window.contentRect(forFrameRect: window.frame).size.height, 500, accuracy: 0.001)
    }

    /// A frame moving a window's size moves the window and its chrome alone: no window is made or closed, no sheet,
    /// menu or restorable state taken again, frame after frame.
    @MainActor
    func testAWindowFrameMotionMovesTheWindowAlone() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = testWindow()
        initial.properties[WindowContract.width.token] = .number(600)
        initial.properties[WindowContract.height.token] = .number(400)
        host.applyForTesting(windowTree(initial))
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)

        var changed = HostPatch(id: .named("window"), type: .window)
        changed.properties[WindowContract.width.token] = .number(800)
        changed.describedMotions[WindowContract.width.token] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(windowChange(changed))
        let synchronizations = host.windowSynchronizationCountForTesting

        now = 100
        host.advanceAnimationsForTesting()

        XCTAssertEqual(window.contentRect(forFrameRect: window.frame).size.width, 700, accuracy: 0.001)
        XCTAssertEqual(host.windowSynchronizationCountForTesting, synchronizations, "the windows stood")
    }

    @MainActor
    func testAWindowPositionAxisMovesIndependentlyFromTheLiveFrame() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        host.applyForTesting(windowTree(testWindow()))
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setFrameOrigin(NSPoint(x: 100, y: 200))
        let standingTop = window.frame.maxY

        var changed = HostPatch(id: .named("window"), type: .window)
        changed.properties[.x] = .number(300)
        changed.describedMotions[.x] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(windowChange(changed))
        XCTAssertEqual(window.frame.minX, 100, accuracy: 0.001)
        XCTAssertEqual(window.frame.maxY, standingTop, accuracy: 0.001)

        now = 100
        host.advanceAnimationsForTesting()
        XCTAssertEqual(window.frame.minX, 200, accuracy: 0.001)
        XCTAssertEqual(window.frame.maxY, standingTop, accuracy: 0.001)
    }

    @MainActor
    func testAStructuredShapeTransformIsPresentedAtEachMotionFrame() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        func transform(x: Double, y: Double) -> MemberValue {
            .values([
                .number(1), .number(0), .number(0),
                .number(1), .number(x), .number(y),
            ])
        }

        var initial = HostPatch(id: .named("line"), type: .line)
        initial.properties[.from] = .numbers([1, 2])
        initial.properties[.to] = .numbers([21, 12])
        initial.properties[.contentMode] = .enumeration(ContentMode.center.rawValue)
        host.applyForTesting(initial)

        var changed = HostPatch(id: .named("line"), type: .line)
        changed.properties[.geometryTransform] = transform(x: 10, y: 20)
        changed.describedMotions[.geometryTransform] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        host.applyForTesting(changed)

        let shape = try XCTUnwrap(
            host.viewForTesting(id: .named("line")) as? AppKitShapeView)
        var path = shape.pathForTesting(in: NSRect(x: 0, y: 0, width: 22, height: 14))
        XCTAssertEqual(path.bounds.origin, NSPoint(x: 1, y: 2))

        now = 100
        host.advanceAnimationsForTesting()
        path = shape.pathForTesting(in: NSRect(x: 0, y: 0, width: 22, height: 14))
        XCTAssertEqual(path.bounds.origin, NSPoint(x: 6, y: 12))

        now = 200
        host.advanceAnimationsForTesting()
        path = shape.pathForTesting(in: NSRect(x: 0, y: 0, width: 22, height: 14))
        XCTAssertEqual(path.bounds.origin, NSPoint(x: 11, y: 22))
        XCTAssertFalse(host.describedMotionActiveForTesting)
    }

    @MainActor
    func testNewLineGeometryAndStrokeStartAtTheirShapeDefaults() throws {
        var now = 0.0
        let host = testRuntime(
            resourceDirectory: nil,
            presentsWindows: false,
            clock: { now },
            reducesMotion: { false })
        defer { host.finish() }

        var initial = HostPatch(id: .named("line"), type: .line)
        initial.properties[.contentMode] = .enumeration(ContentMode.center.rawValue)
        initial.properties[ShapeContract.stroke.token] = Brush.solidColor(Color(hex: 0x000000)).memberValue
        initial.properties[.dash] = .numbers([1, 1])
        host.applyForTesting(initial)

        var changed = HostPatch(id: .named("line"), type: .line)
        changed.properties[.to] = .numbers([20, 10])
        changed.properties[ShapeContract.lineWidth.token] = .number(3)
        changed.properties[.dashPhase] = .number(3)
        changed.properties[.miterLimit] = .number(4)
        for property in [
            PropertyKey.to, ShapeContract.lineWidth.token, .dashPhase, .miterLimit,
        ] {
            changed.describedMotions[property] = HostDescribedMotion(law: .eased(.milliseconds(200), curve: .linear))
        }
        host.applyForTesting(changed)

        let line = try XCTUnwrap(
            host.viewForTesting(id: .named("line")) as? AppKitShapeView)
        var path = line.pathForTesting(in: NSRect(x: 0, y: 0, width: 10, height: 5))
        XCTAssertEqual(path.bounds, NSRect(x: 5, y: 2.5, width: 0, height: 0), "a point, in the room's middle")
        XCTAssertEqual(path.lineWidth, 1, accuracy: 0.000_001)
        XCTAssertEqual(path.miterLimit, 10, accuracy: 0.000_001)
        XCTAssertEqual(line.dashPhaseForTesting, 0, accuracy: 0.000_001)

        now = 100
        host.advanceAnimationsForTesting()
        path = line.pathForTesting(in: NSRect(x: 0, y: 0, width: 10, height: 5))
        XCTAssertEqual(path.bounds, NSRect(x: 0, y: 0, width: 10, height: 5))
        XCTAssertEqual(path.lineWidth, 2, accuracy: 0.000_001)
        XCTAssertEqual(path.miterLimit, 7, accuracy: 0.000_001)
        XCTAssertEqual(line.dashPhaseForTesting, 3, accuracy: 0.000_001)
    }

    @MainActor
    private func testWindow() -> HostPatch {
        var page = HostPatch(id: .named("page"), type: .page)
        page.children = .arranged([])
        var window = HostPatch(id: .named("window"), type: .window)
        window.children = .arranged([page])
        return window
    }

    @MainActor
    private func windowTree(_ window: HostPatch) -> HostPatch {
        var scene = HostPatch(id: .named("scene"), type: .scene)
        scene.children = .arranged([window])
        var application = HostPatch(id: .named("application"), type: .application)
        application.children = .arranged([scene])
        return application
    }

    @MainActor
    private func windowChange(_ window: HostPatch) -> HostPatch {
        var scene = HostPatch(id: .named("scene"), type: .scene)
        scene.children = .changed([window])
        var application = HostPatch(id: .named("application"), type: .application)
        application.children = .changed([scene])
        return application
    }
}

#endif
