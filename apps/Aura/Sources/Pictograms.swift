// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

enum Mark {
    case logo, location, clock, calendar, refresh, wind, humidity, pressure, left, right, drop, close, sunrise, sunset
    var outline: PathGeometry {
        switch self {
        case .location:
            PathGeometry(from: Point(x: 20, y: 10)) { path in
                path.cubic(to: Point(x: 12, y: 22), control1: Point(x: 20, y: 15.2), control2: Point(x: 12, y: 22))
                path.cubic(to: Point(x: 4, y: 10), control1: Point(x: 12, y: 22), control2: Point(x: 4, y: 15.2))
                path.arc(to: Point(x: 20, y: 10), radii: Size(width: 8, height: 8), size: .large, sweep: .clockwise)
                path.close()
                path.move(to: Point(x: 14.8, y: 10))
                path.arc(
                    to: Point(x: 9.2, y: 10), radii: Size(width: 2.8, height: 2.8), size: .large, sweep: .clockwise)
                path.arc(
                    to: Point(x: 14.8, y: 10), radii: Size(width: 2.8, height: 2.8), size: .large, sweep: .clockwise)
            }
        case .clock:
            PathGeometry(from: Point(x: 12, y: 7)) { path in
                path.line(to: Point(x: 12, y: 12))
                path.line(to: Point(x: 16, y: 14))
                path.move(to: Point(x: 21.5, y: 12))
                path.arc(
                    to: Point(x: 2.5, y: 12), radii: Size(width: 9.5, height: 9.5), size: .large, sweep: .clockwise)
                path.arc(
                    to: Point(x: 21.5, y: 12), radii: Size(width: 9.5, height: 9.5), size: .large, sweep: .clockwise)
            }
        case .calendar:
            PathGeometry(from: Point(x: 5, y: 5)) { path in
                path.line(to: Point(x: 19, y: 5))
                path.quadratic(to: Point(x: 21, y: 7), control: Point(x: 21, y: 5))
                path.line(to: Point(x: 21, y: 19))
                path.quadratic(to: Point(x: 19, y: 21), control: Point(x: 21, y: 21))
                path.line(to: Point(x: 5, y: 21))
                path.quadratic(to: Point(x: 3, y: 19), control: Point(x: 3, y: 21))
                path.line(to: Point(x: 3, y: 7))
                path.quadratic(to: Point(x: 5, y: 5), control: Point(x: 3, y: 5))
                path.close()
                path.move(to: Point(x: 7, y: 3))
                path.line(to: Point(x: 7, y: 7))
                path.move(to: Point(x: 17, y: 3))
                path.line(to: Point(x: 17, y: 7))
                path.move(to: Point(x: 3, y: 10))
                path.line(to: Point(x: 21, y: 10))
                path.move(to: Point(x: 7, y: 14))
                path.line(to: Point(x: 9, y: 14))
                path.move(to: Point(x: 11, y: 14))
                path.line(to: Point(x: 13, y: 14))
                path.move(to: Point(x: 15, y: 14))
                path.line(to: Point(x: 17, y: 14))
                path.move(to: Point(x: 7, y: 17))
                path.line(to: Point(x: 9, y: 17))
                path.move(to: Point(x: 11, y: 17))
                path.line(to: Point(x: 13, y: 17))
            }
        case .refresh:
            PathGeometry(from: Point(x: 3, y: 11)) { path in
                path.arc(to: Point(x: 18, y: 6), radii: Size(width: 9, height: 9), size: .small, sweep: .clockwise)
                path.line(to: Point(x: 20, y: 8))
                path.move(to: Point(x: 20, y: 3))
                path.line(to: Point(x: 20, y: 8))
                path.line(to: Point(x: 15, y: 8))
                path.move(to: Point(x: 21, y: 13))
                path.arc(to: Point(x: 6, y: 18), radii: Size(width: 9, height: 9), size: .small, sweep: .clockwise)
                path.line(to: Point(x: 4, y: 16))
                path.move(to: Point(x: 4, y: 21))
                path.line(to: Point(x: 4, y: 16))
                path.line(to: Point(x: 9, y: 16))
            }
        case .wind:
            PathGeometry(from: Point(x: 2, y: 8)) { path in
                path.line(to: Point(x: 11, y: 8))
                path.arc(
                    to: Point(x: 8, y: 5), radii: Size(width: 3, height: 3), size: .large, sweep: .counterclockwise)
                path.move(to: Point(x: 1, y: 12))
                path.line(to: Point(x: 18.5, y: 12))
                path.arc(
                    to: Point(x: 15, y: 8.5), radii: Size(width: 3.5, height: 3.5), size: .large,
                    sweep: .counterclockwise)
                path.move(to: Point(x: 4, y: 16))
                path.line(to: Point(x: 12.5, y: 16))
                path.arc(to: Point(x: 9.5, y: 19), radii: Size(width: 3, height: 3), size: .large, sweep: .clockwise)
            }
        case .humidity, .drop:
            PathGeometry(from: Point(x: 19.2, y: 14)) { path in
                path.arc(
                    to: Point(x: 4.8, y: 14), radii: Size(width: 7.2, height: 7.2), size: .large, sweep: .clockwise)
                path.cubic(to: Point(x: 12, y: 2), control1: Point(x: 4.8, y: 9.8), control2: Point(x: 12, y: 2))
                path.cubic(to: Point(x: 19.2, y: 14), control1: Point(x: 12, y: 2), control2: Point(x: 19.2, y: 9.8))
                path.close()
                path.move(to: Point(x: 8.2, y: 14.4))
                path.arc(
                    to: Point(x: 11.2, y: 18), radii: Size(width: 4, height: 4), size: .small, sweep: .counterclockwise)
            }
        case .pressure:
            PathGeometry(from: Point(x: 3.3, y: 18)) { path in
                path.arc(to: Point(x: 20.7, y: 18), radii: Size(width: 10, height: 10), size: .large, sweep: .clockwise)
                path.line(to: Point(x: 3.3, y: 18))
                path.close()
                path.move(to: Point(x: 12, y: 14))
                path.line(to: Point(x: 16.3, y: 8.4))
                path.move(to: Point(x: 5, y: 12))
                path.line(to: Point(x: 7, y: 12))
                path.move(to: Point(x: 12, y: 5))
                path.line(to: Point(x: 12, y: 7))
                path.move(to: Point(x: 7, y: 8))
                path.line(to: Point(x: 8, y: 9))
                path.move(to: Point(x: 17, y: 12))
                path.line(to: Point(x: 19, y: 12))
            }
        case .left:
            PathGeometry(from: Point(x: 15, y: 5)) { path in
                path.line(to: Point(x: 8, y: 12))
                path.line(to: Point(x: 15, y: 19))
            }
        case .right:
            PathGeometry(from: Point(x: 9, y: 5)) { path in
                path.line(to: Point(x: 16, y: 12))
                path.line(to: Point(x: 9, y: 19))
            }
        case .close:
            PathGeometry(from: Point(x: 5, y: 5)) { path in
                path.line(to: Point(x: 19, y: 19))
                path.move(to: Point(x: 5, y: 19))
                path.line(to: Point(x: 19, y: 5))
            }
        case .logo:
            PathGeometry(from: Point(x: 7, y: 20)) { path in
                path.cubic(to: Point(x: 6, y: 11), control1: Point(x: 1, y: 20), control2: Point(x: 1, y: 11))
                path.cubic(to: Point(x: 17, y: 11), control1: Point(x: 7, y: 6), control2: Point(x: 15, y: 5))
                path.cubic(to: Point(x: 18, y: 20), control1: Point(x: 23, y: 10), control2: Point(x: 24, y: 20))
                path.close()
            }
        case .sunrise:
            PathGeometry(from: Point(x: 2, y: 17)) { path in
                path.line(to: Point(x: 22, y: 17))
                path.move(to: Point(x: 6, y: 20))
                path.line(to: Point(x: 18, y: 20))
                path.move(to: Point(x: 6, y: 17))
                path.arc(to: Point(x: 18, y: 17), radii: Size(width: 6, height: 6), size: .large, sweep: .clockwise)
                path.move(to: Point(x: 12, y: 8))
                path.line(to: Point(x: 12, y: 2))
                path.move(to: Point(x: 9, y: 5))
                path.line(to: Point(x: 12, y: 2))
                path.line(to: Point(x: 15, y: 5))
                path.move(to: Point(x: 4, y: 9))
                path.line(to: Point(x: 6, y: 11))
                path.move(to: Point(x: 20, y: 9))
                path.line(to: Point(x: 18, y: 11))
            }
        case .sunset:
            PathGeometry(from: Point(x: 2, y: 17)) { path in
                path.line(to: Point(x: 22, y: 17))
                path.move(to: Point(x: 6, y: 20))
                path.line(to: Point(x: 18, y: 20))
                path.move(to: Point(x: 6, y: 17))
                path.arc(to: Point(x: 18, y: 17), radii: Size(width: 6, height: 6), size: .large, sweep: .clockwise)
                path.move(to: Point(x: 12, y: 8))
                path.line(to: Point(x: 12, y: 2))
                path.move(to: Point(x: 9, y: 5))
                path.line(to: Point(x: 12, y: 8))
                path.line(to: Point(x: 15, y: 5))
                path.move(to: Point(x: 4, y: 9))
                path.line(to: Point(x: 6, y: 11))
                path.move(to: Point(x: 20, y: 9))
                path.line(to: Point(x: 18, y: 11))
            }
        }
    }
}

