// This file is part of Kiwix for iOS & macOS.
//
// Kiwix is free software; you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 3 of the License, or
// any later version.
//
// Kiwix is distributed in the hope that it will be useful, but
// WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU
// General Public License for more details.

#if os(iOS)
import SwiftUI
import StoreKit

enum ArkFilePackComparisonAction: Equatable {
    case manageDownloads
    case restorePurchases
    case purchase(ArkFileContentTier)
}

enum ArkFilePackComparisonActionResolver {
    static func resolve(
        tier: ArkFileContentTier,
        hasEssentialsAccess: Bool,
        hasCompleteAccess: Bool,
        hasResolvedCurrentStoreKitProof: Bool,
        hasCurrentEssentialsStoreKitProof: Bool,
        hasCurrentCompleteStoreKitProof: Bool
    ) -> ArkFilePackComparisonAction {
        let hasRequestedAccess = tier == .complete
            ? hasCompleteAccess
            : hasEssentialsAccess
        let hasCurrentRequestedProof = tier == .complete
            ? hasCurrentCompleteStoreKitProof
            : hasCurrentEssentialsStoreKitProof

        if hasRequestedAccess {
            return !hasResolvedCurrentStoreKitProof || hasCurrentRequestedProof
                ? .manageDownloads
                : .restorePurchases
        }

        if tier == .complete,
           hasEssentialsAccess,
           hasResolvedCurrentStoreKitProof,
           !hasCurrentEssentialsStoreKitProof {
            return .restorePurchases
        }

        return .purchase(tier)
    }
}

enum ArkFilePackPurchaseCopy {
    static func pricedAction(_ title: String, displayPrice: String?) -> String {
        guard let displayPrice, !displayPrice.isEmpty else { return title }
        return "\(title) · \(displayPrice)"
    }

    /// Final purchase button copy. This is the only commerce copy that names a
    /// charge; it carries Apple's localized price for the exact SKU when loaded
    /// (the button stays disabled until it is).
    static func purchaseTitle(
        for role: ArkFileStoreKitProductRole,
        displayPrice: String?
    ) -> String {
        let title = switch role {
        case .lite:
            "Buy \(ArkFileContentPackDisplayName.libraryName(for: .lite))"
        case .complete:
            "Buy \(ArkFileContentPackDisplayName.libraryName(for: .complete))"
        case .completeUpgrade:
            "Upgrade to \(ArkFileContentPackDisplayName.libraryName(for: .complete))"
        }
        return pricedAction(title, displayPrice: displayPrice)
    }

    /// Card price line. A verified Essentials owner sees the upgrade SKU's
    /// price labelled as their own, never the outright Full Library price.
    static func priceLine(
        for role: ArkFileStoreKitProductRole,
        displayPrice: String
    ) -> String {
        role == .completeUpgrade
            ? "\(displayPrice) one-time upgrade"
            : "\(displayPrice) one-time"
    }

    static func needsEssentialsRestoreToUpgrade(
        hasEssentialsAccess: Bool,
        hasResolvedCurrentStoreKitProof: Bool,
        hasCurrentEssentialsProof: Bool
    ) -> Bool {
        hasEssentialsAccess
            && hasResolvedCurrentStoreKitProof
            && !hasCurrentEssentialsProof
    }

    static func completeReviewTitle(
        hasEssentialsAccess: Bool,
        hasResolvedCurrentStoreKitProof: Bool,
        hasCurrentEssentialsProof: Bool
    ) -> String {
        if needsEssentialsRestoreToUpgrade(
            hasEssentialsAccess: hasEssentialsAccess,
            hasResolvedCurrentStoreKitProof: hasResolvedCurrentStoreKitProof,
            hasCurrentEssentialsProof: hasCurrentEssentialsProof
        ) {
            return "Restore \(ArkFileContentPackDisplayName.libraryName(for: .lite)) to Upgrade"
        }
        // Review entry points only open the comparison; the priced Buy button
        // there is the purchase.
        return ArkFileLockedContentPresentation.browseTitle(
            tier: .complete,
            ownsEssentials: hasEssentialsAccess
        )
    }
}

