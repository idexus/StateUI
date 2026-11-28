// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The shapes, each one WinUI Path in a figure: a rectangle - a capsule is one
// with round ends - and an ellipse filling their room, and a geometry of their
// own - a line, a path, a polygon, a polyline - placed in it where Swift says.
// Design: docs/design/platforms/winui/drawing.md#the-shapes

#include "Figure.h"

#include <algorithm>
#include <cmath>

#include <winrt/Microsoft.UI.Xaml.Media.h>
#include <winrt/Microsoft.UI.Xaml.Shapes.h>

using namespace stateui;
using winrt::Windows::Foundation::Point;
namespace media = winrt::Microsoft::UI::Xaml::Media;
namespace shapes = winrt::Microsoft::UI::Xaml::Shapes;

namespace {
    Point at(double x, double y) {
        return {static_cast<float>(x), static_cast<float>(y)};
    }

    /// The Path a shape's figure holds.
    shapes::Path path(StateUIObjectRef handle) {
        return figureShape(as<IInspectable>(handle)).as<shapes::Path>();
    }

    /// A rectangle from (x0, y0) to (x1, y1), its corners rounded clockwise from the top left.
    media::PathGeometry rounded(double x0, double y0, double x1, double y1, double const *radii) {
        auto limit = std::max(0.0, std::min(x1 - x0, y1 - y0) / 2);
        double r[4];
        for (int index = 0; index < 4; ++index) r[index] = std::clamp(std::isfinite(radii[index]) ? radii[index] : 0, 0.0, limit);

        media::PathFigure figure;
        figure.StartPoint(at(x0 + r[0], y0));
        figure.IsClosed(true);
        auto segments = figure.Segments();
        auto line = [&](double x, double y) {
            media::LineSegment segment;
            segment.Point(at(x, y));
            segments.Append(segment);
        };
        // A square corner adds no segment: one of no length leaves the joins on either side of it no direction.
        auto corner = [&](double radius, double x, double y) {
            if (radius <= 0) return;
            media::ArcSegment segment;
            segment.Point(at(x, y));
            segment.Size({static_cast<float>(radius), static_cast<float>(radius)});
            segment.SweepDirection(media::SweepDirection::Clockwise);
            segments.Append(segment);
        };
        line(x1 - r[1], y0);
        corner(r[1], x1, y0 + r[1]);
        line(x1, y1 - r[2]);
        corner(r[2], x1 - r[2], y1);
        line(x0 + r[3], y1);
        corner(r[3], x0, y1 - r[3]);
        // The figure closes back to its start; a square first corner is that closing's own.
        if (r[0] > 0) {
            line(x0, y0 + r[0]);
            corner(r[0], x0 + r[0], y0);
        }

        media::PathGeometry geometry;
        geometry.Figures().Append(figure);
        return geometry;
    }

    /// The geometry the flat commands draw: 0 move, 1 line, 2 cubic, 3 quadratic, 4 close.
    media::PathGeometry authored(double const *commands, int32_t count, bool evenOdd) {
        media::PathGeometry geometry;
        geometry.FillRule(evenOdd ? media::FillRule::EvenOdd : media::FillRule::Nonzero);
        media::PathFigure figure{nullptr};
        // A curve drawn with no figure open - the first, or one after a close - begins one where the last began.
        auto start = at(0, 0);
        for (int32_t index = 0; index < count;) {
            auto op = static_cast<StateUICurve>(static_cast<int32_t>(commands[index++]));
            auto need = op == StateUICurveMove || op == StateUICurveLine ? 2
                : op == StateUICurveCubic ? 6 : op == StateUICurveQuadratic ? 4 : 0;
            if (index + need > count) break;
            auto const *p = commands + index;
            index += need;
            if (op == StateUICurveClose) {
                if (figure) figure.IsClosed(true);
                figure = nullptr;
                continue;
            }
            if (op == StateUICurveMove || !figure) {
                if (op == StateUICurveMove) start = at(p[0], p[1]);
                figure = media::PathFigure();
                figure.StartPoint(start);
                figure.IsFilled(true);
                geometry.Figures().Append(figure);
                if (op == StateUICurveMove) continue;
            }
            switch (op) {
            case StateUICurveMove:
                break;
            case StateUICurveLine: {
                media::LineSegment segment;
                segment.Point(at(p[0], p[1]));
                figure.Segments().Append(segment);
                break;
            }
            case StateUICurveCubic: {
                media::BezierSegment segment;
                segment.Point1(at(p[0], p[1]));
                segment.Point2(at(p[2], p[3]));
                segment.Point3(at(p[4], p[5]));
                figure.Segments().Append(segment);
                break;
            }
            case StateUICurveQuadratic: {
                media::QuadraticBezierSegment segment;
                segment.Point1(at(p[0], p[1]));
                segment.Point2(at(p[2], p[3]));
                figure.Segments().Append(segment);
                break;
            }
            default:
                break;
            }
        }
        return geometry;
    }
}

