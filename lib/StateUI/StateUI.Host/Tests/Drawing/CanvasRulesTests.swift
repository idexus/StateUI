// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A canvas's drawing as every host drawing in Swift replays it: its instructions read from their records, the
/// settings they set, and its arcs as curves.
@MainActor
final class CanvasRulesTests: XCTestCase {
    /// Each instruction reads as what `Draw` wrote; a record that does not read whole is left out.
    func testAnInstructionReadsAsDrawWroteIt() throws {
        let broken = try XCTUnwrap(DrawCommand(memberValue: .values([.enumeration(6), .number(1)])))
        let drawing = [
            Draw.fillColor(.red), Draw.lineWidth(3),
            Draw.fillRoundedRectangle(x: 1, y: 2, width: 30, height: 40, cornerRadius: 5),
            Draw.text("Go", x: 0, y: 0, width: 90, height: 30, horizontalAlignment: .center),
            Draw.strokeArc(x: 0, y: 0, width: 10, height: 10, startAngle: 0, endAngle: 90, clockwise: true, closed: false),
            broken, Draw.saveGraphics(), Draw.rotate(45), Draw.restoreGraphics(),
        ]

        XCTAssertEqual(CanvasInstruction.instructions(drawing), [
            .fillColor(Color.red.memberValue), .lineWidth(3),
            .fillRoundedRectangle(Rect(x: 1, y: 2, width: 30, height: 40), radius: 5),
            .text("Go", in: Rect(x: 0, y: 0, width: 90, height: 30), horizontal: .center, vertical: .top),
            .strokeArc(Rect(x: 0, y: 0, width: 10, height: 10), start: 0, end: 90, clockwise: true, closed: false),
            .saveGraphics, .rotate(degrees: 45), .restoreGraphics,
        ])
    }

    /// A setting holds until the next of its kind; a saved state is put back whole.
    func testASettingHoldsTillChangedAndASavedStateComesBack() {
        var settings = CanvasSettings()
        XCTAssertTrue(settings.take(.fillColor(Color.red.memberValue)))
        XCTAssertTrue(settings.take(.lineWidth(-2)))
        XCTAssertEqual(settings.lineWidth, 0, "never below nothing")
        XCTAssertTrue(settings.take(.saveGraphics))
        XCTAssertTrue(settings.take(.opacity(2)))
        XCTAssertTrue(settings.take(.fillColor(Color.blue.memberValue)))
        XCTAssertEqual(settings.alpha, 1, "never past whole")
        XCTAssertTrue(settings.take(.restoreGraphics))
        XCTAssertEqual(settings.fill, Color.red.memberValue)
        XCTAssertEqual(settings.savedDepth, 0)
        XCTAssertFalse(settings.take(.strokeEllipse(Rect(x: 0, y: 0, width: 1, height: 1))), "a drawing is no setting")
    }

    /// An arc begins and ends where its angles say, clockwise down from the right; a whole turn draws the ellipse
    /// whole; a wedge runs from the middle and closes.
    func testAnArcRunsBetweenItsAnglesAsCurves() throws {
        let room = Rect(x: 0, y: 0, width: 100, height: 100)
        let quarter = CanvasArithmetic.arc(in: room, start: 0, end: 90, clockwise: true, closed: false, wedge: false)
        XCTAssertEqual(quarter.first, .move(Point(x: 100, y: 50)))
        guard case .cubic(_, _, let end)? = quarter.last else { return XCTFail("a quarter is a curve") }
        XCTAssertEqual(end.x, 50, accuracy: 1e-9)
        XCTAssertEqual(end.y, 100, accuracy: 1e-9)

        let whole = CanvasArithmetic.arc(in: room, start: 0, end: 360, clockwise: true, closed: false, wedge: false)
        guard case .cubic(_, _, let back)? = whole.last else { return XCTFail("a whole turn is curves") }
        XCTAssertEqual(back.x, 100, accuracy: 1e-9, "back where it began")
        XCTAssertGreaterThan(whole.count, 2, "drawn, not a point")

        let wedge = CanvasArithmetic.arc(in: room, start: 0, end: 90, clockwise: true, closed: false, wedge: true)
        XCTAssertEqual(Array(wedge.prefix(2)), [.move(Point(x: 50, y: 50)), .line(Point(x: 100, y: 50))])
        XCTAssertEqual(wedge.last, .close)
    }