struct Glyph: View {
    let mark: Mark
    let size: Double
    let color: Color
    init(_ mark: Mark, _ size: Double = 20, _ color: Color = Ink.lilac) {
        self.mark = mark
        self.size = size
        self.color = color
    }
    var body: some View {
        Canvas {
            let outline = mark.outline
            Draw.scale(size / 24)
            if mark == .logo {
                Draw.fillColor(Ink.lilac)
                Draw.fillEllipse(x: 10, y: 1.6, width: 11, height: 11)
                Draw.fillColor(Ink.page)
                Draw.fillPath(outline)
            }
            if mark == .drop {
                Draw.fillColor(color)
                Draw.fillPath(outline)
            } else {
                Draw.strokeColor(color)
                Draw.lineWidth(mark == .logo ? 1.65 : 1.95)
                Draw.strokePath(outline)
            }
        }
        .width(size).height(size)
    }
}

struct WeatherIcon: View {
    let kind: SkyKind
    let size: Double
    init(_ kind: SkyKind, _ size: Double = 29) {
        self.kind = kind
        self.size = size
    }
    var body: some View {
        Canvas {
            Draw.scale(size / 48)
            if kind == .sun || kind == .moon || kind == .partlySunny || kind == .partlyCloudy {
                Draw.saveGraphics()
                if kind == .partlyCloudy || kind == .partlySunny {
                    Draw.translate(15, -1)
                    Draw.scale(0.71)
                }
                Draw.fillColor(Ink.glow)
                if kind == .sun || kind == .partlySunny {
                    Draw.fillEllipse(x: 12, y: 12, width: 24, height: 24)
                    Draw.strokeColor(Ink.glow)
                    Draw.lineWidth(3.2)
                    Draw.strokePath(Self.sunRays)
                } else {
                    Draw.fillPath(Self.moonAndStar)
                }
                Draw.restoreGraphics()
            }
            if kind != .sun && kind != .moon {
                Draw.saveGraphics()
                if kind == .partlyCloudy || kind == .partlySunny {
                    Draw.translate(-1, 8)
                    Draw.scale(0.85)
                } else if kind != .cloud {
                    Draw.translate(0, -5)
                }
                Draw.fillColor(Color(hex: 0xe2edff))
                Draw.fillPath(Self.cloud)
                Draw.fillColor(Color(hex: 0xc3d4f5))
                Draw.fillPath(Self.cloudShadow)
                Draw.restoreGraphics()
            }
            Draw.lineWidth(3)
            Draw.strokeColor(Ink.blue)
            if kind == .rain { Draw.strokePath(Self.rain) }
            if kind == .fog { Draw.strokePath(Self.fog) }
            if kind == .snow { Draw.strokePath(Self.snow) }
            if kind == .thunder {
                Draw.fillColor(Ink.glow)
                Draw.fillPath(Self.lightning)
            }
        }.width(size).height(size)
    }
}