/// App Store product names are edited in App Store Connect and can lag the
/// app's copy. When Apple's localized name for the exact SKU differs from the
/// name ArkFile now uses, say so beside the Buy button so the purchase sheet
/// is not a surprise.
enum ArkFilePackStorefrontName {
    static func expected(for role: ArkFileStoreKitProductRole) -> String {
        switch role {
        case .lite:
            ArkFileContentPackDisplayName.storefrontName(for: .lite)
        case .complete:
            ArkFileContentPackDisplayName.storefrontName(for: .complete)
        case .completeUpgrade:
            "\(ArkFileContentPackDisplayName.storefrontName(for: .complete)) Upgrade"
        }
    }

    static func transitionalNotice(
        appleDisplayName: String?,
        role: ArkFileStoreKitProductRole
    ) -> String? {
        guard let appleName = appleDisplayName?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !appleName.isEmpty,
              appleName.compare(
                expected(for: role),
                options: [.caseInsensitive, .diacriticInsensitive]
              ) != .orderedSame else {
            return nil
        }
        return "Apple’s purchase sheet may show this as “\(appleName)”."
    }
}

enum ArkFilePackComparisonLayout {
    /// The signed catalog also contains the shared North America map.
    /// Only count separately selectable street regions in the Full offer.
    static func regionalMapCount(in catalog: ArkFileContentCatalog) -> Int {
        Set(catalog.allItems.compactMap { item -> String? in
            guard item.type == .map, item.isAvailable(in: .complete) else { return nil }
            return ArkFileMapRegionIndex.regionID(relativePath: item.normalizedRelativePath)
        }).count
    }

    static func orderedTiers(
        initialTier: ArkFileContentTier?,
        hasEssentialsAccess: Bool,
        hasCompleteAccess: Bool
    ) -> [ArkFileContentTier] {
        if initialTier == .complete || hasEssentialsAccess || hasCompleteAccess {
            return [.complete, .lite]
        }
        return [.lite, .complete]
    }
}

enum ArkFilePackComparisonFocus: Equatable {
    case general
    case tier(ArkFileContentTier)
    case mapRegion

    var initialTier: ArkFileContentTier? {
        switch self {
        case .general: nil
        case .tier(let tier): tier
        case .mapRegion: .complete
        }
    }

    func title(hasEssentialsAccess: Bool, hasCompleteAccess: Bool) -> String {
        if hasCompleteAccess { return "Your library" }
        if hasEssentialsAccess {
            return "What Full Library adds"
        }
        // The focused tier is ordered first; the heading stays a choice.
        return "Choose your library"
    }

    /// A focused tier by itself can simply be a request to compare prices.
    /// Only a specific item (or a regional map) rules out a purchase.
    struct RequestedContent: Equatable {
        let inclusion: String
        let essentialsExclusion: String?
    }

    func requestedContent(title: String?) -> RequestedContent? {
        let name = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        switch self {
        case .mapRegion:
            return RequestedContent(
                inclusion: name.isEmpty
                    ? "Regional maps are included with Full Library, along with everything in Essentials Library."
                    : "Only Full Library includes the “\(name)” regional map.",
                essentialsExclusion: "Regional street maps require Full Library."
            )
        case .tier(.lite) where !name.isEmpty:
            return RequestedContent(inclusion: "Both libraries include “\(name)”.", essentialsExclusion: nil)
        case .tier(.complete) where !name.isEmpty:
            return RequestedContent(
                inclusion: "Only Full Library includes “\(name)”.",
                essentialsExclusion: "Essentials does not include this title."
            )
        case .general, .tier:
            return nil
        }
    }
}

enum ArkFilePurchasePresentation {
    static func shouldBlockForAppleAccountCheck(
        isCheckingApplePurchases: Bool,
        hasResolvedCurrentStoreKitProof: Bool = true,
        hasEssentialsAccess: Bool,
        hasCompleteAccess: Bool,
        hasLocalPaidContent: Bool = false
    ) -> Bool {
        (isCheckingApplePurchases || !hasResolvedCurrentStoreKitProof)
            && (
                hasEssentialsAccess
                    || hasCompleteAccess
                    || hasLocalPaidContent
            )
    }

    static func isPrimaryActionDisabled(
        action: ArkFilePackComparisonAction,
        hasLocalizedPrice: Bool,
        blocksForAppleAccountCheck: Bool,
        isUpgradeEligibilityResolved: Bool = true,
        isPurchasePending: Bool = false
    ) -> Bool {
        guard case .purchase = action else { return false }
        return isPurchasePending
            || !hasLocalizedPrice
            || blocksForAppleAccountCheck
            || !isUpgradeEligibilityResolved
    }