    /// An arc of any finite angle is drawn at once: a turn of any size past the whole is the ellipse whole, back
    /// where it began, either way round; an angle that is no number draws nothing.
    func testAnArcOfAnyAngleIsDrawnAtOnce() throws {
        let room = Rect(x: 0, y: 0, width: 100, height: 60)
        for (start, end, clockwise) in [(1e20, 0.0, true), (0.0, -1e20, false), (720.0, 0.0, false), (-1e300, 1e300, true)] {
            let curve = CanvasArithmetic.arc(in: room, start: start, end: end, clockwise: clockwise, closed: false, wedge: false)
            XCTAssertGreaterThan(curve.count, 2, "\(start) to \(end)")
            guard case .move(let began)? = curve.first, case .cubic(_, _, let ended)? = curve.last else {
                return XCTFail("a whole turn is curves from a point: \(start) to \(end) ends in \(String(describing: curve.last))")
            }
            XCTAssertEqual(ended.x, began.x, accuracy: 1e-6, "\(start) to \(end)")
            XCTAssertEqual(ended.y, began.y, accuracy: 1e-6, "\(start) to \(end)")
        }
        XCTAssertEqual(CanvasArithmetic.arc(in: room, start: .infinity, end: 0, clockwise: true, closed: false, wedge: false), [])
        XCTAssertEqual(CanvasArithmetic.arc(in: room, start: 0, end: .nan, clockwise: false, closed: true, wedge: true), [])
    }

    /// A replay takes each setting in, saves and puts back in turn - a put back with none saved doing nothing - and
    /// draws everything else with the settings as they stand.
    func testAReplayDrawsWithTheSettingsAsTheyStand() {
        var told: [String] = []
        CanvasSettings.replay(
            [.lineWidth(3), .saveGraphics, .lineWidth(5), .strokeLine(from: Point(x: 0, y: 0), to: Point(x: 1, y: 1)),
             .restoreGraphics, .restoreGraphics, .strokeEllipse(Rect(x: 0, y: 0, width: 4, height: 4))],
            save: { told.append("save") }, restore: { told.append("restore") },
            draw: { instruction, settings in told.append("draw \(settings.lineWidth)") })
        XCTAssertEqual(told, ["save", "draw 5.0", "restore", "draw 3.0"])
    }

    /// A state saved and never put back is put back as the drawing ends: the platform's own state stands as it
    /// stood before the drawing, whatever it saved.
    func testAReplayPutsBackEveryStateLeftSaved() {
        var told: [String] = []
        CanvasSettings.replay(
            [.saveGraphics, .rotate(degrees: 45), .saveGraphics, .strokeEllipse(Rect(x: 0, y: 0, width: 4, height: 4))],
            save: { told.append("save") }, restore: { told.append("restore") },
            draw: { _, _ in told.append("draw") })
        XCTAssertEqual(told, ["save", "draw", "save", "draw", "restore", "restore"])
    }

    /// A rounded rectangle's corners are rounded no less than nothing and no more than half its shorter side, as
    /// they are read: every host draws the same corners, a capsule where the radius reaches past half.
    func testARoundedRectanglesRadiusIsKeptWithinItsSides() {
        let drawing = [
            Draw.fillRoundedRectangle(x: 0, y: 0, width: 100, height: 20, cornerRadius: 40),
            Draw.strokeRoundedRectangle(x: 0, y: 0, width: 30, height: 60, cornerRadius: -4),
            Draw.fillRoundedRectangle(x: 50, y: 50, width: -40, height: 10, cornerRadius: 8),
        ]

        XCTAssertEqual(CanvasInstruction.instructions(drawing), [
            .fillRoundedRectangle(Rect(x: 0, y: 0, width: 100, height: 20), radius: 10),
            .strokeRoundedRectangle(Rect(x: 0, y: 0, width: 30, height: 60), radius: 0),
            .fillRoundedRectangle(Rect(x: 50, y: 50, width: -40, height: 10), radius: 5),
        ])
    }

    /// A canvas's words stand in its own coordinates - a box's start is its left and its end its right, whichever way
    /// the page reads - and down it at its top, its middle or its bottom; a toolkit writing them from a point anchors
    /// them at the edge they stand at.
    func testACanvassWordsStandInTheirBoxByTheCanvassOwnCoordinates() {
        XCTAssertEqual(CanvasArithmetic.wordsSide(.start), .left)
        XCTAssertEqual(CanvasArithmetic.wordsSide(.center), .center)
        XCTAssertEqual(CanvasArithmetic.wordsSide(.end), .right)

        let box = Rect(x: 10, y: 20, width: 100, height: 60)
        XCTAssertEqual(CanvasArithmetic.wordsTop(height: 20, in: box, down: .top), 20)
        XCTAssertEqual(CanvasArithmetic.wordsTop(height: 20, in: box, down: .center), 40)
        XCTAssertEqual(CanvasArithmetic.wordsTop(height: 20, in: box, down: .bottom), 60)
        XCTAssertEqual(CanvasArithmetic.wordsTop(height: 90, in: box, down: .bottom), -10, "taller than its box")

        XCTAssertEqual(CanvasArithmetic.wordsAnchor(.left, in: box), 10)
        XCTAssertEqual(CanvasArithmetic.wordsAnchor(.center, in: box), 60)
        XCTAssertEqual(CanvasArithmetic.wordsAnchor(.right, in: box), 110)
    }
}