extension WeatherIcon {
    private static let sunRays = PathGeometry(from: Point(x: 24, y: 2)) { path in
        path.line(to: Point(x: 24, y: 8))
        path.move(to: Point(x: 24, y: 40))
        path.line(to: Point(x: 24, y: 46))
        path.move(to: Point(x: 2, y: 24))
        path.line(to: Point(x: 8, y: 24))
        path.move(to: Point(x: 40, y: 24))
        path.line(to: Point(x: 46, y: 24))
        path.move(to: Point(x: 8, y: 8))
        path.line(to: Point(x: 12, y: 12))
        path.move(to: Point(x: 36, y: 36))
        path.line(to: Point(x: 40, y: 40))
        path.move(to: Point(x: 8, y: 40))
        path.line(to: Point(x: 12, y: 36))
        path.move(to: Point(x: 36, y: 12))
        path.line(to: Point(x: 40, y: 8))
    }

    private static let moonAndStar = PathGeometry(from: Point(x: 25, y: 4)) { path in
        path.arc(to: Point(x: 42, y: 27), radii: Size(width: 17, height: 17), size: .large, sweep: .counterclockwise)
        path.arc(to: Point(x: 25, y: 4), radii: Size(width: 16.7, height: 16.7), size: .small, sweep: .clockwise)
        path.close()
        path.move(to: Point(x: 34, y: 6))
        path.line(to: Point(x: 36, y: 11))
        path.line(to: Point(x: 41, y: 13))
        path.line(to: Point(x: 36, y: 15))
        path.line(to: Point(x: 34, y: 20))
        path.line(to: Point(x: 32, y: 15))
        path.line(to: Point(x: 27, y: 13))
        path.line(to: Point(x: 32, y: 11))
        path.close()
    }

