// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

/// Small cover art, drawn locally on the same 90-unit square for each pack.
struct ArkFilePackIllustration: View {
    let pack: ArkFileStarterPack

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 90, y: size.height / 90)
            let ink = Color.arkHorizon
            let paper = Color(red: 1, green: 0.93, blue: 0.75)
            let orange = Color(red: 0.85, green: 0.40, blue: 0.16)
            let sage = Color(red: 0.53, green: 0.68, blue: 0.58)

            func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat = 0) -> Path {
                Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius)
            }
            func polygon(_ points: (CGFloat, CGFloat)...) -> Path {
                Path { path in
                    path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
                    path.closeSubpath()
                }
            }
            func draw(_ path: Path, _ fill: Color? = nil, lineWidth: CGFloat = 3) {
                if let fill { context.fill(path, with: .color(fill)) }
                context.stroke(path, with: .color(ink),
                               style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            }

            context.fill(box(0, 0, 90, 90, 16), with: .color(Color(red: 0.06, green: 0.23, blue: 0.23)))
            context.fill(Path(ellipseIn: CGRect(x: 14, y: 10, width: 62, height: 62)), with: .color(.arkSunset))
            context.fill(box(15, 34, 60, 3), with: .color(paper))
            for (y, height) in [(41, 2), (46, 4), (53, 3)] {
                context.fill(box(0, CGFloat(y), 90, CGFloat(height)), with: .color(orange))
            }
            context.fill(box(0, 58, 90, 9), with: .color(Color(red: 0.19, green: 0.39, blue: 0.35)))

            switch pack {
            case .emergency:
                draw(box(33, 21, 24, 15, 4), paper)
                draw(box(39, 27, 12, 7), .arkSunset)
                draw(box(14, 33, 62, 39, 7), orange)
                draw(box(14, 31, 62, 35, 7), paper)
                draw(Path { path in
                    for x in [23.0, 67.0] {
                        path.move(to: CGPoint(x: x, y: 33))
                        path.addLine(to: CGPoint(x: x, y: 64))
                    }
                })
                context.fill(box(41, 37, 8, 23), with: .color(orange))
                context.fill(box(34, 44, 22, 8), with: .color(orange))
            case .power:
                draw(box(34, 13, 22, 21, 10))
                draw(box(26, 29, 38, 38, 10), paper)
                draw(box(23, 25, 44, 9, 4), sage)
                draw(box(22, 63, 46, 9, 4), sage)
                draw(polygon((48, 37), (35, 51), (43, 51), (41, 60), (55, 45), (47, 45)),
                     orange, lineWidth: 2)
            case .water:
                draw(Path { path in
                    path.move(to: CGPoint(x: 45, y: 14))
                    path.addCurve(to: CGPoint(x: 69, y: 50), control1: CGPoint(x: 49, y: 23), control2: CGPoint(x: 69, y: 37))
                    path.addCurve(to: CGPoint(x: 21, y: 50), control1: CGPoint(x: 69, y: 81), control2: CGPoint(x: 21, y: 81))
                    path.addCurve(to: CGPoint(x: 45, y: 14), control1: CGPoint(x: 21, y: 37), control2: CGPoint(x: 41, y: 23))
                }, paper)
                draw(Path { path in
                    path.move(to: CGPoint(x: 27, y: 50))
                    path.addQuadCurve(to: CGPoint(x: 45, y: 46), control: CGPoint(x: 35, y: 52))
                    path.addQuadCurve(to: CGPoint(x: 63, y: 47), control: CGPoint(x: 55, y: 41))
                    path.addCurve(to: CGPoint(x: 27, y: 50), control1: CGPoint(x: 64, y: 72), control2: CGPoint(x: 28, y: 73))
                }, sage, lineWidth: 2)
            case .wilderness:
                draw(polygon((10, 70), (33, 26), (55, 26), (80, 70)), sage)
                draw(polygon((10, 70), (33, 26), (56, 70)), paper)
                draw(polygon((24, 70), (33, 48), (42, 70)), ink)
                draw(Path { path in
                    path.move(to: CGPoint(x: 28, y: 17))
                    path.addLine(to: CGPoint(x: 33, y: 26))
                    path.addLine(to: CGPoint(x: 38, y: 17))
                })
            case .home:
                draw(box(21, 38, 48, 33, 2), paper)
                draw(box(55, 20, 9, 19), sage)
                draw(polygon((10, 42), (45, 15), (80, 42), (69, 46), (45, 28), (21, 46)), orange)
                draw(box(30, 48, 13, 23, 1), sage)
                draw(box(50, 48, 11, 11, 1), .arkSunset)
            case .food:
                draw(box(23, 29, 44, 44, 9), paper)
                draw(box(30, 22, 30, 10), paper)
                draw(box(26, 16, 38, 10, 3), sage)
                draw(Path { path in
                    for x in [33.0, 41.0, 49.0, 57.0] {
                        path.move(to: CGPoint(x: x, y: 18))
                        path.addLine(to: CGPoint(x: x, y: 24))
                    }
                    path.move(to: CGPoint(x: 25, y: 39))
                    path.addLine(to: CGPoint(x: 65, y: 39))
                })
                draw(Path { path in
                    path.move(to: CGPoint(x: 45, y: 49))
                    path.addQuadCurve(to: CGPoint(x: 33, y: 57), control: CGPoint(x: 30, y: 44))
                    path.addQuadCurve(to: CGPoint(x: 45, y: 64), control: CGPoint(x: 38, y: 70))
                    path.addQuadCurve(to: CGPoint(x: 57, y: 57), control: CGPoint(x: 54, y: 70))
                    path.addQuadCurve(to: CGPoint(x: 45, y: 49), control: CGPoint(x: 60, y: 45))
                }, orange)
                draw(Path { path in
                    path.move(to: CGPoint(x: 45, y: 50))
                    path.addQuadCurve(to: CGPoint(x: 35, y: 42), control: CGPoint(x: 43, y: 42))
                    path.addQuadCurve(to: CGPoint(x: 45, y: 50), control: CGPoint(x: 37, y: 49))
                    path.addLine(to: CGPoint(x: 52, y: 42))
                }, sage)
            case .pregnancy:
                draw(Path { path in
                    path.move(to: CGPoint(x: 24, y: 46))
                    path.addCurve(to: CGPoint(x: 65, y: 29), control1: CGPoint(x: 16, y: 10), control2: CGPoint(x: 56, y: 6))
                    path.addQuadCurve(to: CGPoint(x: 55, y: 69), control: CGPoint(x: 73, y: 46))
                    path.addQuadCurve(to: CGPoint(x: 41, y: 72), control: CGPoint(x: 48, y: 77))
                    path.addQuadCurve(to: CGPoint(x: 24, y: 46), control: CGPoint(x: 32, y: 66))
                }, paper)
                draw(Path(ellipseIn: CGRect(x: 32, y: 21, width: 26, height: 26)), .arkSunset)
                draw(Path { path in
                    for x in [37.0, 48.0] {
                        path.move(to: CGPoint(x: x, y: 34))
                        path.addQuadCurve(to: CGPoint(x: x + 5, y: 34), control: CGPoint(x: x + 2.5, y: 37))
                    }
                    path.move(to: CGPoint(x: 43, y: 40))
                    path.addQuadCurve(to: CGPoint(x: 47, y: 40), control: CGPoint(x: 45, y: 42))
                }, lineWidth: 2)
                draw(Path { path in
                    path.move(to: CGPoint(x: 23, y: 40))
                    path.addQuadCurve(to: CGPoint(x: 57, y: 58), control: CGPoint(x: 41, y: 41))
                    path.addLine(to: CGPoint(x: 49, y: 73))
                    path.addQuadCurve(to: CGPoint(x: 23, y: 40), control: CGPoint(x: 37, y: 78))
                }, sage)
                draw(Path { path in
                    path.move(to: CGPoint(x: 35, y: 64))
                    path.addQuadCurve(to: CGPoint(x: 68, y: 39), control: CGPoint(x: 39, y: 54))
                    path.addQuadCurve(to: CGPoint(x: 52, y: 71), control: CGPoint(x: 65, y: 60))
                    path.addQuadCurve(to: CGPoint(x: 35, y: 64), control: CGPoint(x: 42, y: 78))
                }, paper)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay(alignment: .bottom) {
            GeometryReader { proxy in
                ArkFileHorizonWaves()
                    .foregroundStyle(Color.arkSunset)
                    .frame(width: proxy.size.width * 0.58, height: proxy.size.height * 0.10)
                    .position(x: proxy.size.width / 2, y: proxy.size.height * 0.90)
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