    /// The store retains its last snapshot through retries. A failed or
    /// in-flight request must not put a stale price on a live purchase button.
    static func currentOffer(
        for role: ArkFileStoreKitProductRole,
        state: ArkFileStoreKitMerchandisingState
    ) -> ArkFileStoreKitProductMetadata? {
        switch state {
        case .loaded(let snapshot), .partial(let snapshot, _):
            snapshot.offer(for: role)
        case .idle, .loading, .failed:
            nil
        }
    }
}

enum ArkFilePostRestoreContinuation: Equatable {
    case chooseDownloads(ArkFileContentTier)
    case continueCompletePurchase

    static func resolve(
        restoredTier: ArkFileContentTier,
        requestedTier: ArkFileContentTier? = nil,
        pendingPurchaseTier: ArkFileContentTier?
    ) -> Self {
        if (pendingPurchaseTier == .complete || requestedTier == .complete),
           restoredTier != .complete {
            return .continueCompletePurchase
        }
        return .chooseDownloads(restoredTier)
    }
}

enum ArkFilePurchaseArtwork {
    static func assetName(for role: ArkFileStoreKitProductRole) -> String {
        switch role {
        case .lite: return "ArkFilePurchaseEssentials"
        case .complete: return "ArkFilePurchaseComplete"
        case .completeUpgrade: return "ArkFilePurchaseCompleteUpgrade"
        }
    }
}

struct ArkFileOfferCodeOwnershipSnapshot: Equatable {
    let hasResolvedProof: Bool
    let tier: ArkFileContentTier?

    var verifiedTier: ArkFileContentTier? {
        hasResolvedProof && tier?.isIOSInstallable == true ? tier : nil
    }
}

/// The Apple sheet's result describes presentation, not a verified purchase.
/// This coordinator can only refresh ownership; it has no download or sync action.
@MainActor
final class ArkFileOfferCodeRedemptionCoordinator: ObservableObject {
    @Published var isPresented = false
    @Published private(set) var isRefreshing = false
    @Published private(set) var refreshGeneration = 0
    @Published private(set) var snapshot: ArkFileOfferCodeOwnershipSnapshot?
    @Published private(set) var outcome = Outcome.none
    enum Outcome: Equatable { case none, closed, cancelled, failed }

    private let refresh: @MainActor () async -> ArkFileOfferCodeOwnershipSnapshot
    private var attempt = 0
    private var refreshedAttempt: Int?
    private var observedRevision = 0

    init(refresh: @escaping @MainActor () async -> ArkFileOfferCodeOwnershipSnapshot = {
        let manager = ArkFileLitePurchaseManager.shared
        await manager.reconcileLiteEntitlementOnLaunchOrForeground()
        return ArkFileOfferCodeOwnershipSnapshot(
            hasResolvedProof: manager.hasResolvedCurrentStoreKitProof,
            tier: manager.currentStoreKitProofTier
        )
    }) {
        self.refresh = refresh
    }

    func present() {
        guard !isPresented, !isRefreshing else { return }
        attempt += 1
        refreshedAttempt = nil
        snapshot = nil
        outcome = .none
        isPresented = true
    }

    func sheetCompleted(_ result: Result<Void, Error>) async {
        guard attempt > 0 else { return }
        switch result {
        case .success: outcome = .closed
        case .failure(let error):
            let isCancelled: Bool
            if let storeKitError = error as? StoreKitError, case .userCancelled = storeKitError {
                isCancelled = true
            } else if let legacyError = error as? SKError, legacyError.code == .paymentCancelled {
                isCancelled = true
            } else {
                isCancelled = error is CancellationError
            }
            outcome = isCancelled ? .cancelled : .failed
        }
        isPresented = false
        await refreshAfterDismissal()
    }

    func sheetDismissed() async {
        guard attempt > 0 else { return }
        if outcome == .none { outcome = .closed }
        isPresented = false
        await refreshAfterDismissal()
    }

    func observeVerifiedOwnership(_ value: ArkFileOfferCodeOwnershipSnapshot) {
        guard attempt > 0 else { return }
        observedRevision += 1
        snapshot = value
    }

