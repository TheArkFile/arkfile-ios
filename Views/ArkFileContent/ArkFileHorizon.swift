// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

/// A small echo of the three wave crests in the Home illustration.
struct ArkFileHorizonWaves: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 70, y: size.height / 12)
            for peak in [CGPoint(x: 14, y: 0), CGPoint(x: 34, y: 5), CGPoint(x: 54, y: 0)] {
                var path = Path()
                path.move(to: CGPoint(x: peak.x - 14, y: peak.y + 5))
                path.addQuadCurve(to: peak, control: CGPoint(x: peak.x - 5, y: peak.y + 5))
                path.addQuadCurve(to: CGPoint(x: peak.x + 16, y: peak.y + 5),
                                  control: CGPoint(x: peak.x + 5, y: peak.y + 5))
                path.addQuadCurve(to: CGPoint(x: peak.x, y: peak.y + 3),
                                  control: CGPoint(x: peak.x + 8, y: peak.y + 7))
                path.addQuadCurve(to: CGPoint(x: peak.x - 14, y: peak.y + 5),
                                  control: CGPoint(x: peak.x - 5, y: peak.y + 7))
                context.fill(path, with: .foreground)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct ArkFileHorizonRule: View {
    var body: some View {
        VStack(spacing: 0) {
            Color.arkReef.frame(height: 1)
            Color.arkAmber.frame(height: 2)
            Color.arkSunset.frame(height: 1)
            Color.arkWheat.frame(height: 1)
        }
        .frame(height: 5)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

extension View {
    /// Use native navigation items so titles, back gestures and search
    /// fields still work when screens are pushed or shown in a sheet.
    /// Match the system appearance here. Forcing dark navigation in a light
    /// sheet can leave iOS rendering white text on light glass.
    func arkHorizonTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.system(.headline, design: .serif, weight: .bold))
                        .foregroundStyle(Color.arkTextPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .toolbarBackground(Color.arkAppBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) { ArkFileHorizonRule() }
    }
}
#endif
