// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension UIKitRegistrations {
    /// The seven shapes: a rectangle, a capsule and an ellipse filling their room, and a line, a path, a polygon and a
    /// polyline drawn from their own geometry - each filled, outlined and placed as the shape tier says.
    static func shapes(_ registry: Registry<UIView>) {
        registry.add(RectangleContract.self, create: { _ in UIKitShapeView() }) { shape in
            shape.applies(ShapeMembers.corneredMembers, RectangleContract.cornerRadius) { view, values in
                paint(view, values)
                view.draw(.rectangle(
                    BoxArithmetic.clockwise(values[RectangleContract.cornerRadius]), transform: transform(values)))
            }
        }
        registry.add(EllipseContract.self, create: { _ in UIKitShapeView() }) { shape in
            shape.applies(ShapeMembers.filledMembers) { view, values in
                paint(view, values)
                view.draw(.ellipse(transform: transform(values)))
            }
        }
        registry.add(CapsuleContract.self, create: { _ in UIKitShapeView() }) { shape in
            shape.applies(ShapeMembers.filledMembers) { view, values in
                paint(view, values)
                view.draw(.rectangle(BoxArithmetic.clockwise(BoxArithmetic.capsule), transform: transform(values)))
            }
        }
        registry.add(LineContract.self, create: { _ in UIKitShapeView() }) { shape in
            shape.applies(ShapeMembers.members, LineContract.from, LineContract.to) { view, values in
                paint(view, values)
                let from = values[LineContract.from] ?? .zero, to = values[LineContract.to] ?? .zero
                view.draw(authored([.move(from), .line(to)], evenOdd: false, values))
            }
        }
        registry.add(PathContract.self, create: { _ in UIKitShapeView() }) { shape in
            shape.applies(ShapeMembers.corneredMembers, PathContract.data) { view, values in
                paint(view, values)
                view.draw(authored(HostPath(svg: values[PathContract.data] ?? "")?.arcsAsCubics ?? [], evenOdd: false, values))
            }
        }
        registry.add(PolygonContract.self, create: { _ in UIKitShapeView() }) { shape in
            shape.applies(
                ShapeMembers.corneredMembers, PointsShapeContract.points, PointsShapeContract.fillRule) { view, values in
                paint(view, values)
                view.draw(authored(
                    ShapeArithmetic.curves(through: values[PointsShapeContract.points] ?? [], closed: true),
                    evenOdd: (values[PointsShapeContract.fillRule] ?? .evenOdd) == .evenOdd, values))
            }
        }
        registry.add(PolylineContract.self, create: { _ in UIKitShapeView() }) { shape in
            shape.applies(
                ShapeMembers.corneredMembers, PointsShapeContract.points, PointsShapeContract.fillRule) { view, values in
                paint(view, values)
                view.draw(authored(
                    ShapeArithmetic.curves(through: values[PointsShapeContract.points] ?? [], closed: false),
                    evenOdd: (values[PointsShapeContract.fillRule] ?? .evenOdd) == .evenOdd, values))
            }
        }
    }

    /// A Canvas: its drawing; a finger on it is a view's, heard as every view hears one.
    static func canvas(_ registry: Registry<UIView>) {
        registry.add(CanvasContract.self, create: { _ in UIKitCanvasView() }, members: { canvas in
            canvas.property(CanvasContract.drawing) { view, drawing in view.apply(drawing) }
        })
    }




    private static func paint<Realized: ElementContract>(_ view: UIKitShapeView, _ values: ElementValues<Realized>) {
        view.paint(
            fill: HostMaterial(values[FilledShapeContract.fill]?.memberValue),
            stroke: UIKitBrush(values[ShapeContract.stroke]?.memberValue),
            outline: UIKitShapeView.Outline(
                width: values[ShapeContract.lineWidth] ?? 1,
                dashes: values[ShapeContract.dash] ?? [],
                dashOffset: values[ShapeContract.dashPhase] ?? 0,
                cap: values[ShapeContract.lineCap] ?? .flat,
                join: values[CorneredShapeContract.lineJoin] ?? .miter,
                miter: values[CorneredShapeContract.miterLimit] ?? 10))
    }

    /// A geometry of the shape's own, placed by its aspect and moved by its transform.
    private static func authored<Realized: ElementContract>(
        _ commands: [HostArclessCommand], evenOdd: Bool, _ values: ElementValues<Realized>
    ) -> UIKitShapeView.Geometry {
        .authored(commands, evenOdd: evenOdd, aspect: values[ContentModeElementContract.contentMode] ?? .fit, transform: transform(values))
    }

    /// The shape's own transform's six numbers, where it has one that is all numbers.
    private static func transform<Realized: ElementContract>(_ values: ElementValues<Realized>) -> [Double]? {
        let numbers = values[ShapeContract.geometryTransform]?.memberValue.values?.compactMap(\.number)
        return numbers.flatMap { $0.count == 6 && $0.allSatisfy(\.isFinite) ? $0 : nil }
    }
}
#endif