    var statusMessage: String? {
        guard outcome != .none else { return nil }
        if isRefreshing { return "Checking Apple purchases…" }
        if outcome == .cancelled { return "Code redemption was cancelled." }
        if outcome == .failed {
            return "Apple could not complete code redemption. Try again, or use Restore Purchases if you already redeemed a code."
        }
        if let tier = snapshot?.verifiedTier {
            let name = ArkFileContentPackDisplayName.libraryName(for: tier)
            return "Apple purchase found: \(name). Your download choices remain unchanged."
        }
        return "No new purchase is verified yet. If you redeemed a code, allow a moment for Apple to update your purchases or use Restore Purchases."
    }

    private func refreshAfterDismissal() async {
        guard refreshedAttempt != attempt else { return }
        refreshedAttempt = attempt
        isRefreshing = true
        let currentAttempt = attempt
        let revision = observedRevision
        let refreshed = await refresh()
        guard currentAttempt == attempt else { return }
        if revision == observedRevision { snapshot = refreshed }
        isRefreshing = false
        refreshGeneration += 1
    }
}

/// A user-requested comparison surface. Opening this view is the point where
/// ArkFile asks StoreKit for localized prices; app launch stays network-free.
struct ArkFilePackComparisonView: View {
    let catalog: ArkFileContentCatalog?
    let hasEssentialsAccess: Bool
    let hasCompleteAccess: Bool
    let hasLocalPaidContent: Bool
    let hasCurrentEssentialsStoreKitProof: Bool
    let hasCurrentCompleteStoreKitProof: Bool
    let hasResolvedCurrentStoreKitProof: Bool
    let essentialsInstalledCount: Int
    let completeInstalledCount: Int
    let completeInstalledMapCount: Int
    let isBusy: Bool
    let isCheckingApplePurchases: Bool
    let chooseEssentials: () -> Void
    let chooseComplete: (Bool) -> Void
    let manageDownloads: () -> Void
    let restorePurchases: () -> Void
    var focus: ArkFilePackComparisonFocus = .general
    var targetTitle: String? = nil
    var isPurchasePending: Bool = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ObservedObject private var merchandisingStore = ArkFileStoreKitMerchandisingStore.shared
    @ObservedObject private var purchaseManager = ArkFileLitePurchaseManager.shared
    @StateObject private var redemption = ArkFileOfferCodeRedemptionCoordinator()
    @State private var availableBytes: Int64?
    @State private var hasCurrentEssentialsProof = false
    @State private var didResolveUpgradeEligibility = false
    @State private var upgradeEligibilityGeneration = 0

    private var requestedContent: ArkFilePackComparisonFocus.RequestedContent? {
        focus.requestedContent(title: targetTitle)
    }

    private var isProcessing: Bool {
        isBusy || redemption.isRefreshing || redemption.isPresented
    }

    private var blocksForAppleAccountCheck: Bool {
        ArkFilePurchasePresentation.shouldBlockForAppleAccountCheck(
            isCheckingApplePurchases: isCheckingApplePurchases,
            hasResolvedCurrentStoreKitProof: hasResolvedCurrentStoreKitProof,
            hasEssentialsAccess: hasEssentialsAccess,
            hasCompleteAccess: hasCompleteAccess,
            hasLocalPaidContent: hasLocalPaidContent
        )
    }

    private var comparisonSubtitle: String {
        if isPurchasePending {
            return "Apple is waiting for approval. You don’t need to buy again."
        }
        if hasCompleteAccess {
            return hasResolvedCurrentStoreKitProof && hasCurrentCompleteStoreKitProof
                ? "You own Full Library. Choose which titles and maps to keep offline."
                : "Your downloads stay available while you confirm your purchase with Apple."
        }
        if hasEssentialsAccess {
            return hasResolvedCurrentStoreKitProof && hasCurrentEssentialsStoreKitProof
                ? "You own Essentials Library. A one-time upgrade keeps your downloads."
                : "Confirm Essentials Library with Apple to see your upgrade price."
        }
        return "Pay once through Apple. Choose what to download and read it offline."
    }

    private var effectiveCurrentEssentialsProof: Bool {
        didResolveUpgradeEligibility && hasCurrentEssentialsProof
    }