extern "C" StateUIObjectRef stateui_winui_shape_make(int64_t view) {
    try {
        shapes::Path figure;
        figure.Stretch(media::Stretch::None);
        auto held = stateui::figure(view);
        held.Children().Append(figure);
        return detach(held);
    } catch (...) {
        report("making a shape");
        return nullptr;
    }
}

extern "C" void stateui_winui_shape_paint(
    StateUIObjectRef handle, StateUIBrush fill, StateUIBrush stroke, double width, double const *dashes,
    int32_t dashCount, double dashOffset, int32_t cap, int32_t join, double miter
) {
    try {
        auto path = ::path(handle);
        path.Fill(brush(fill));
        path.Stroke(brush(stroke));
        path.StrokeThickness(width);
        // Dashes and their offset are outline widths, in WinUI as in StateUI.
        media::DoubleCollection pattern;
        for (int32_t index = 0; index < dashCount; ++index) pattern.Append(dashes[index]);
        path.StrokeDashArray(pattern);
        path.StrokeDashOffset(dashOffset);
        auto ends = cap == 1 ? media::PenLineCap::Round : cap == 2 ? media::PenLineCap::Square : media::PenLineCap::Flat;
        path.StrokeStartLineCap(ends);
        path.StrokeEndLineCap(ends);
        path.StrokeDashCap(ends);
        path.StrokeLineJoin(join == 1 ? media::PenLineJoin::Bevel : join == 2 ? media::PenLineJoin::Round : media::PenLineJoin::Miter);
        // WinUI measures a miter from its corner's point against half the outline's width, which is StateUI's
        // ratio; past it WinUI cuts the miter short at the limit rather than beveling it.
        path.StrokeMiterLimit(miter);
    } catch (...) {
        report("painting a shape");
    }
}

extern "C" void stateui_winui_shape_bounds(double const *commands, int32_t count, double *bounds) {
    try {
        auto box = authored(commands, count, false).Bounds();
        bool known = std::isfinite(box.X) && std::isfinite(box.Y) && std::isfinite(box.Width)
            && std::isfinite(box.Height);
        double const read[] = {known ? box.X : 0, known ? box.Y : 0, known ? box.Width : 0, known ? box.Height : 0};
        std::copy(read, read + 4, bounds);
    } catch (...) {
        report("measuring a shape");
    }
}

extern "C" void stateui_winui_shape_draw(
    StateUIObjectRef handle, StateUIFigureKind figure, double const *radii, double const *commands, int32_t count, bool evenOdd,
    double const *placement, double width, double height, double inset
) {
    try {
        auto path = ::path(handle);
        media::Geometry geometry{nullptr};
        switch (figure) {
        case StateUIFigureKindRectangle:
            geometry = rounded(inset, inset, width - inset, height - inset, radii);
            break;
        case StateUIFigureKindEllipse: {
            media::EllipseGeometry ellipse;
            ellipse.Center(at(width / 2, height / 2));
            ellipse.RadiusX(std::max(0.0, width / 2 - inset));
            ellipse.RadiusY(std::max(0.0, height / 2 - inset));
            geometry = ellipse;
            break;
        }
        case StateUIFigureKindAuthored:
            geometry = authored(commands, count, evenOdd);
            break;
        }
        if (placement) {
            winrt::Microsoft::UI::Xaml::Media::Matrix place{
                placement[0], placement[1], placement[2], placement[3], placement[4], placement[5]};
            // WinUI draws nothing of a geometry whose transform is the identity: a geometry left in place takes none.
            bool identity = place.M11 == 1 && place.M12 == 0 && place.M21 == 0 && place.M22 == 1
                && place.OffsetX == 0 && place.OffsetY == 0;
            if (!identity) {
                media::MatrixTransform moved;
                moved.Matrix(place);
                geometry.Transform(moved);
            }
        }
        path.Data(geometry);
    } catch (...) {
        report("drawing a shape");
    }
}
