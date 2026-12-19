// This file is part of Kiwix for iOS & macOS.
//
// Kiwix is free software; you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 3 of the License, or
// any later version.
//
// Kiwix is distributed in the hope that it will be useful, but
// WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Kiwix; If not, see https://www.gnu.org/licenses/.

#if os(iOS)
import SwiftUI

extension Notification.Name {
    static let arkFileReplayOnboarding = Notification.Name(
        "app.arkfile.replay-onboarding"
    )
    static let arkFileOnboardingDestination = Notification.Name(
        "app.arkfile.onboarding-destination"
    )
}

enum ArkFileOnboardingDestination: Equatable, Sendable {
    case home
    case includedSamples
    case packs
    case restore
}

private struct ArkFileOnboardingRequestKey: EnvironmentKey {
    static let defaultValue: Binding<ArkFileOnboardingDestination?> = .constant(nil)
}

extension EnvironmentValues {
    var arkFileOnboardingRequest: Binding<ArkFileOnboardingDestination?> {
        get { self[ArkFileOnboardingRequestKey.self] }
        set { self[ArkFileOnboardingRequestKey.self] = newValue }
    }
}

struct ArkFileOnboardingView: View {
    static let completedDefaultsKey = "arkfile.onboarding.completed.v1"
    let finish: (ArkFileOnboardingDestination) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    private var largeType: Bool { typeSize >= .xxLarge }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(Brand.loadingLogoImage)
                    .resizable().scaledToFit().frame(width: 32, height: 32).clipShape(Circle())
                    .accessibilityHidden(true)
                Text("ArkFile").font(.system(.title2, design: .serif, weight: .bold))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .fixedSize(horizontal: true, vertical: true)
                Spacer()
                Button("Go to Home") { finish(.home) }
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("arkfile_onboarding_skip")
            }
            .padding(.vertical, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    welcomeBanner
                    VStack(alignment: .leading, spacing: 14) {
                        feature(.lite, "Essentials Library",
                                "First aid, water, food preservation, travel guides and Simple Wikipedia. You can upgrade later.")
                        feature(.complete, "Full Library",
                                "Everything in Essentials, plus textbooks, full Wikipedia and regional street maps. Choose only what you need.")
                    }
                    VStack(spacing: 10) {
                        Text("Pay once through Apple. Nothing downloads until you choose it.")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Color.arkTextMuted)
                        Button { finish(.packs) } label: {
                            Text("See libraries and prices")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.arkPrimary)
                        .foregroundStyle(Color.arkFoam)
                        .accessibilityIdentifier("arkfile_onboarding_compare_packs")
                    }
                    Divider()
                    feature(nil, "Free on this device",
                            "Five sample titles, the Survival Guide, emergency shortcuts, calculators and a base map work offline.")
                    Button { finish(.includedSamples) } label: {
                        Text("Explore free titles").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("arkfile_onboarding_explore_samples")
                    Button("Restore Purchases") { finish(.restore) }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .accessibilityIdentifier("arkfile_onboarding_restore")
                }
                .padding(.bottom, 24)
            }
        }
        .foregroundStyle(Color.arkTextPrimary)
        .tint(Color.arkInteractiveForeground)
        .frame(maxWidth: 560)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .background(Color.arkAppBackground.ignoresSafeArea())
        .interactiveDismissDisabled()
    }

    private var welcomeBanner: some View {
        let layout = largeType
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 0))

        return layout {
            Text("Your library,\neven offline.")
                .font(.system(.title, design: .serif, weight: .bold))
                .foregroundStyle(Color.arkFoam)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("arkfile_onboarding_title_1")
                .padding(16)
                .layoutPriority(1)

            Color.clear
                .frame(minWidth: 92, maxWidth: .infinity, minHeight: largeType ? 110 : 144)
                .overlay {
                    Image("ArkFileBackground")
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
                .mask(LinearGradient(
                    stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.16)],
                    startPoint: largeType ? .top : .leading,
                    endPoint: largeType ? .bottom : .trailing
                ))
                .accessibilityHidden(true)
        }
        .background(Color.arkHorizon)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func feature(_ product: ArkFileStoreKitProductRole?, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if !typeSize.isAccessibilitySize {
                Group {
                    if let product {
                        Image(ArkFilePurchaseArtwork.assetName(for: product))
                            .resizable()
                            .scaledToFit()
                    } else {
                        Image(systemName: "checkmark.circle")
                            .font(.title2)
                            .foregroundStyle(Color.arkInteractiveForeground)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.arkAppSurfaceSecondary)
                    }
                }
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text(detail).font(.subheadline).foregroundStyle(Color.arkTextMuted)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
#endif