    private var essentialsAction: ArkFilePackComparisonAction {
        return ArkFilePackComparisonActionResolver.resolve(
            tier: .lite,
            hasEssentialsAccess: hasEssentialsAccess,
            hasCompleteAccess: hasCompleteAccess,
            hasResolvedCurrentStoreKitProof: hasResolvedCurrentStoreKitProof,
            hasCurrentEssentialsStoreKitProof: hasCurrentEssentialsStoreKitProof,
            hasCurrentCompleteStoreKitProof: hasCurrentCompleteStoreKitProof
        )
    }

    private var completeAction: ArkFilePackComparisonAction {
        if hasEssentialsAccess,
           !hasCompleteAccess,
           !didResolveUpgradeEligibility {
            return .purchase(.complete)
        }
        return ArkFilePackComparisonActionResolver.resolve(
            tier: .complete,
            hasEssentialsAccess: hasEssentialsAccess,
            hasCompleteAccess: hasCompleteAccess,
            hasResolvedCurrentStoreKitProof: hasResolvedCurrentStoreKitProof,
            hasCurrentEssentialsStoreKitProof: effectiveCurrentEssentialsProof,
            hasCurrentCompleteStoreKitProof: hasCurrentCompleteStoreKitProof
        )
    }

    private var completePurchaseRole: ArkFileStoreKitProductRole {
        ArkFileStoreKitCompleteProductRoleResolver.resolve(
            hasEssentialsProof: effectiveCurrentEssentialsProof
        )
    }

    var body: some View {
        let metrics = catalog.map(ArkFilePackCatalogMetrics.make(catalog:))
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                comparisonHeader
                if !blocksForAppleAccountCheck && !isPurchasePending {
                    restoreButton
                        .font(.body.weight(.semibold))
                        .disabled(isProcessing)
                }

                if blocksForAppleAccountCheck && !isPurchasePending {
                    ArkFileApplePurchaseCheckingView(
                        isBusy: isProcessing,
                        checkAppleAccount: restorePurchases
                    )
                }

                if needsPriceRetry {
                    priceRecovery
                }

                ForEach(ArkFilePackComparisonLayout.orderedTiers(
                    initialTier: focus.initialTier,
                    hasEssentialsAccess: hasEssentialsAccess,
                    hasCompleteAccess: hasCompleteAccess
                ), id: \.self) { tier in
                    packCard(for: tier, metrics: metrics)
                }

                purchaseHelp
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .background(Color.arkAppBackground.ignoresSafeArea())
        .arkHorizonTitle("Libraries")
        .offerCodeRedemption(isPresented: $redemption.isPresented) { result in
            Task { await redemption.sheetCompleted(result) }
        }
        .onChange(of: redemption.isPresented) { _, presented in
            if !presented { Task { await redemption.sheetDismissed() } }
        }
        .onChange(of: redemptionOwnershipSnapshot) { _, snapshot in
            // Transaction.updates can arrive after the native sheet has closed.
            redemption.observeVerifiedOwnership(snapshot)
        }
        .task { await merchandisingStore.loadForPurchasePresentation() }
        .task {
            availableBytes = await Task.detached(priority: .utility) {
                try? ArkFileContentStoragePreflight.availableCapacityForDownload()
            }.value
        }
        .task(id: purchaseManager.ownershipSnapshot) { await refreshUpgradeEligibility() }
        .task(id: redemption.refreshGeneration) {
            if redemption.refreshGeneration > 0 { await refreshUpgradeEligibility() }
        }
    }

    private var redemptionOwnershipSnapshot: ArkFileOfferCodeOwnershipSnapshot {
        ArkFileOfferCodeOwnershipSnapshot(
            hasResolvedProof: purchaseManager.hasResolvedCurrentStoreKitProof,
            tier: purchaseManager.currentStoreKitProofTier
        )
    }

    private func refreshUpgradeEligibility() async {
        upgradeEligibilityGeneration += 1
        let generation = upgradeEligibilityGeneration
        didResolveUpgradeEligibility = false
        let verifiedEssentials = await purchaseManager.hasCurrentEssentialsProofForUpgradeOffer()
        guard !Task.isCancelled, generation == upgradeEligibilityGeneration else { return }
        hasCurrentEssentialsProof = verifiedEssentials
        didResolveUpgradeEligibility = true
    }

