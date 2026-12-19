// This file is part of Kiwix for iOS & macOS.
//
// Kiwix is free software; you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 3 of the License, or
// any later version.

#if os(iOS)
import SwiftUI

/// The home entry point is deliberately one large button. The sun artwork is
/// decorative; VoiceOver receives the same useful state a sighted user sees.
struct ArkFileSavedWeatherHomeCard: View {
    @ObservedObject private var controller: ArkFileSavedWeatherController
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @State private var now = Date()

    let openWeather: () -> Void

    init(
        controller: ArkFileSavedWeatherController = .shared,
        openWeather: @escaping () -> Void
    ) {
        _controller = ObservedObject(wrappedValue: controller)
        self.openWeather = openWeather
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var artworkHeight: CGFloat {
        if verticalSizeClass == .compact { return 122 }
        if horizontalSizeClass == .regular { return 244 }
        return dynamicTypeSize.isAccessibilitySize ? 190 : 216
    }

    /// The Home toolbar occupies the upper sky. Keep the sun and reflection
    /// clear of text, even with a long location name or a multi-line alert.
    private var landscape: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let artWidth = min(width, height * 2.15)
            Image("ArkFileBackground")
                .resizable()
                .scaledToFill()
                .frame(width: artWidth, height: height)
                .clipped()
                .mask {
                    if width > artWidth {
                        LinearGradient(colors: [.clear, .black, .black, .black, .black, .clear],
                                       startPoint: .leading, endPoint: .trailing)
                    } else {
                        Color.black
                    }
                }
                .frame(width: width)
                .overlay(alignment: .top) {
                    LinearGradient(colors: [.arkHorizon.opacity(0.74), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: min(65, height * 0.32))
                }
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [.clear, .arkHorizon], startPoint: .top, endPoint: .bottom)
                        .frame(height: 18)
                }
        }
        .frame(height: artworkHeight)
        .accessibilityHidden(true)
    }

    private var isFirstSetup: Bool {
        controller.settings.savedLocation == nil && controller.connectivity != .offline
            && controller.currentLocationNotice == nil && !controller.isCheckingCurrentLocation && !controller.isLoading
    }

    private var briefing: some View {
        HStack(spacing: 12) {
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: "cloud.sun")
                    .font(.title2.weight(.medium))
                    .foregroundStyle(Color.arkSunset)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Weather")
                    .font(.system(.title3, design: .serif, weight: .bold))
                if let location = ArkFileSavedWeatherPresentation.locationDisplayName(
                    settings: controller.settings, snapshot: controller.snapshot
                ) {
                    Text(location).font(.subheadline.weight(.semibold))
                }
                Text(isFirstSetup ? "Save a forecast for offline use" : headline)
                    .font(.subheadline)
                if !isFirstSetup {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        if controller.isLoading || controller.isCheckingCurrentLocation {
                            ProgressView().tint(.arkFoam).controlSize(.small)
                        } else {
                            Image(systemName: controller.connectivity == .offline ? "wifi.slash" : "clock")
                        }
                        Text(status)
                    }
                    .font(.caption)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.subheadline.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Color.arkFoam)
        .multilineTextAlignment(.leading)
        .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 18)
        .padding(.top, 3)
        .padding(.bottom, 14)
    }

    var body: some View {
        Button(action: openWeather) {
            VStack(spacing: 0) {
                landscape
                briefing
            }
            .frame(maxWidth: 1180)
            .frame(maxWidth: .infinity)
            .background(Color.arkHorizon)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay {
            if hasUrgentAlert {
                Rectangle().strokeBorder(Color.red, lineWidth: 3).allowsHitTesting(false)
            }
        }
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(
            "Opens the weather briefing saved on "
                + "\(ArkFileDeviceCopy.thisDevice)."
        )
        .accessibilityIdentifier("arkfile_saved_weather_card")
        .task(id: controller.snapshot?.assembledAt) {
            while !Task.isCancelled {
                let deadline = ArkFileSavedWeatherPresentation
                    .nextPresentationUpdate(
                        snapshot: controller.snapshot,
                        after: now
                    )
                let interval = max(
                    0.05,
                    deadline.timeIntervalSinceNow + 0.05
                )
                try? await Task.sleep(
                    nanoseconds: UInt64(interval * 1_000_000_000)
                )
                guard !Task.isCancelled else { return }
                now = Date()
            }
        }
    }

    private var matchingSnapshot: ArkFileWeatherSnapshot? {
        ArkFileSavedWeatherPresentation.matchingSnapshot(
            settings: controller.settings,
            snapshot: controller.snapshot
        )
    }

    private var headline: String {
        ArkFileSavedWeatherPresentation.homeHeadline(
            settings: controller.settings,
            snapshot: controller.snapshot,
            connectivity: controller.connectivity,
            isRefreshing:
                controller.isLoading || controller.isCheckingCurrentLocation,
            at: now,
            locale: locale
        )
    }

    private var status: String {
        if controller.isCheckingCurrentLocation {
            return "Checking current location…"
        }
        if let notice = controller.currentLocationNotice {
            return notice.shortMessage
        }
        return ArkFileSavedWeatherPresentation.homeStatus(
            settings: controller.settings,
            snapshot: controller.snapshot,
            connectivity: controller.connectivity,
            isRefreshing: controller.isLoading,
            at: now
        )
    }

    private var hasUrgentAlert: Bool {
        guard let snapshot = matchingSnapshot,
              let alert = ArkFileSavedWeatherPresentation.visibleAlerts(
                  in: snapshot,
                  at: now
              ).first,
              snapshot.alerts.stamp != nil else {
            return false
        }
        let presentation = ArkFileSavedWeatherPresentation.alertPresentation(
            for: alert,
            component: snapshot.alerts,
            connectivity: controller.connectivity,
            at: now
        )
        return presentation.isUrgent
    }

    private var accessibilityLabel: String {
        let location = ArkFileSavedWeatherPresentation.locationDisplayName(
            settings: controller.settings,
            snapshot: controller.snapshot
        )
        return [
            "Weather",
            location,
            isFirstSetup ? "Save a forecast for offline use" : headline,
            status
        ]
        .compactMap { $0 }
        .joined(separator: ". ")
    }
}
#endif