    private static let cloud = PathGeometry(from: Point(x: 12, y: 37)) { path in
        path.arc(to: Point(x: 13, y: 19), radii: Size(width: 9, height: 9), size: .large, sweep: .clockwise)
        path.arc(to: Point(x: 37, y: 21), radii: Size(width: 12.3, height: 12.3), size: .small, sweep: .clockwise)
        path.arc(to: Point(x: 36, y: 37), radii: Size(width: 8, height: 8), size: .small, sweep: .clockwise)
        path.close()
    }

    private static let cloudShadow = PathGeometry(from: Point(x: 22, y: 37)) { path in
        path.cubic(to: Point(x: 36, y: 21), control1: Point(x: 17, y: 23), control2: Point(x: 29, y: 18))
        path.arc(to: Point(x: 36, y: 37), radii: Size(width: 8, height: 8), size: .small, sweep: .clockwise)
        path.close()
    }

    private static let rain = PathGeometry(from: Point(x: 15, y: 35)) { path in
        path.line(to: Point(x: 13, y: 41))
        path.move(to: Point(x: 25, y: 37))
        path.line(to: Point(x: 23, y: 44))
        path.move(to: Point(x: 35, y: 35))
        path.line(to: Point(x: 33, y: 41))
    }

    private static let fog = PathGeometry(from: Point(x: 8, y: 36)) { path in
        path.line(to: Point(x: 31, y: 36))
        path.move(to: Point(x: 17, y: 42))
        path.line(to: Point(x: 40, y: 42))
    }

    private static let snow = PathGeometry(from: Point(x: 14, y: 35)) { path in
        path.line(to: Point(x: 14, y: 45))
        path.move(to: Point(x: 10, y: 37))
        path.line(to: Point(x: 18, y: 43))
        path.move(to: Point(x: 10, y: 43))
        path.line(to: Point(x: 18, y: 37))
        path.move(to: Point(x: 32, y: 35))
        path.line(to: Point(x: 32, y: 45))
        path.move(to: Point(x: 28, y: 37))
        path.line(to: Point(x: 36, y: 43))
        path.move(to: Point(x: 28, y: 43))
        path.line(to: Point(x: 36, y: 37))
    }

    private static let lightning = PathGeometry(from: Point(x: 23, y: 23)) { path in
        path.line(to: Point(x: 33, y: 23))
        path.line(to: Point(x: 26, y: 33))
        path.line(to: Point(x: 31, y: 33))
        path.line(to: Point(x: 17, y: 47))
        path.line(to: Point(x: 20, y: 36))
        path.line(to: Point(x: 15, y: 36))
        path.close()
    }
}