    private var comparisonHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(focus.title(hasEssentialsAccess: hasEssentialsAccess, hasCompleteAccess: hasCompleteAccess))
                .font(.system(.title, design: .serif, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            if let request = requestedContent {
                Text(request.inclusion)
                    .font(.headline)
                    .foregroundStyle(Color.arkInteractiveForeground)
                    .accessibilityIdentifier("arkfile_pack_title_inclusion")
            }
            Text(comparisonSubtitle)
                .font(.subheadline)
                .foregroundStyle(isPurchasePending ? Color.arkLockedForeground : Color.arkTextMuted)
                .accessibilityIdentifier("arkfile_pack_ownership_status")
        }
        .foregroundStyle(Color.arkTextPrimary)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var purchaseHelp: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !hasEssentialsAccess && !hasCompleteAccess {
                Label("Free on this device", systemImage: "checkmark.circle")
                    .font(.headline).foregroundStyle(Color.arkTextPrimary)
                Text("Survival Guide, emergency shortcuts, calculators, base map and five sample titles.")
                    .font(.body).foregroundStyle(Color.arkTextPrimary)
            }
            redeemButton
            .font(.subheadline.weight(.semibold))
            .buttonStyle(.borderless)
            .tint(Color.arkInteractiveForeground)
            .disabled(isProcessing)

            Text("Restore checks your Apple Account without charging you or starting a download.")
                .foregroundStyle(Color.arkTextMuted)

            if let message = redemption.statusMessage {
                Text(message)
                    .foregroundStyle(Color.arkTextPrimary)
                    .padding(.top, 4)
                    .accessibilityIdentifier("arkfile_pack_redemption_status")
            }
        }
        .font(.footnote)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var restoreButton: some View {
        Button(action: restorePurchases) {
            Label("Restore Purchases", systemImage: "arrow.clockwise.circle")
                .frame(minHeight: 48)
        }
        .accessibilityIdentifier("arkfile_pack_restore_action")
    }

    private var redeemButton: some View {
        Button(action: redemption.present) {
            Label("Redeem Offer Code", systemImage: "gift")
                .frame(minHeight: 44)
        }
        .accessibilityIdentifier("arkfile_pack_redeem_action")
    }

    private var needsPriceRetry: Bool {
        guard !isPurchasePending, !blocksForAppleAccountCheck else { return false }
        switch merchandisingStore.state {
        case .failed, .partial:
            let missingEssentials = requestedContent?.essentialsExclusion == nil
                && essentialsAction == .purchase(.lite) && offer(for: .lite) == nil
            let missingFull = completeAction == .purchase(.complete)
                && didResolveUpgradeEligibility && offer(for: completePurchaseRole) == nil
            return missingEssentials || missingFull
        case .idle, .loading, .loaded:
            return false
        }
    }

    private var priceRecovery: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Some App Store prices are unavailable. Check your connection and try again.")
                .foregroundStyle(Color.arkTextPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Retry Prices") {
                Task { await merchandisingStore.retry() }
            }
            .fontWeight(.semibold)
            .frame(minHeight: 44)
            .tint(Color.arkInteractiveForeground)
            .disabled(isProcessing)
            .accessibilityIdentifier("arkfile_pack_retry_prices")
        }
        .font(.subheadline)
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.arkAppSurfaceSecondary, in: RoundedRectangle(cornerRadius: 14))
    }

    private func packCard(for tier: ArkFileContentTier, metrics: ArkFilePackCatalogMetrics?) -> some View {
        let full = tier == .complete
        let id = full ? "arkfile_pack_complete" : "arkfile_pack_essentials"
        let role: ArkFileStoreKitProductRole = full ? completePurchaseRole : .lite
        let action = full ? completeAction : essentialsAction
        let exclusion = full ? nil : requestedContent?.essentialsExclusion
        let ownsTier = full ? hasCompleteAccess : hasEssentialsAccess
        let price = offer(for: role)?.displayPrice
        let disabled = ArkFilePurchasePresentation.isPrimaryActionDisabled(
            action: action,
            hasLocalizedPrice: price != nil,
            blocksForAppleAccountCheck: blocksForAppleAccountCheck,
            isUpgradeEligibilityResolved: !full || didResolveUpgradeEligibility,
            isPurchasePending: isPurchasePending
        )
        let actionTitle = primaryTitle(action: action, role: role, displayPrice: price)
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(ArkFilePurchaseArtwork.assetName(for: full && hasCompleteAccess ? .complete : role))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    cardHeading(
                        title: ArkFileContentPackDisplayName.libraryName(for: tier),
                        price: priceLine(for: tier, role: role, action: action),
                        id: id
                    )
                    if let metrics, let catalog {
                        Text(full
                            ? "\(metrics.complete.titleSlotCount) titles + \(ArkFilePackComparisonLayout.regionalMapCount(in: catalog)) regional maps"
                            : "\(metrics.essentials.titleSlotCount) titles")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(Color.arkTextMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Text(benefits(tier, metrics: metrics))
                .font(.body)
                .foregroundStyle(Color.arkTextPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if full { storageChoice(metrics) }
            if ownsTier || hasLocalPaidContent {
                Label(deviceStatus(for: tier), systemImage: "internaldrive")
                    .font(.footnote)
                    .foregroundStyle(Color.arkTextMuted)
                    .accessibilityIdentifier("arkfile_pack_device_status")
            }

            if let exclusion {
                Label(exclusion, systemImage: "lock")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.arkLockedForeground)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("\(id)_exclusion")
            } else if full || !hasCompleteAccess {
                Button {
                    switch action {
                    case .manageDownloads:
                        manageDownloads()
                    case .restorePurchases, .purchase:
                        if full {
                            chooseComplete(effectiveCurrentEssentialsProof)
                        } else {
                            chooseEssentials()
                        }
                    }
                } label: {
                    Text(actionTitle)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 24)
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                .tint(Color.arkPrimary)
                .disabled(isProcessing || disabled)
                .accessibilityIdentifier("\(id)_primary_action")
                .accessibilityLabel(Text(actionTitle.replacingOccurrences(of: " · ", with: ", ")
                    + (actionTitle.contains(" · ") ? ", one-time purchase" : "")))

                if case .purchase = action, !disabled,
                   let notice = ArkFilePackStorefrontName.transitionalNotice(
                       appleDisplayName: offer(for: role)?.displayName,
                       role: role
                   ) {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(Color.arkTextMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("\(id)_primary_action_storefront_name")
                }
            }

            DisclosureGroup {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(details(for: tier, metrics: metrics), id: \.self) { detail in
                        Label(detail, systemImage: "checkmark")
                            .foregroundStyle(Color.arkTextMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 6)
            } label: {
                Text(full ? "More about Full Library" : "More about Essentials")
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
            }
            .font(.subheadline)
            .tint(Color.arkInteractiveForeground)
            .accessibilityIdentifier("\(id)_card_details")
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.arkAppSurface, in: shape)
        .overlay { shape.stroke(Color.arkAppBorder, lineWidth: 1) }
    }

    private func cardHeading(title: String, price: String, id: String) -> some View {
        // Identifiers belong to the visible text. A container ID masks its
        // price and action in the iOS accessibility tree.
        let name = Text(title)
            .font(.system(.title2, design: .serif, weight: .bold))
            .foregroundStyle(Color.arkTextPrimary)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("\(id)_card")
        let amount = Text(price)
            .font(.system(.body, design: .serif, weight: .semibold).monospacedDigit())
            .foregroundStyle(Color.arkInteractiveForeground)
            .accessibilityIdentifier("\(id)_price")
        return VStack(alignment: .leading, spacing: 4) {
            name
            amount
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func primaryTitle(
        action: ArkFilePackComparisonAction,
        role: ArkFileStoreKitProductRole,
        displayPrice: String?
    ) -> String {
        switch action {
        case .manageDownloads:
            return requestedContent == nil ? "Open Library" : "Return to selection"
        case .restorePurchases:
            return hasEssentialsAccess && !hasCompleteAccess && role != .lite
                ? "Restore Essentials Library to Upgrade"
                : "Restore Purchases"
        case .purchase:
            if isPurchasePending { return "Awaiting Approval" }
            if blocksForAppleAccountCheck { return "Confirm Apple Purchases" }
            if role != .lite && !didResolveUpgradeEligibility { return "Checking Purchase Options…" }
            return ArkFilePackPurchaseCopy.purchaseTitle(for: role, displayPrice: displayPrice)
        }
    }

    private func priceLine(
        for tier: ArkFileContentTier,
        role: ArkFileStoreKitProductRole,
        action: ArkFilePackComparisonAction
    ) -> String {
        switch action {
        case .manageDownloads:
            guard hasResolvedCurrentStoreKitProof else { return "Checking purchase…" }
            return tier == .lite && hasCurrentCompleteStoreKitProof ? "Included with Full" : "Owned"
        case .restorePurchases:
            return "Restore needed"
        case .purchase:
            if blocksForAppleAccountCheck { return "Check Apple Account" }
            if tier == .complete && !didResolveUpgradeEligibility { return "Loading price…" }
            if let price = offer(for: role)?.displayPrice {
                return ArkFilePackPurchaseCopy.priceLine(for: role, displayPrice: price)
            }
            switch merchandisingStore.state {
            case .idle, .loading:
                return "Loading price…"
            case .loaded, .partial, .failed:
                return "Price unavailable"
            }
        }
    }

    private func offer(for role: ArkFileStoreKitProductRole) -> ArkFileStoreKitProductMetadata? {
        ArkFilePurchasePresentation.currentOffer(for: role, state: merchandisingStore.state)
    }

    private func benefits(_ tier: ArkFileContentTier, metrics: ArkFilePackCatalogMetrics?) -> String {
        if tier == .lite {
            return "First aid, water, food preservation, travel guides and Simple Wikipedia." +
                (!hasEssentialsAccess && !hasCompleteAccess ? " You can upgrade later." : "")
        }
        guard let metrics, let catalog else {
            return "Everything in Essentials plus \(ArkFileLibraryBenefits.fullLibraryAdditions)."
        }
        let textbooks = Set(catalog.allItems
            .filter { ArkFileContentDisplayGroup.group(for: $0) == .educationalTextbooks }
            .map(\.normalizedRelativePath)).count
        let extra = metrics.completeAdditionalTitleSlotCount
        return "Everything in Essentials plus \(extra) more titles, including full Wikipedia and \(textbooks) textbooks. Street maps are optional."
    }

    @ViewBuilder private func storageChoice(_ metrics: ArkFilePackCatalogMetrics?) -> some View {
        if let group = metrics?.completeVariantGroups.first(where: { $0.id == "wikipedia-full" }) {
            let small = ByteCountFormatter.string(fromByteCount: group.smallestOptionBytes, countStyle: .file)
            let large = ByteCountFormatter.string(fromByteCount: group.largestOptionBytes, countStyle: .file)
            VStack(alignment: .leading, spacing: 4) {
                Text("Full Wikipedia is optional. Choose \(small) or \(large), or skip both.")
                    .font(.subheadline.weight(.medium))
                if let availableBytes {
                    let free = ByteCountFormatter.string(fromByteCount: availableBytes, countStyle: .file)
                    let space = availableBytes < group.smallestOptionBytes
                        ? "Neither edition fits right now." : availableBytes < group.largestOptionBytes
                        ? "The larger edition won’t fit right now." : "Downloads need extra working space."
                    Text("\(free) free on this device. \(space)").font(.subheadline)
                }
            }
            .foregroundStyle(Color.arkTextPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("arkfile_wikipedia_storage_choice")
        }
    }

    private func deviceStatus(for tier: ArkFileContentTier) -> String {
        let count = tier == .complete ? completeInstalledCount : essentialsInstalledCount
        let titles = "\(count) \(count == 1 ? "title" : "titles")"
        let maps = "\(completeInstalledMapCount) \(completeInstalledMapCount == 1 ? "map" : "maps")"
        return tier == .complete ? "\(titles) and \(maps) on this device" : "\(titles) on this device"
    }

    private func details(for tier: ArkFileContentTier, metrics: ArkFilePackCatalogMetrics?) -> [String] {
        if tier == .lite {
            let details = [
                "The USDA home canning guide and practical medical and emergency references.",
                "North America map detail and U.S. Critical Places are available to download."
            ]
            return details
        }

        var details = [
            "Textbooks cover subjects including algebra, biology, chemistry and physics.",
            "Choose individual regions for street maps. Skip any you don’t need."
        ]
        if let metrics {
            details.insert("\(metrics.completeAdditionalTitleSlotCount) more titles than Essentials, including classics and expanded references.", at: 0)
        }
        return details
    }
}
#endif
