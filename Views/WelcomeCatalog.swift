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
//
// You should have received a copy of the GNU General Public License
// along with Kiwix; If not, see https://www.gnu.org/licenses/.

import SwiftUI
import Combine
import Defaults

#if os(iOS)
import UIKit
#endif

enum ArkFileEssentialsDownloadAction: Equatable, Sendable {
    case install
    case restore
    case cellularOverride
    case completeCellularOverride

    var tier: ArkFileContentTier {
        self == .completeCellularOverride ? .complete : .lite
    }

    var usesCellularOverride: Bool {
        self == .cellularOverride || self == .completeCellularOverride
    }
}

enum ArkFileEssentialsDownloadCopy {
    static let warningTitle = "Before Downloading Essentials Library"
    private static let fallbackEssentialsContentBytes: Int64 = 10_800_000_000

    static func warningMessage() async -> String {
        let estimate = await storageEstimate()
        let contentSize = formattedBytes(estimate.contentBytes)
        let requiredSize = formattedBytes(estimate.requiredAvailableBytes)
        let storageCopy: String
        if let availableBytes = estimate.availableBytes {
            let availableSize = formattedBytes(availableBytes)
            if estimate.hasEnoughReportedStorage == true {
                storageCopy = "This device currently reports \(availableSize) available. ArkFile will re-check storage before each large file."
            } else {
                storageCopy = "This device currently reports only \(availableSize) available. ArkFile will stop before downloading if the exact pack manifest still needs more space."
            }
        } else {
            storageCopy = "ArkFile cannot confirm available storage on this device right now. It will stop before downloading if iOS still cannot report enough space."
        }

        return """
        Essentials Library is about \(contentSize). ArkFile should have about \(requiredSize) free during installation so it can hold the remaining content, the current download chunk, and a safety buffer. \(storageCopy) Connect to Wi-Fi, plug in your device, and keep ArkFile open for the most reliable progress.
        """
    }

    static func warningTitle(for tier: ArkFileContentTier) -> String {
        tier == .complete ? "Before Downloading Full Library" : warningTitle
    }

    static func cellularWarningMessage(
        for tier: ArkFileContentTier = .lite,
        estimatedContentBytes: Int64? = nil
    ) async -> String {
        let contentBytes: Int64
        if let estimatedContentBytes {
            contentBytes = estimatedContentBytes
        } else {
            contentBytes = await storageEstimate(for: tier).contentBytes
        }
        let contentSize = formattedBytes(contentBytes)
        let sizeSubject = tier == .complete
            ? "Your selected ArkFile Full Library titles are"
            : "ArkFile Essentials Library is"
        return """
        \(sizeSubject) about \(contentSize). Downloading on cellular, hotspot, or Low Data Mode can use a large amount of data and may incur charges. Continue only if you understand the data use and want to download now.
        """
    }
    static let removalTitle = "Remove Essentials Library?"
    static let removalMessage = """
    This removes downloaded ArkFile content from this device. Your Apple Account purchase can be restored, but a title marked “No longer distributed by ArkFile” cannot be downloaded again after removal. Review those titles in Library → Downloads → Manage storage before continuing.
    """

    private static func storageEstimate() async -> ArkFileContentStorageEstimate {
        await storageEstimate(for: .lite)
    }

    private static func storageEstimate(for tier: ArkFileContentTier) async -> ArkFileContentStorageEstimate {
        await Task.detached(priority: .utility) {
            let catalogBytes = (try? ArkFileContentCatalog.loadBundled().estimatedBytes(for: tier))
                .flatMap { $0 > 0 ? $0 : nil }
                ?? fallbackEssentialsContentBytes
            let contentBytes = tier == .lite
                ? max(catalogBytes, fallbackEssentialsContentBytes)
                : catalogBytes
            let availableBytes = try? ArkFileContentStoragePreflight.availableCapacityForDownload()
            return ArkFileContentStoragePreflight.storageEstimate(
                contentBytes: contentBytes,
                maximumTransientBytes: ArkFileContentBackgroundDownloadService.maximumTransientDownloadBytes,
                availableBytes: availableBytes
            )
        }.value
    }

    private static func formattedBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

enum ArkFileDownloadRuntimeGuard {
    @MainActor
    static func keepScreenAwake(_ enabled: Bool) {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = enabled
        #endif
    }
}

enum ArkFileAdaptiveCardGrid {
    enum Mode: Equatable {
        case singleFlexible
        case adaptive(minimum: CGFloat)
    }

    static func mode(
        isAccessibilitySize: Bool,
        standardMinimum: CGFloat
    ) -> Mode {
        isAccessibilitySize
            ? .singleFlexible
            : .adaptive(minimum: standardMinimum)
    }

    static func columns(
        isAccessibilitySize: Bool,
        standardMinimum: CGFloat,
        spacing: CGFloat
    ) -> [GridItem] {
        switch mode(
            isAccessibilitySize: isAccessibilitySize,
            standardMinimum: standardMinimum
        ) {
        case .singleFlexible:
            return [GridItem(.flexible(minimum: 0), spacing: spacing)]
        case .adaptive(let minimum):
            return [GridItem(.adaptive(minimum: minimum), spacing: spacing)]
        }
    }
}

enum ArkFileEmergencyChipGrid {
    static let columnCount = 3
    static let chipSpacing: CGFloat = 1

    static var columns: [GridItem] {
        columns(isAccessibilitySize: false)
    }

    static func columns(isAccessibilitySize: Bool) -> [GridItem] {
        let count = columnCount(isAccessibilitySize: isAccessibilitySize)
        return Array(
            repeating: GridItem(.flexible(minimum: 0), spacing: chipSpacing),
            count: count
        )
    }

    static func columnCount(isAccessibilitySize: Bool) -> Int {
        isAccessibilitySize ? 1 : columnCount
    }

    static func rowCounts(
        itemCount: Int,
        isAccessibilitySize: Bool = false
    ) -> [Int] {
        guard itemCount > 0 else { return [] }
        let count = columnCount(isAccessibilitySize: isAccessibilitySize)
        return stride(from: 0, to: itemCount, by: count).map { index in
            min(count, itemCount - index)
        }
    }
}

/// Displays the Logo and onboarding actions.
/// Used on new tab, when no ZIM files are available
enum ArkFileSceneRoute: Equatable, Sendable {
    case library
    case saved
    case map
    case savedWeather
    case preparedness(selectedView: String?)
    case survivalGuide(sectionID: String?, blockID: String?)
    case localSharing
    case downloads(relativePath: String?)
}

struct ArkFileMapPurchaseContext: Equatable {
    let relativePath: String?
    var showDownloadsOnReturn: Bool = true

    private static let regionIndex = ArkFileMapRegionIndex.loadBundled()
    var regionName: String? {
        guard let id = ArkFileMapRegionIndex.regionID(relativePath: relativePath) else { return nil }
        return Self.regionIndex?.regions.first { $0.id == id }?.displayName
    }
}

struct WelcomeCatalog: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @EnvironmentObject private var library: LibraryViewModel
    @StateObject private var liteInstaller = ArkFileContentPackInstaller.shared
    @StateObject private var accountSession = ArkFileAccountSession.shared
    @State private var accountEmail = ""
    @State private var accountPassword = ""
    @State private var legacyEssentialsOffer: ArkFileStoreKitProductMetadata?
    @State private var showingLegacyOffer = false
    @State private var loadingLegacyPrice = false
    @State private var locallyShowsPackComparison = false
    @State private var localMapPurchaseContext: ArkFileMapPurchaseContext?
    let viewState: WelcomeViewState
    let showSettings: () -> Void
    let usesParentSettingsToolbar: Bool
    let navigateScene: ((ArkFileSceneRoute) -> Void)?
    let openSceneContent:
        ((ArkFileLocalContentItem, ArkFileContentBookmark?) -> Void)?
    let toggleSidebar: (() -> Void)?
    let packComparisonPresentation: Binding<Bool>?
    let mapPurchaseContext: Binding<ArkFileMapPurchaseContext?>?
    let canPresentInstallerAlerts: @MainActor @Sendable () -> Bool

    init(
        viewState: WelcomeViewState,
        showSettings: @escaping () -> Void = {},
        usesParentSettingsToolbar: Bool = false,
        navigateScene: ((ArkFileSceneRoute) -> Void)? = nil,
        openSceneContent:
            ((ArkFileLocalContentItem, ArkFileContentBookmark?) -> Void)? = nil,
        toggleSidebar: (() -> Void)? = nil,
        packComparisonPresentation: Binding<Bool>? = nil,
        mapPurchaseContext: Binding<ArkFileMapPurchaseContext?>? = nil,
        canPresentInstallerAlerts: @escaping @MainActor @Sendable () -> Bool = { true }
    ) {
        self.viewState = viewState
        self.showSettings = showSettings
        self.usesParentSettingsToolbar = usesParentSettingsToolbar
        self.navigateScene = navigateScene
        self.openSceneContent = openSceneContent
        self.toggleSidebar = toggleSidebar
        self.packComparisonPresentation = packComparisonPresentation
        self.mapPurchaseContext = mapPurchaseContext
        self.canPresentInstallerAlerts = canPresentInstallerAlerts
    }

    var body: some View {
        if !FeatureFlags.hasCatalog {
#if os(iOS)
            ArkFileHomeWelcome(
                liteInstaller: liteInstaller,
                accountSession: accountSession,
                accountEmail: $accountEmail,
                accountPassword: $accountPassword,
                showSettings: showSettings,
                showsSettingsButton: !usesParentSettingsToolbar,
                navigateScene: navigateScene,
                openSceneContent: openSceneContent,
                toggleSidebar: toggleSidebar,
                canPresentInstallerAlerts: canPresentInstallerAlerts,
                showPackComparison:
                    packComparisonPresentation
                    ?? $locallyShowsPackComparison,
                mapPurchaseContext: mapPurchaseContext ?? $localMapPurchaseContext
            )
#else
            legacyWelcome
#endif
        } else {
            legacyWelcome
        }
    }

    private var legacyWelcome: some View {
        ZStack {
            LogoView()
            welcomeContent
        }.ignoresSafeArea()
    }

    private var welcomeContent: some View {
        GeometryReader { geometry in
            let logoCalc = LogoCalc(
                geometry: geometry.size,
                originalImageSize: Brand.loadingLogoSize,
                horizontal: horizontalSizeClass,
                vertical: verticalSizeClass
            )
            actions
                .position(
                    x: geometry.size.width * 0.5,
                    y: logoCalc.buttonCenterY)
                .frame(maxWidth: logoCalc.buttonsWidth)
            if viewState == .error {
                Text(LocalString.library_refresh_error_retrieve_description)
                    .foregroundColor(.red)
                    .position(
                        x: geometry.size.width * 0.5,
                        y: logoCalc.errorTextCenterY
                    )
            }
        }
    }

    /// Onboarding actions, open a zim file or refetch catalog
    private var actions: some View {
        if verticalSizeClass == .compact { // iPhone landscape
            AnyView(HStack {
                openFileButton
                accountSection
                catalogOrLiteButton
                restoreLiteButton
            })
        } else {
            AnyView(VStack {
                openFileButton
                accountSection
                catalogOrLiteButton
                restoreLiteButton
            })
        }
    }

    private var openFileButton: some View {
        OpenFileButton(context: .welcomeScreen) {
            HStack {
                Spacer()
                Text(LocalString.welcome_actions_open_file)
                Spacer()
            }.padding(6)
        }
        .font(.subheadline)
        .buttonStyle(.bordered)
    }

    @ViewBuilder
    private var accountSection: some View {
        if FeatureFlags.arkFileUnifiedAccountUI && !FeatureFlags.hasCatalog {
            if Brand.hasDeveloperContentAuthToken {
                VStack(spacing: 6) {
                    Text("Developer content token enabled.")
                        .font(.caption)
                        .fontWeight(.semibold)
                    Text("Local fixture downloads can run without account sign-in.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .padding(6)
            } else if accountSession.isSignedIn {
                VStack(spacing: 6) {
                    Text(accountSession.user?.email ?? LocalString.arkfile_account_status_signed_in)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                    Text(accountSession.hasPurchased
                         ? LocalString.arkfile_account_status_unlocked
                         : LocalString.arkfile_account_status_purchase_needed)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Button(LocalString.arkfile_account_button_sign_out) {
                        accountSession.signOut()
                        liteInstaller.clearTransientPurchaseStatus()
                    }
                    .font(.caption)
                }
                .padding(6)
            } else {
                VStack(spacing: 6) {
                    Text(LocalString.arkfile_account_prompt)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    TextField(LocalString.arkfile_account_field_email, text: $accountEmail)
                        .textContentType(.emailAddress)
                        .autocorrectionDisabled()
                    SecureField(LocalString.arkfile_account_field_password, text: $accountPassword)
                        .textContentType(.password)
                    Button {
                        Task {
                            await accountSession.signIn(email: accountEmail, password: accountPassword)
                        }
                    } label: {
                        HStack {
                            Spacer()
                            Text(accountSession.isBusy
                                 ? LocalString.arkfile_account_button_signing_in
                                 : LocalString.arkfile_account_button_sign_in)
                            Spacer()
                        }
                    }
                    .disabled(accountSession.isBusy || accountEmail.isEmpty || accountPassword.isEmpty)
                    if let error = accountSession.errorMessage {
                        Text(error)
                            .font(.caption2)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                    }
                }
                .textFieldStyle(.roundedBorder)
                .padding(6)
            }
        }
    }

    @ViewBuilder
    private var catalogOrLiteButton: some View {
        Button {
            if FeatureFlags.hasCatalog {
                Task { [weak library] in
                    await library?.start(isUserInitiated: true)
                }
            } else if liteInstaller.liteButtonTitle == LocalString.arkfile_lite_button_install {
                loadingLegacyPrice = true
                Task {
                    let store = ArkFileStoreKitMerchandisingStore.shared
                    await store.loadForPurchasePresentation()
                    switch store.state {
                    case .loaded(let snapshot), .partial(let snapshot, _):
                        legacyEssentialsOffer = snapshot.offer(for: .lite)
                    default:
                        legacyEssentialsOffer = nil
                    }
                    loadingLegacyPrice = false
                    showingLegacyOffer = true
                }
            } else if liteInstaller.hasPendingStoreKitPurchase || liteInstaller.hasTransientPurchaseStatus {
                _ = liteInstaller.restoreOwnedPacks()
            } else {
                liteInstaller.installLite()
            }
        } label: {
            VStack(spacing: 4) {
                HStack {
                    Spacer()
                    if FeatureFlags.hasCatalog {
                        if viewState == .loading {
                            Text(LocalString.welcome_button_status_fetching_catalog_text)
                        } else {
                            Text(LocalString.welcome_button_status_fetch_catalog_text)
                        }
                    } else {
                        Text(loadingLegacyPrice ? "Loading price…" : liteInstaller.liteButtonTitle)
                    }
                    Spacer()
                }
                if !FeatureFlags.hasCatalog,
                   (accountSession.isSignedIn || liteInstaller.state.phase.isBusy),
                   let statusText = liteInstaller.statusText {
                    Text(statusText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                if !FeatureFlags.hasCatalog, let progress = liteInstaller.state.progressFraction,
                   liteInstaller.state.phase.isBusy {
                    ProgressView(value: progress)
                } else {
                    EmptyView()
                }
            }.padding(6)
        }
        .confirmationDialog("Essentials Library", isPresented: $showingLegacyOffer, titleVisibility: .visible) {
            if let offer = legacyEssentialsOffer {
                Button("Buy Essentials Library · \(offer.displayPrice)") {
                    _ = liteInstaller.purchasePackWithoutDownload(tier: .lite)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let offer = legacyEssentialsOffer {
                Text("One-time purchase through Apple for \(offer.displayName). Choose what to download after you buy.")
            } else {
                Text("ArkFile could not load the App Store price. Check your connection and try again.")
            }
        }
        .disabled(FeatureFlags.hasCatalog ? viewState == .loading : liteInstaller.isBusy || loadingLegacyPrice)
        .font(.subheadline)
        .buttonStyle(.bordered)

        if !FeatureFlags.hasCatalog, liteInstaller.canPauseLiteDownload {
            Button(role: .cancel) {
                liteInstaller.cancelLiteDownload()
            } label: {
                HStack {
                    Spacer()
                    Label("Pause Download", systemImage: "pause.circle")
                    Spacer()
                }.padding(6)
            }
            .font(.subheadline)
            .buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    private var restoreLiteButton: some View {
        if !FeatureFlags.hasCatalog, liteInstaller.canRestoreLite {
            Button {
                liteInstaller.restoreLite()
            } label: {
                HStack {
                    Spacer()
                    Text(LocalString.arkfile_lite_button_restore)
                    Spacer()
                }.padding(6)
            }
            .disabled(liteInstaller.isBusy)
            .font(.subheadline)
            .buttonStyle(.bordered)
        }
    }
}

#if os(iOS)
private struct ArkFileHomeWelcome: View {
    @ObservedObject var liteInstaller: ArkFileContentPackInstaller
    @ObservedObject var accountSession: ArkFileAccountSession
    @Binding var accountEmail: String
    @Binding var accountPassword: String
    let showSettings: () -> Void
    let showsSettingsButton: Bool
    let navigateScene: ((ArkFileSceneRoute) -> Void)?
    let openSceneContent:
        ((ArkFileLocalContentItem, ArkFileContentBookmark?) -> Void)?
    let toggleSidebar: (() -> Void)?
    let canPresentInstallerAlerts: @MainActor @Sendable () -> Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var contentLibrary = ArkFileLocalContentLibrary.shared
    @StateObject private var updateChecker = ArkFileEssentialsUpdateChecker.shared
    @ObservedObject private var contentUpdates = ArkFileContentUpdateCoordinator.shared
    @Environment(\.arkFileOnboardingRequest) private var onboardingRequest
    @StateObject private var readingHistory = ArkFileReadingHistory.shared
    @ObservedObject private var readinessChecker = ArkFileOfflineReadinessChecker.shared
    @ObservedObject private var readinessCoordinator = ArkFileOfflineReadinessCoordinator.shared
    @AppStorage("arkfile.home.continueReadingCollapsed") private var readingCollapsed = false
    @State private var confirmClearReading = false
    @State private var showEmergencyNumbers = false
    @State private var sheet: ArkFileHomeSheet?
    @State private var activeReaderDestination: ArkFileContentReaderDestination?
    @State private var openingPreviewItemID: String?
    @State private var previewOpenError: String?
    @Environment(\.arkFileLibraryScene) private var libraryScene
    @State private var emergencyPlan: ArkFileStarterPackPlan?
    @State private var starterReview: ArkFileStarterPackPlan?
    @State private var isShowingOnboarding = false
    @State private var pendingOnboardingDestination: ArkFileOnboardingDestination?
    @Binding var showPackComparison: Bool
    @Binding var mapPurchaseContext: ArkFileMapPurchaseContext?
    @State private var preservesMapContextAfterComparison = false
    @State private var isAwaitingRestoreOutcome = false
    @State private var pendingPackComparisonTierAfterRestore: ArkFileContentTier?
    @State private var comparisonFocus: ArkFilePackComparisonFocus = .general
    @State private var showEssentialsSelectionReview = false
    @State private var showCompleteSelectionReview = false
    @State private var contentCatalog: ArkFileContentCatalog?

    private var blocksForAppleAccountCheck: Bool {
        ArkFilePurchasePresentation.shouldBlockForAppleAccountCheck(
            isCheckingApplePurchases: liteInstaller.isCheckingApplePurchases,
            hasResolvedCurrentStoreKitProof: liteInstaller.hasResolvedCurrentStoreKitProof,
            hasEssentialsAccess: hasEssentialsAccess,
            hasCompleteAccess: liteInstaller.hasSavedCompleteAccess,
            hasLocalPaidContent: hasLocalPaidContent
        )
    }

    private var hasLocalPaidContent: Bool {
        liteInstaller.hasInstalledOrPartialContent
            || contentLibrary.allLibraryItems.contains { item in
                item.isInstalled
                    && !item.isBundledSampleAsset
                    && item.requiredTier.isIOSInstallable
            }
    }

    @MainActor
    private func loadHome() async {
        await contentLibrary.refresh()
        contentCatalog = ArkFileContentReleaseProvider.shared.discoveryCatalog
            ?? (try? ArkFileContentCatalog.loadBundled())
        refreshEmergencyPlan()
        updateDownloadRuntimeGuard()
        await readinessChecker.refreshCachedState()
        if FeatureFlags.arkFileUnifiedAccountUI {
            await accountSession.refreshIfSignedIn()
        }
        if ArkFileMapLocationRouter.hasPendingLink || ArkFileMapGPXRouter.hasPendingImport {
            isShowingOnboarding = false
            presentSceneRoute(.map, fallback: .map)
        } else {
            let arguments = ProcessInfo.processInfo.arguments
            let forceOnboarding = arguments.contains("arkfile-ui-test-force-onboarding")
            if (
                !UserDefaults.standard.bool(forKey: ArkFileOnboardingView.completedDefaultsKey)
                    || forceOnboarding
            ) && (!arguments.contains("testing") || forceOnboarding) {
                isShowingOnboarding = true
            }
        }
        presentReadinessRequestIfNeeded()
    }

    private var packComparisonSheet: some View {
        NavigationStack {
            ArkFilePackComparisonView(
                catalog: contentCatalog,
                hasEssentialsAccess: hasEssentialsAccess,
                hasCompleteAccess: liteInstaller.hasSavedCompleteAccess,
                hasLocalPaidContent: hasLocalPaidContent,
                hasCurrentEssentialsStoreKitProof: liteInstaller.hasCurrentStoreKitProof(for: .lite),
                hasCurrentCompleteStoreKitProof: liteInstaller.hasCurrentStoreKitProof(for: .complete),
                hasResolvedCurrentStoreKitProof: liteInstaller.hasResolvedCurrentStoreKitProof,
                essentialsInstalledCount: packMetrics.installedEssentialsTitleCount,
                completeInstalledCount: completeOwnershipMetrics.installedTitleSlots,
                completeInstalledMapCount: completeOwnershipMetrics.installedMapCount,
                isBusy: liteInstaller.isBusy,
                isCheckingApplePurchases: liteInstaller.isCheckingApplePurchases,
                chooseEssentials: { handlePackComparisonAction(tier: .lite) },
                chooseComplete: { currentEssentialsProof in
                    handlePackComparisonAction(
                        tier: .complete,
                        currentEssentialsProof: currentEssentialsProof
                    )
                },
                manageDownloads: closeComparisonAndShowDownloads,
                restorePurchases: closeComparisonAndRestore,
                focus: mapPurchaseContext?.relativePath != nil ? .mapRegion : comparisonFocus,
                targetTitle: mapPurchaseContext?.regionName,
                isPurchasePending: liteInstaller.hasPendingStoreKitPurchase || liteInstaller.entitlementFailureAction == .pendingApproval
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        showPackComparison = false
                    }
                }
            }
        }
        .tint(Color.arkInteractiveForeground)
    }

    private var onboardingSheet: some View {
        ArkFileOnboardingView { destination in
            pendingOnboardingDestination = destination
            isShowingOnboarding = false
        }
    }

    private func onboardingDismissed() {
        UserDefaults.standard.set(true, forKey: ArkFileOnboardingView.completedDefaultsKey)
        handleCompletedOnboardingDestination()
    }

    private var essentialsSelectionSheet: some View {
        NavigationStack {
            ArkFileEssentialsSelectionReviewView(
                tier: .lite,
                confirmTitle: "Start Download",
                managementMode: liteInstaller.hasSavedLiteAccess,
                purpose: liteInstaller.hasSavedLiteAccess ? .downloadOwnedPack : .purchase,
                initiallyExcluded: liteInstaller.savedExcludedItemKeys(for: .lite),
                onConfirm: confirmEssentialsSelection,
                onCancel: cancelEssentialsSelection
            )
        }
    }

    private var completeSelectionSheet: some View {
        NavigationStack {
            ArkFileEssentialsSelectionReviewView(
                tier: .complete,
                confirmTitle: "Download Selected",
                managementMode: liteInstaller.hasSavedCompleteAccess,
                purpose: completeSelectionPurpose,
                initiallyExcluded: liteInstaller.savedExcludedItemKeys(for: .complete),
                onConfirm: confirmCompleteSelection,
                onCancel: cancelCompleteSelection
            )
        }
    }

    private var homeHeader: some View {
        topBar
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 18)
            .padding(.vertical, 6)
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .top)
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(1)
    }

    private var coreContent: some View {
        VStack(spacing: 0) {
            // In a detail-only iPad window this is the way back to the sidebar.
            if toggleSidebar != nil {
                homeHeader.background(Color.arkHorizon)
            }
            Group {
                ScrollView {
                    VStack(spacing: 0) {
                        if FeatureFlags.savedWeather {
                            ArkFileSavedWeatherHomeCard {
                                presentSceneRoute(.savedWeather, fallback: .savedWeather)
                            }
                            .overlay(alignment: .top) {
                                if toggleSidebar == nil { homeHeader }
                            }
                        } else if toggleSidebar == nil {
                            homeHeader.background(Color.arkHorizon)
                        }
                        VStack(alignment: .leading, spacing: 18) {
                            emergencySection
                            homeShortcuts
                            Divider()
                            if homePresentation.showsAcquisitionIntroduction {
                                acquisitionIntroduction
                            } else {
                                personalLibrarySummary
                            }
                            if readinessChecker.result.status == .needsAttention {
                                Button {
                                    sheet = .offlineReadiness(autoRunQuickCheck: false, requestID: nil)
                                } label: {
                                    Label("Review offline issues", systemImage: "exclamationmark.shield")
                                        .foregroundStyle(Color.arkEmergency).frame(minHeight: 48)
                                }
                                .accessibilityIdentifier("arkfile_home_offline_check")
                            }
                            continueReadingSection
                            homeExtras
                        }
                        .padding(.horizontal, horizontalSizeClass == .regular ? 28 : 18)
                        .padding(.top, 16)
                        .padding(.bottom, 42)
                        .frame(maxWidth: 1180, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .top)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .background(Color.arkAppBackground.ignoresSafeArea())
        .overlay(alignment: .top) {
            ArkFileHomeStatusBarShield()
        }
        .tint(Color.arkInteractiveForeground)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .bottomBar)
        .safeAreaInset(edge: .bottom) {
            Color.clear
                .frame(height: 112)
                .allowsHitTesting(false)
        }
        .task {
            await loadHome()
        }
        .sheet(isPresented: $isShowingOnboarding, onDismiss: onboardingDismissed) {
            onboardingSheet
        }
        .sheet(isPresented: $showPackComparison, onDismiss: comparisonDismissed) {
            packComparisonSheet
        }
        .sheet(isPresented: $showEssentialsSelectionReview) {
            essentialsSelectionSheet
        }
        .sheet(isPresented: $showCompleteSelectionReview) {
            completeSelectionSheet
        }
        .sheet(isPresented: $showEmergencyNumbers) {
            NavigationStack {
                ArkFileEmergencyNumbersView()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Done") {
                                showEmergencyNumbers = false
                            }
                            .fontWeight(.semibold)
                        }
                    }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $starterReview, onDismiss: refreshEmergencyPlan) { plan in
            ArkFileStarterPackReviewView(plan: plan)
        }
    }

    var body: some View {
        coreContent
        .onChange(of: scenePhase) { _, _ in
            updateDownloadRuntimeGuard()
        }
        .onChange(of: liteInstaller.state.phase) { _, newPhase in
            updateDownloadRuntimeGuard()
            Task {
                await readinessChecker.refreshCachedState()
            }
            if newPhase == .installed {
                updateChecker.revalidateLocally()
            }
        }
        .onChange(of: readinessCoordinator.presentationRequest?.id) { _, _ in
            presentReadinessRequestIfNeeded()
        }
        .onChange(of: onboardingRequest.wrappedValue, initial: true) { _, request in
            guard let request else { return }
            onboardingRequest.wrappedValue = nil
            pendingOnboardingDestination = request
            handleCompletedOnboardingDestination()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .arkFileOnboardingDestination)
        ) { notification in
            guard Device.current != .iPad,
                  let destination = notification.object as? ArkFileOnboardingDestination else {
                return
            }
            pendingOnboardingDestination = destination
            handleCompletedOnboardingDestination()
        }
        .onChange(of: contentLibrary.libraryCategories) { _, _ in
            refreshEmergencyPlan()
            Task { await readinessChecker.refreshCachedState() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .arkFileContentReleaseChanged)) { _ in
            contentCatalog = ArkFileContentReleaseProvider.shared.discoveryCatalog
            refreshEmergencyPlan()
            Task { await contentLibrary.refresh() }
        }
        .onDisappear {
            ArkFileDownloadRuntimeGuard.keepScreenAwake(false)
        }
        .arkFileRestoreOutcomePrompt(
            installer: liteInstaller,
            isAwaitingOutcome: $isAwaitingRestoreOutcome,
            chooseDownloads: chooseDownloadsAfterRestore,
            successActionTitle: restoreSuccessActionTitle,
            cancel: {
                pendingPackComparisonTierAfterRestore = nil
                mapPurchaseContext = nil
            }
        )
        .alert(
            "Purchase Status",
            isPresented: ArkFileInstallerAlertPresentation.binding(
                message: { liteInstaller.purchaseHelpMessage },
                isOwner: {
                    canPresentInstallerAlerts()
                        && starterReview == nil
                        && sheet?.ownsInstallerAlerts != true
                },
                dismiss: { liteInstaller.dismissPurchaseHelpMessage() }
            )
        ) {
            Button("OK", role: .cancel) {
                liteInstaller.dismissPurchaseHelpMessage()
            }
        } message: {
            Text(liteInstaller.purchaseHelpMessage ?? "")
        }
        .alert(
            "Download Could Not Start",
            isPresented: ArkFileInstallerAlertPresentation.binding(
                message: { liteInstaller.downloadFailureMessage },
                isOwner: {
                    canPresentInstallerAlerts()
                        && starterReview == nil
                        && sheet?.ownsInstallerAlerts != true
                },
                dismiss: { liteInstaller.dismissDownloadFailureMessage() }
            )
        ) {
            Button("OK", role: .cancel) {
                liteInstaller.dismissDownloadFailureMessage()
            }
        } message: {
            Text(liteInstaller.downloadFailureMessage ?? "")
        }
        .alert(
            "Could Not Open Content",
            isPresented: Binding(
                get: { previewOpenError != nil },
                set: { if !$0 { previewOpenError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(previewOpenError ?? "")
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .map:
                toolSheet {
                    ArkFileOfflineMapView(
                        contentRoot: contentLibrary.contentRoot
                    )
                    .navigationTitle("Map")
                    .navigationBarTitleDisplayMode(.inline)
                }
            case .preparedness:
                toolSheet {
                    ArkFilePreparednessToolkitView()
                }
            case .savedWeather:
                toolSheet {
                    ArkFileSavedWeatherView(
                        contentRoot: contentLibrary.contentRoot
                    )
                }
            case .survivalGuide(let target):
                toolSheet {
                    ArkFileSurvivalGuideView(
                        initialSectionID: target?.sectionID,
                        initialBlockID: target?.blockID
                    )
                }
            case .library:
                toolSheet {
                    ArkFileHomeLibrarySheet()
                }
            case .localSharing:
                toolSheet {
                    HotspotZimFilesSelection()
                }
            case .account:
                toolSheet {
                    ArkFileAccountSignInSheet(
                        accountSession: accountSession,
                        liteInstaller: liteInstaller,
                        accountEmail: $accountEmail,
                        accountPassword: $accountPassword,
                        restoreEssentials: { beginRestore() }
                    )
                }
            case .offlineReadiness(let autoRunQuickCheck, let requestID):
                toolSheet {
                    ArkFileOfflineReadinessView(
                        autoRunQuickCheck: autoRunQuickCheck,
                        presentationRequestID: requestID
                    )
                }
            }
        }
        .navigationDestination(item: $activeReaderDestination) { destination in
            ArkFileContentViewer(
                item: destination.item,
                initialBookmark: destination.bookmark,
                openContentItem: { targetItem, bookmark in
                    openContentItemFromViewer(targetItem, bookmark: bookmark)
                }
            )
            .id(destination.id)
        }
        .onReceive(NotificationCenter.default.publisher(for: .arkFileOpenMapLocation)) { _ in
            guard ArkFileAdaptiveNotificationRoutePolicy
                .embeddedViewHandles(
                    .arkFileOpenMapLocation,
                    device: Device.current
                ) else {
                return
            }
            isShowingOnboarding = false
            activeReaderDestination = nil
            DispatchQueue.main.async {
                presentSceneRoute(.map, fallback: .map)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .arkFileImportMapGPX)) { _ in
            guard ArkFileAdaptiveNotificationRoutePolicy
                .embeddedViewHandles(
                    .arkFileImportMapGPX,
                    device: Device.current
                ) else {
                return
            }
            isShowingOnboarding = false
            activeReaderDestination = nil
            DispatchQueue.main.async {
                presentSceneRoute(.map, fallback: .map)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .arkFileOpenContentDownloads)) { notification in
            guard ArkFileAdaptiveNotificationRoutePolicy
                .embeddedViewHandles(
                    .arkFileOpenContentDownloads,
                    device: Device.current
                ) else {
                return
            }
            activeReaderDestination = nil
            sheet = nil
            let target = notification.userInfo?["relativePath"] as? String
            DispatchQueue.main.async {
                presentContentDownloads(targetRelativePath: target)
            }
        }

    }

    @State private var unavailablePaths: Set<String> = []

    private func refreshEmergencyPlan() {
        if let release = ArkFileContentReleaseProvider.shared.snapshot.available?.release {
            unavailablePaths = Set(release.items.compactMap { item in
                item.availability != "available" || !release.isSupported(item)
                    ? ArkFileContentReleaseVerifier.canonicalPath(item.catalog.relativePath) : nil
            })
        } else { unavailablePaths = [] }
        emergencyPlan = ArkFileStarterPackPlan.currentPlans().first { $0.pack == .emergency }
    }

    private var hasDownloads: Bool {
        contentLibrary.allLibraryItems.contains { $0.isInstalled && !$0.isSampleContent && !$0.isBundledSampleAsset }
    }

    private var hasLibraryPurchase: Bool {
        hasEssentialsAccess || liteInstaller.hasSavedCompleteAccess
    }

    private var hasClassicTransfer: Bool {
        liteInstaller.state.phase.isBusy || liteInstaller.canCancelPausedDownloadRequest
            || liteInstaller.queuedDownloadCount > 0
    }

    private var libraryBrowseActions: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !hasDownloads && hasLibraryPurchase && !hasClassicTransfer &&
                !contentUpdates.canResume && !contentUpdates.isBusy && firstPaidDownloadAction == .chooseDownloads {
                if let plan = emergencyPlan, !plan.missingIDs.isEmpty {
                    let size = ByteCountFormatter.string(fromByteCount: plan.bytes(for: plan.missingIDs), countStyle: .file)
                    Button {
                        starterReview = ArkFileStarterPackPlan.currentPlans().first { $0.pack == .emergency }
                        if starterReview == nil { openLibrary() }
                    } label: {
                        Label("Emergency basics · \(size)", systemImage: "cross.case")
                            .font(.headline).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 40)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.arkPrimary)
                    .accessibilityHint("Review the titles and choose what to download.")
                    .accessibilityIdentifier("arkfile_home_emergency_basics")
                }
                Button("Open Library") { openLibrary() }
                    .frame(minHeight: 48).font(.body.weight(.semibold))
                    .accessibilityIdentifier("arkfile_home_browse_library")
            } else {
                Button { openLibrary() } label: {
                    Label("Open Library", systemImage: "books.vertical")
                        .font(.headline).foregroundStyle(Color.arkFoam)
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: 12))
                .tint(Color.arkPrimary)
                .accessibilityIdentifier("arkfile_home_browse_library")
            }
            if contentUpdates.isBusy || contentUpdates.canResume || hasClassicTransfer {
                let paused = contentUpdates.canResume || liteInstaller.canCancelPausedDownloadRequest
                Button { presentContentDownloads() } label: {
                    Label(paused ? "Paused · Resume in Downloads" : "View download progress",
                          systemImage: paused ? "pause.circle" : "arrow.down.circle")
                        .frame(minHeight: 48)
                }
                .accessibilityIdentifier("arkfile_home_current_download")
            } else if ownerNeedsRestore {
                Button("Restore Purchases") { beginRestore(tier: liteInstaller.hasSavedCompleteAccess ? .complete : .lite) }
                    .frame(minHeight: 48)
                    .disabled(liteInstaller.isBusy)
                    .accessibilityIdentifier("arkfile_home_restore_purchases")
            } else if !liteInstaller.hasSavedCompleteAccess && !blocksForAppleAccountCheck && !liteInstaller.isBusy {
                Button(hasEssentialsAccess ? "See what Full Library adds" : "See libraries and prices") {
                    presentPackComparison(focus: hasEssentialsAccess ? .tier(.complete) : .general)
                }
                .frame(minHeight: 48)
            }
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(Color.arkInteractiveForeground)
    }

    private var firstPaidDownloadAction: ArkFileHomeFirstDownloadAction {
        ArkFileHomeFirstDownloadAction.resolve(
            blocksForAppleAccountCheck: blocksForAppleAccountCheck,
            needsPurchaseRecovery: shouldUseRestoreForEssentialsAction,
            hasResolvedCurrentProof: liteInstaller.hasResolvedCurrentStoreKitProof,
            hasCurrentProof: liteInstaller.hasCurrentStoreKitProof(for: liteInstaller.hasSavedCompleteAccess ? .complete : .lite)
        )
    }

    private var ownerNeedsRestore: Bool {
        guard hasEssentialsAccess || liteInstaller.hasSavedCompleteAccess || hasLocalPaidContent else { return false }
        let tier: ArkFileContentTier = liteInstaller.hasSavedCompleteAccess ? .complete : .lite
        return !liteInstaller.hasAuthoritativeNoPurchase && liteInstaller.hasResolvedCurrentStoreKitProof
            && (shouldUseRestoreForEssentialsAction || !liteInstaller.hasCurrentStoreKitProof(for: tier))
    }

    private var libraryStatusTitle: String {
        if blocksForAppleAccountCheck { return "Checking your purchase…" }
        if ownerNeedsRestore || homePresentation.mode == .prospective { return "Saved on this device" }
        return homePresentation.heroTitle
    }

    private var libraryStatusDetail: String {
        if let journal = contentUpdates.journal, !journal.isTerminal,
           journal.request.selections.count > 1 {
            return "\(journal.completedItemIDs.count) of \(journal.request.selections.count) titles ready. Open completed titles in Library."
        }
        if contentUpdates.isBusy || hasClassicTransfer {
            return "Keep reading saved titles while you manage your downloads."
        }
        if blocksForAppleAccountCheck { return "You can still read saved titles offline." }
        if ownerNeedsRestore { return "Restore your purchase to download more. Your saved titles stay on this device." }
        if !hasLibraryPurchase { return "Open your downloaded titles offline." }
        if firstPaidDownloadAction != .chooseDownloads { return firstPaidDownloadAction.message }
        if !hasDownloads, let plan = emergencyPlan, !plan.missingIDs.isEmpty {
            return "Start with \(plan.missingIDs.count) titles on first aid, disaster response and safe water. You choose what to save."
        }
        let items = contentLibrary.allLibraryItems
        let ready = ArkFileHomePresentation.ownerDownloadSummary(items)
        let included = ArkFileBrowserDeviceContents.includedToDownload(items: items,
            unavailablePaths: unavailablePaths, input: lockedResolutionInput)
        return included > 0 && hasDownloads ? "\(ready) · \(included) more included" : ready
    }

    /// Keep purchase recovery and in-progress messages ahead of ownership.
    private var ownedLibraryName: String? {
        guard !blocksForAppleAccountCheck, !ownerNeedsRestore else { return nil }
        switch homePresentation.mode {
        case .prospective: return nil
        case .essentialsOwner: return "Essentials Library"
        case .completeOwner: return "Full Library"
        }
    }

    private var libraryStamp: some View {
        Image(liteInstaller.hasSavedCompleteAccess ? "ArkFilePurchaseComplete" : "ArkFilePurchaseEssentials")
            .resizable()
            .scaledToFit()
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .accessibilityHidden(true)
    }

    private var personalLibrarySummary: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .center, spacing: 12) {
                if !dynamicTypeSize.isAccessibilitySize && ownedLibraryName != nil {
                    libraryStamp
                }
                VStack(alignment: .leading, spacing: 3) {
                    if ownedLibraryName != nil {
                        Text("You own")
                            .textCase(.uppercase)
                            .tracking(1.3)
                            .font(.caption2.bold())
                            .foregroundStyle(Color.arkEmber)
                    }
                    Text(ownedLibraryName ?? libraryStatusTitle)
                        .font(.system(.title2, design: .serif, weight: .bold))
                        .foregroundStyle(Color.arkTextPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(libraryStatusDetail)
                        .font(.subheadline)
                        .foregroundStyle(Color.arkTextMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(homePresentation.heroAccessibilityIdentifier)
                if !dynamicTypeSize.isAccessibilitySize {
                    ArkFileHorizonWaves()
                        .foregroundStyle(Color.arkEmber)
                        .frame(width: 40, height: 8)
                        .accessibilityHidden(true)
                }
            }
            libraryBrowseActions
        }
    }

    private var topBar: some View {
        HStack(spacing: 5) {
            Image(Brand.loadingLogoImage)
                .resizable()
                .scaledToFit()
                .frame(width: 39, height: 39)
                .clipShape(Circle())
                .padding(.trailing, 4)
                .accessibilityHidden(true)
            Text("ArkFile")
                .font(.system(.title, design: .serif, weight: .bold))
                .foregroundStyle(Color.arkFoam)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("arkfile_home_root")
            Spacer(minLength: 0)
            Button {
                openLibrary(focusSearch: true)
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.headline)
                    .foregroundStyle(Color.arkFoam)
                    .frame(width: 48, height: 48)
                    .contentShape(Circle())
            }
            .accessibilityLabel("Search for help, titles or maps")
            .accessibilityIdentifier("arkfile_home_find_title")
            if let toggleSidebar {
                Button(action: toggleSidebar) {
                    Image(systemName: "sidebar.left")
                        .font(.headline)
                        .foregroundStyle(Color.arkFoam)
                        .frame(width: 48, height: 48)
                        .contentShape(Circle())
                }
                .accessibilityLabel("Show or Hide Sidebar")
                .accessibilityIdentifier(
                    "arkfile_ipad_sidebar_toggle"
                )
            }
            if showsSettingsButton {
                Button(action: showSettings) {
                    Image(systemName: "gearshape")
                        .font(.headline)
                        .foregroundStyle(Color.arkFoam)
                        .frame(width: 48, height: 48)
                        .contentShape(Circle())
                }
                .accessibilityLabel(Text(LocalString.common_tab_menu_settings))
                .accessibilityIdentifier("arkfile_home_settings_action")
            }
        }
    }

    private var acquisitionIntroduction: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 13) {
                if dynamicTypeSize < .xxLarge && !shouldUseRestoreForEssentialsAction {
                    libraryStamp
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(shouldUseRestoreForEssentialsAction ? "Check your purchase" : homePresentation.heroTitle)
                        .font(.system(.title2, design: .serif, weight: .bold))
                        .foregroundStyle(Color.arkTextPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(homePresentation.heroAccessibilityIdentifier)
                    Text(shouldUseRestoreForEssentialsAction ? purchaseRecoveryMessage : homePresentation.heroCopy)
                        .font(.subheadline)
                        .foregroundStyle(Color.arkTextMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button {
                if shouldUseRestoreForEssentialsAction {
                    beginRestore()
                } else {
                    presentGeneralPackComparison()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(shouldUseRestoreForEssentialsAction ? "Check Purchase Status" : "See libraries and prices")
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "arrow.right").accessibilityHidden(true)
                }
                .font(.headline)
                .foregroundStyle(Color.arkFoam)
                .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 12))
            .tint(Color.arkPrimary)
            .disabled(shouldUseRestoreForEssentialsAction && liteInstaller.isBusy)
            .accessibilityIdentifier(shouldUseRestoreForEssentialsAction ? "arkfile_home_check_purchase" : "arkfile_home_see_prices")
            ViewThatFits(in: .horizontal) {
                HStack {
                    browseAllLibraryButton
                    Spacer(minLength: 10)
                    sampleTitlesButton
                }
                VStack(alignment: .leading, spacing: 2) {
                    browseAllLibraryButton
                    sampleTitlesButton
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.arkInteractiveForeground)
            .buttonStyle(.plain)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("arkfile_included_samples_section")
        }
    }

    private var sampleTitlesButton: some View {
        Button(action: showIncludedSamples) {
            Label("5 samples", systemImage: "book")
                .frame(minHeight: 48)
        }
        .accessibilityLabel("Explore five free sample titles")
        .accessibilityIdentifier("arkfile_included_samples_action")
    }

    private var purchaseRecoveryMessage: String {
        if liteInstaller.entitlementFailureAction == .pendingApproval
            || liteInstaller.state.errorMessage?.localizedCaseInsensitiveContains("purchase is pending") == true {
            return "Apple is waiting for approval. You don’t need to buy again. Check the status after approval."
        }
        return "Check this Apple Account to recover your purchase. You won’t be charged again, and nothing downloads automatically."
    }

    private var browseAllLibraryButton: some View {
        Button(action: browseAllLibrary) {
            Label("Open Library", systemImage: "books.vertical")
                .frame(minHeight: 48)
        }
        .accessibilityIdentifier("arkfile_home_browse_library")
    }

    private var homeShortcuts: some View {
        let stacked = dynamicTypeSize >= .xxLarge
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 5))
        return layout {
            homeShortcut("Survival Guide", symbol: "book.closed", id: "guide") {
                presentSceneRoute(.survivalGuide(sectionID: nil, blockID: nil), fallback: .survivalGuide(nil))
            }
            homeShortcut("Tools", symbol: "checklist", id: "tools") {
                presentSceneRoute(.preparedness(selectedView: nil), fallback: .preparedness)
            }
            homeShortcut("Map", symbol: "map", id: "map") {
                presentSceneRoute(.map, fallback: .map)
            }
        }
        .background(Color.arkPrimary.opacity(0.065), in: RoundedRectangle(cornerRadius: 14))
    }

    private func homeShortcut(_ title: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        let stacked = dynamicTypeSize >= .xxLarge
        let layout = stacked ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 4))
        return Button(action: action) {
            layout {
                Image(systemName: symbol).font(.title3.weight(.medium)).accessibilityHidden(true)
                Text(id == "tools" ? (stacked ? "Tools & calculators" : "Tools &\ncalculators") : title)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(stacked ? .leading : .center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Color.arkInteractiveForeground)
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity, minHeight: stacked ? 54 : 76, alignment: stacked ? .leading : .center)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("arkfile_home_\(id)_action")
    }

    private var homeExtras: some View {
        VStack(alignment: .leading, spacing: 4) {
            Divider()
            Button { presentSceneRoute(.localSharing, fallback: .localSharing) } label: {
                Label("Local Sharing", systemImage: "wifi").frame(minHeight: 48)
            }
            if FeatureFlags.arkFileUnifiedAccountUI {
                Button { sheet = .account } label: {
                    Label("Account", systemImage: "person.crop.circle").frame(minHeight: 48)
                }
            }
        }.foregroundStyle(Color.arkInteractiveForeground)
    }

    /// Wraps tool sheets in a NavigationStack with an explicit Done button, so
    /// dismissal never depends on discovering the swipe-down gesture.
    private func toolSheet<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") {
                            sheet = nil
                        }
                        .fontWeight(.semibold)
                    }
                }
        }
        .tint(Color.arkInteractiveForeground)
    }

    private var emergencySection: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "cross.fill")
                    .font(.caption.bold())
                    .foregroundStyle(Color.arkAppSurface)
                    .frame(width: 21, height: 21)
                    .background(Color.arkEmergency, in: RoundedRectangle(cornerRadius: 5))
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .accessibilityHidden(true)
                Text("Emergency")
                    .font(.system(.title3, design: .serif, weight: .bold))
                    .foregroundStyle(Color.arkTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("arkfile_home_emergency")
                Spacer(minLength: 4)
                if dynamicTypeSize <= .xLarge {
                    Text("Works offline")
                        .font(.footnote)
                        .foregroundStyle(Color.arkTextMuted)
                }
            }
            LazyVGrid(
                columns: ArkFileEmergencyChipGrid.columns(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize),
                spacing: ArkFileEmergencyChipGrid.chipSpacing
            ) {
                emergencyButton("heart.text.square", "CPR") {
                    openGuide(blockID: "medical-cpr")
                }
                emergencyButton("lungs.fill", "Choking") {
                    openGuide(blockID: "medical-choking")
                }
                emergencyButton("bandage.fill", "Bleeding") {
                    openGuide(blockID: "medical-bleeding")
                }
                emergencyButton("waveform.path.ecg", "Heart Attack") {
                    openGuide(blockID: "medical-heart-attack")
                }
                emergencyButton("brain.head.profile", "Stroke") {
                    openGuide(blockID: "medical-stroke")
                }
                emergencyButton("phone.fill", "Phone numbers") {
                    showEmergencyNumbers = true
                }
                .accessibilityLabel("Emergency phone numbers")
            }
            .background(Color.arkAppBorder)
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13).strokeBorder(Color.arkAppBorder)
                    .allowsHitTesting(false)
            }
        }
    }

    private func openGuide(blockID: String) {
        presentSceneRoute(
            .survivalGuide(sectionID: nil, blockID: blockID),
            fallback: .survivalGuide(
                ArkFileSurvivalGuideTarget(blockID: blockID)
            )
        )
    }

    private func emergencyButton(
        _ systemImage: String,
        _ title: String,
        action: @escaping () -> Void
    ) -> some View {
        let large = dynamicTypeSize.isAccessibilitySize
        let layout = large ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 5))
        return Button(action: action) {
            layout {
                Image(systemName: systemImage)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(Color.arkEmergency)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(large ? .leading : .center)
            }
            .foregroundStyle(Color.arkTextPrimary)
            .padding(.horizontal, large ? 14 : 2)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(Color.arkAppSurface)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private var continueReadingSection: some View {
        let availableEntries = readingHistory.availableEntries(in: contentLibrary.allItems)
        if !availableEntries.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Button {
                    readingCollapsed.toggle()
                } label: {
                    HStack {
                        Text("Continue Reading").font(.title3.bold())
                        Spacer()
                        Text(readingCollapsed ? "Show" : "Hide")
                        Image(systemName: readingCollapsed ? "chevron.down" : "chevron.up")
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Continue Reading")
                .accessibilityAddTraits(.isHeader)
                .accessibilityHint(readingCollapsed ? "Show recent titles" : "Hide recent titles")
                .accessibilityValue(readingCollapsed ? "Collapsed" : "Expanded")
                .accessibilityIdentifier("arkfile_continue_reading_toggle")
                if !readingCollapsed {
                    ForEach(availableEntries.prefix(2)) { entry in
                        let reading = ArkFileHomeReadingPresentation.make(
                            articleTitle: entry.articleTitle,
                            fileName: entry.fileName,
                            relativePath: entry.relativePath,
                            contentType: entry.contentType,
                            pageNumber: entry.pageNumber
                        )
                        HStack(spacing: 4) {
                            Button {
                                openBookmark(entry)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: continueReadingIcon(for: entry.contentType))
                                        .font(.headline)
                                        .foregroundStyle(Color.arkInteractiveForeground)
                                        .frame(width: 36, height: 36)
                                        .background(Color.arkPrimary.opacity(0.10))
                                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(reading.title)
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundStyle(Color.arkTextPrimary)
                                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                                            .fixedSize(horizontal: false, vertical: true)
                                        if let subtitle = reading.subtitle {
                                            Text(subtitle)
                                                .font(.caption2)
                                                .foregroundStyle(Color.arkTextMuted)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer(minLength: 8)
                                    Image(systemName: "arrow.forward.circle")
                                        .foregroundStyle(Color.arkTextMuted)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.arkAppSurface)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color.arkAppBorder, lineWidth: 1)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Continue reading \(reading.title)")
                            Menu {
                                Button("Remove from Continue Reading", role: .destructive) {
                                    readingHistory.remove(relativePath: entry.relativePath)
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("Options for \(reading.title)")
                        }
                    }
                    Button("Clear list…") { confirmClearReading = true }
                        .frame(minHeight: 44)
                        .alert("Clear Continue Reading?", isPresented: $confirmClearReading) {
                            Button("Clear list", role: .destructive) { readingHistory.clear() }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("This clears saved reading places from Continue Reading. Your bookmarks and downloaded titles stay on this device.")
                        }
                }
            }
        }
    }

    private func continueReadingIcon(for type: ArkFileLocalContentType) -> String {
        switch type {
        case .zim: "text.book.closed"
        case .pdf: "doc.richtext"
        case .html, .htmlBook: "book"
        case .image: "photo"
        case .map: "map"
        }
    }

    private var shouldUseRestoreForEssentialsAction: Bool {
        liteInstaller.hasPendingStoreKitPurchase || liteInstaller.hasTransientPurchaseStatus
    }

    private var hasEssentialsAccess: Bool {
        liteInstaller.hasSavedLiteAccess
    }

    private var homePresentation: ArkFileHomePresentation {
        ArkFileHomePresentation.resolve(
            hasEssentialsAccess: hasEssentialsAccess,
            hasCompleteAccess: liteInstaller.hasSavedCompleteAccess,
            hasLocalPaidContent: hasLocalPaidContent
        )
    }

    private var installedEssentialsTitleCount: Int {
        packMetrics.installedEssentialsTitleCount
    }

    private var packMetrics: ArkFileHomePackCardMetrics {
        ArkFileHomePackCardMetrics.make(items: contentLibrary.allLibraryItems)
    }

    private var completeOwnershipMetrics: ArkFileCompleteOwnershipMetrics {
        ArkFileCompleteOwnershipMetrics.make(
            catalog: contentCatalog,
            libraryItems: contentLibrary.allLibraryItems
        )
    }

    private var activeInstallNeedsRepair: Bool {
        liteInstaller.needsLiteRepair
            || ArkFileLocalContentLibrary.installedCatalogNeedsRepair(
                phase: liteInstaller.state.phase,
                installedCount: contentLibrary.installedCatalogItemCount,
                expectedCount: contentLibrary.expectedEssentialsItemCount,
                allowsDeveloperFixtureCatalog: Brand.allowsDeveloperFixtureCatalog
            )
    }

    private var essentialsInstallNeedsRepair: Bool {
        ArkFileContentPackInstaller.isActiveDownloadTier(
            .lite,
            activeTier: liteInstaller.state.tier
        ) && activeInstallNeedsRepair
    }

    private var completeInstallNeedsRepair: Bool {
        ArkFileContentPackInstaller.isActiveDownloadTier(
            .complete,
            activeTier: liteInstaller.state.tier
        ) && activeInstallNeedsRepair
    }

    private func presentReadinessRequestIfNeeded() {
        guard let request = readinessCoordinator.presentationRequest else { return }
        if isShowingOnboarding || sheet != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                presentReadinessRequestIfNeeded()
            }
            return
        }
        activeReaderDestination = nil
        sheet = .offlineReadiness(
            autoRunQuickCheck: request.autoRunQuickCheck,
            requestID: request.id
        )
    }

    private var lockedResolutionInput: ArkFileLockedContentResolutionInput {
        ArkFileLockedContentResolutionInput(
            installer: liteInstaller,
            hasAuthoritativeNoPurchase: liteInstaller.hasAuthoritativeNoPurchase,
            hasEssentialsAccess: hasEssentialsAccess,
            essentialsInstallNeedsRepair: essentialsInstallNeedsRepair,
            completeInstallNeedsRepair: completeInstallNeedsRepair
        )
    }

    private func openPreviewZim(
        _ item: ArkFileLocalContentItem,
        continuing readerOpenIntent: ArkFileReaderOpenIntent
    ) async {
        openingPreviewItemID = item.id
        defer {
            if ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) {
                openingPreviewItemID = nil
            }
        }
        guard let fileID = await LibraryOperations.openFileID(url: item.url) else {
            if ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) {
                previewOpenError = "ArkFile could not register \(item.displayName) as readable content."
            }
            return
        }
        guard ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) else { return }
        guard await ZimFileService.shared.openArchive(zimFileID: fileID) != nil else {
            if ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) {
                previewOpenError = "ArkFile could not open the current local copy of \(item.displayName)."
            }
            return
        }
        guard ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) else { return }
        guard let mainPageURL = await ZimFileService.shared.getMainPageURL(zimFileID: fileID) else {
            if ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) {
                previewOpenError = "ArkFile opened \(item.displayName), but could not find its main page."
            }
            return
        }
        NotificationCenter.openURL(mainPageURL, continuing: readerOpenIntent)
    }

    private func openBookmark(_ bookmark: ArkFileContentBookmark) {
        openingPreviewItemID = nil
        guard let item = ArkFileSavedContentIdentity.item(for: bookmark, in: contentLibrary.allItems) else {
            previewOpenError = "\(bookmark.fileName) is not currently downloaded. Your saved place is kept. Find the title in Library to download it again."
            return
        }
        if let openSceneContent {
            openSceneContent(item, bookmark)
            return
        }
        let readerOpenIntent =
            ArkFileReaderOpenIntentCoordinator.shared
                .beginForCurrentReader()
        guard item.type == .zim else {
            activeReaderDestination = ArkFileContentReaderDestination(item: item, bookmark: bookmark)
            return
        }
        Task {
            openingPreviewItemID = item.id
            defer {
                if ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) {
                    openingPreviewItemID = nil
                }
            }
            switch await ArkFileSavedZIMResolver.resolve(bookmark: bookmark, item: item) {
            case .success(let destination):
                NotificationCenter.openURL(destination.url, continuing: readerOpenIntent)
            case .failure(let failure):
                guard ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) else {
                    return
                }
                previewOpenError = failure.message(itemName: item.displayName)
            }
        }
    }

    private func openContentItemFromViewer(
        _ item: ArkFileLocalContentItem,
        bookmark: ArkFileContentBookmark?
    ) {
        openingPreviewItemID = nil
        activeReaderDestination = nil
        if let openSceneContent {
            openSceneContent(item, bookmark)
            return
        }
        let readerOpenIntent =
            ArkFileReaderOpenIntentCoordinator.shared
                .beginForCurrentReader()
        guard item.type == .zim else {
            activeReaderDestination = ArkFileContentReaderDestination(item: item, bookmark: bookmark)
            return
        }
        if let bookmark {
            openBookmark(bookmark)
        } else {
            Task { await openPreviewZim(item, continuing: readerOpenIntent) }
        }
    }

    private func presentGeneralPackComparison() {
        presentPackComparison(focus: .general)
    }

    private func presentPackComparison(focus: ArkFilePackComparisonFocus) {
        mapPurchaseContext = nil
        comparisonFocus = focus
        showPackComparison = true
    }

    private func comparisonDismissed() {
        comparisonFocus = .general
        let returnContext = preservesMapContextAfterComparison ? nil : mapPurchaseContext
        if !preservesMapContextAfterComparison { mapPurchaseContext = nil }
        preservesMapContextAfterComparison = false
        guard let returnContext else { return }
        DispatchQueue.main.async {
            NotificationCenter.default.post(
                name: .arkFileOpenMapRegion,
                object: nil,
                userInfo: [
                    "relativePath": returnContext.relativePath ?? "",
                    "showDownloads": returnContext.showDownloadsOnReturn
                ]
            )
        }
    }

    private func closeComparisonAndShowDownloads() {
        let mapContext = mapPurchaseContext
        mapPurchaseContext = nil
        showPackComparison = false
        DispatchQueue.main.async {
            if let mapContext {
                NotificationCenter.default.post(name: .arkFileOpenMapRegion, object: nil,
                    userInfo: ["relativePath": mapContext.relativePath ?? "", "showDownloads": true])
            } else {
                openLibrary()
            }
        }
    }

    private func closeComparisonAndRestore() {
        preservesMapContextAfterComparison = true
        showPackComparison = false
        pendingPackComparisonTierAfterRestore = nil
        DispatchQueue.main.async { beginRestore() }
    }

    private func confirmEssentialsSelection(_ result: ArkFilePackSelectionResult) {
        showEssentialsSelectionReview = false
        liteInstaller.includeItemsAndDownload(
            keys: result.selectedMissingItemKeys.sorted(),
            tier: .lite
        )
    }

    private func cancelEssentialsSelection() {
        showEssentialsSelectionReview = false
    }

    private var completeSelectionPurpose: ArkFilePackSelectionPurpose {
        if liteInstaller.hasSavedCompleteAccess { return .downloadOwnedPack }
        return hasEssentialsAccess ? .upgradeFromEssentials : .purchase
    }

    private func confirmCompleteSelection(_ result: ArkFilePackSelectionResult) {
        showCompleteSelectionReview = false
        liteInstaller.includeItemsAndDownload(
            keys: result.selectedMissingItemKeys.sorted(),
            tier: .complete
        )
    }

    private func cancelCompleteSelection() {
        showCompleteSelectionReview = false
    }

    private func handlePackComparisonAction(
        tier: ArkFileContentTier,
        currentEssentialsProof: Bool? = nil
    ) {
        let action = ArkFilePackComparisonActionResolver.resolve(
            tier: tier,
            hasEssentialsAccess: hasEssentialsAccess,
            hasCompleteAccess: liteInstaller.hasSavedCompleteAccess,
            hasResolvedCurrentStoreKitProof: liteInstaller.hasResolvedCurrentStoreKitProof,
            hasCurrentEssentialsStoreKitProof: currentEssentialsProof
                ?? liteInstaller.hasCurrentStoreKitProof(for: .lite),
            hasCurrentCompleteStoreKitProof: liteInstaller.hasCurrentStoreKitProof(for: .complete)
        )
        if action == .manageDownloads {
            closeComparisonAndShowDownloads()
            return
        }
        preservesMapContextAfterComparison = true
        showPackComparison = false
        DispatchQueue.main.async {
            switch action {
            case .restorePurchases:
                if tier == .complete {
                    self.beginRestoreForCompletePurchase()
                } else {
                    self.beginRestore()
                }
            case .manageDownloads:
                self.presentContentDownloads()
            case .purchase(let purchaseTier):
                self.beginPurchaseWithoutDownload(tier: purchaseTier)
            }
        }
    }

    private func beginPurchaseWithoutDownload(tier: ArkFileContentTier) {
        if liteInstaller.purchasePackWithoutDownload(tier: tier) {
            isAwaitingRestoreOutcome = true
        }
    }

    private func updateDownloadRuntimeGuard() {
        ArkFileDownloadRuntimeGuard.keepScreenAwake(
            scenePhase == .active && liteInstaller.canPauseLiteDownload
        )
    }

    private func presentContentDownloads(targetRelativePath: String? = nil) {
        if let navigateScene {
            navigateScene(
                .downloads(relativePath: targetRelativePath)
            )
            return
        }
        NotificationCenter.default.post(name: .arkFileOpenContentDownloads,
            object: nil, userInfo: ["relativePath": targetRelativePath ?? ""])
    }

    private func presentSceneRoute(
        _ route: ArkFileSceneRoute,
        fallback: ArkFileHomeSheet
    ) {
        if let navigateScene {
            navigateScene(route)
        } else if route == .map {
            NotificationCenter.default.post(name: .arkFileOpenMapRegion,
                object: nil, userInfo: ["showDownloads": false])
        } else if route == .library {
            openLibrary()
        } else {
            sheet = fallback
        }
    }

    private func showIncludedSamples() { openLibrary(filter: .includedSamples) }

    private func browseAllLibrary() { openLibrary() }

    private func openLibrary(filter: ArkFileLibraryFilter = .allContent, focusSearch: Bool = false) {
        libraryScene?.begin(filter: filter, focusSearch: focusSearch)
        if let navigateScene {
            navigateScene(.library)
        } else {
            NotificationCenter.default.post(name: .arkFileOpenContentDownloads, object: nil,
                                             userInfo: ["showLibrary": true])
        }
    }

    private func handleCompletedOnboardingDestination() {
        guard let destination = pendingOnboardingDestination else { return }
        pendingOnboardingDestination = nil
        DispatchQueue.main.async {
            switch destination {
            case .home:
                break
            case .includedSamples:
                showIncludedSamples()
            case .packs:
                presentGeneralPackComparison()
            case .restore:
                beginRestore()
            }
        }
    }

    private func beginRestore(tier: ArkFileContentTier? = nil) {
        if startRestore(tier: tier) {
            pendingPackComparisonTierAfterRestore = nil
        }
    }

    private func beginRestoreForCompletePurchase() {
        if startRestore(tier: nil) {
            pendingPackComparisonTierAfterRestore = .complete
        }
    }

    @discardableResult
    private func startRestore(tier: ArkFileContentTier?) -> Bool {
        let didStart: Bool
        if let tier {
            if tier == .complete {
                didStart = liteInstaller.restoreComplete()
            } else {
                didStart = liteInstaller.restoreOwnedPacks()
            }
        } else {
            didStart = liteInstaller.restoreOwnedPacks()
        }
        if didStart {
            isAwaitingRestoreOutcome = true
        }
        return didStart
    }

    private func chooseDownloadsAfterRestore(outcome: ArkFileContentRestoreOutcome) {
        let continuation = ArkFilePostRestoreContinuation.resolve(
            restoredTier: outcome.tier,
            requestedTier: outcome.requestedTier,
            pendingPurchaseTier: pendingPackComparisonTierAfterRestore
        )
        pendingPackComparisonTierAfterRestore = nil
        DispatchQueue.main.async {
            if let context = mapPurchaseContext,
               continuation != .continueCompletePurchase {
                mapPurchaseContext = nil
                NotificationCenter.default.post(name: .arkFileOpenMapRegion, object: nil,
                    userInfo: ["relativePath": context.relativePath ?? "", "showDownloads": true])
                return
            }
            switch continuation {
            case .chooseDownloads(.complete):
                showCompleteSelectionReview = true
            case .chooseDownloads:
                showEssentialsSelectionReview = true
            case .continueCompletePurchase:
                showPackComparison = true
            }
        }
    }

    private var restoreSuccessActionTitle: String {
        pendingPackComparisonTierAfterRestore == .complete
            ? "Review Upgrade Price"
            : (mapPurchaseContext != nil ? "Choose Map Downloads" : "Choose Downloads")
    }

}

struct ArkFileSurvivalGuideTarget {
    var sectionID: String?
    var blockID: String?
}

enum ArkFileHomeSheet: Identifiable {
    case map
    case preparedness
    case savedWeather
    case survivalGuide(ArkFileSurvivalGuideTarget?)
    case library
    case account
    case localSharing
    case offlineReadiness(autoRunQuickCheck: Bool, requestID: UUID?)

    var ownsInstallerAlerts: Bool {
        if case .library = self { return true }
        return false
    }

    var id: String {
        switch self {
        case .map:
            "map"
        case .preparedness:
            "preparedness"
        case .savedWeather:
            "saved-weather"
        case .survivalGuide(let target):
            "survival-guide-\(target?.blockID ?? target?.sectionID ?? "top")"
        case .library:
            "library"
        case .account:
            "account"
        case .localSharing:
            "local-sharing"
        case .offlineReadiness(let autoRunQuickCheck, let requestID):
            "offline-readiness-\(autoRunQuickCheck ? "auto" : "manual")-\(requestID?.uuidString ?? "direct")"
        }
    }
}

enum ArkFileInstallerAlertPresentation {
    /// A parent must neither present nor clear an alert owned by its library
    /// sheet. SwiftUI may reset the parent's binding as presentations change.
    @MainActor
    static func binding(
        message: @escaping @MainActor @Sendable () -> String?,
        isOwner: @escaping @MainActor @Sendable () -> Bool,
        dismiss: @escaping @MainActor @Sendable () -> Void
    ) -> Binding<Bool> {
        Binding(
            get: { isOwner() && message() != nil },
            set: { isPresented in
                guard !isPresented, isOwner() else { return }
                dismiss()
            }
        )
    }
}

private struct ArkFileHeroBackgroundImage: View {
    var body: some View {
        Image("ArkFileBackground")
            .resizable()
            .scaledToFill()
            .clipped()
            .accessibilityHidden(true)
    }
}

private struct ArkFileHomeStatusBarShield: View {
    var body: some View {
        GeometryReader { proxy in
            Color.arkAppBackground
                .frame(height: max(proxy.safeAreaInsets.top, 0))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea(edges: .top)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ArkFileHomeLibrarySheet: View {
    var body: some View {
#if os(iOS)
        ArkFileLibraryDashboard(load: nil)
#else
        Message(text: "ArkFile local content is available in the iOS and iPadOS app.")
#endif
    }
}

private enum ArkFileAccountAuthMode: String, CaseIterable, Identifiable {
    case signIn
    case createAccount

    var id: String { rawValue }

    var title: String {
        switch self {
        case .signIn:
            LocalString.arkfile_account_mode_sign_in
        case .createAccount:
            LocalString.arkfile_account_mode_create_account
        }
    }
}

struct ArkFileAccountSignInSheet: View {
    @ObservedObject var accountSession: ArkFileAccountSession
    @ObservedObject var liteInstaller: ArkFileContentPackInstaller = .shared
    @Binding var accountEmail: String
    @Binding var accountPassword: String
    var restoreEssentials: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var authMode: ArkFileAccountAuthMode = .signIn

    var body: some View {
        Form {
            if !FeatureFlags.arkFileUnifiedAccountUI {
                splitPurchaseInfo
            } else if accountSession.isSignedIn {
                Section {
                    Label(
                        accountSession.hasPurchased
                        ? LocalString.arkfile_account_status_unlocked
                        : LocalString.arkfile_account_status_signed_in,
                        systemImage: accountSession.hasPurchased ? "checkmark.seal.fill" : "person.crop.circle"
                    )
                    .foregroundStyle(accountSession.hasPurchased ? Color.arkPrimaryHover : Color.arkPrimary)
                    if let email = accountSession.user?.email {
                        Text(email)
                            .foregroundStyle(Color.arkTextMuted)
                    }
                }

                Section {
                    Button(LocalString.arkfile_account_button_sign_out, role: .destructive) {
                        accountSession.signOut()
                        liteInstaller.clearTransientPurchaseStatus()
                        dismiss()
                    }
                }

                Section("Account Info") {
                    if accountSession.hasPurchased {
                        Text("ArkFile account access is available for desktop purchases. ArkFile Essentials Library and Full Library purchases are restored through Apple.")
                            .foregroundStyle(.secondary)
                        if let arkFileURL = URL(string: Brand.arkFileSiteURL) {
                            Link(destination: arkFileURL) {
                                Label("Learn more at thearkfile.com", systemImage: "safari")
                            }
                        }
                    } else {
                        Text("ArkFile account access is available for desktop purchases. ArkFile Essentials Library and Full Library purchases are bought or restored through Apple.")
                            .foregroundStyle(.secondary)

                        if Bundle.main.usesSandboxAppStoreReceipt {
                            Text("TestFlight note: creating a Sandbox Apple Account in App Store Connect does not switch this device to it. If Apple shows the wrong Apple Account, cancel, sign out under Media & Purchases, then sign in under Settings > Developer > Sandbox Apple Account. Clear that sandbox tester's purchase history before testing a fresh purchase.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Button {
                            dismiss()
                            restoreEssentials()
                        } label: {
                            Label(LocalString.arkfile_lite_button_restore, systemImage: "arrow.clockwise")
                        }
                        .disabled(liteInstaller.isBusy)
                    }

                    Button {
                        contactSupport()
                    } label: {
                        Label("Contact Support", systemImage: "envelope")
                    }

                    if (accountSession.isSignedIn || liteInstaller.state.phase.isBusy),
                       let statusText = liteInstaller.statusText {
                        Text(statusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Picker(LocalString.arkfile_account_picker_action, selection: $authMode) {
                    ForEach(ArkFileAccountAuthMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Section {
                    Text(authMode == .signIn
                         ? LocalString.arkfile_account_prompt
                         : LocalString.arkfile_account_prompt_create)
                        .foregroundStyle(.secondary)
                    TextField(LocalString.arkfile_account_field_email, text: $accountEmail)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField(LocalString.arkfile_account_field_password, text: $accountPassword)
                        .textContentType(authMode == .signIn ? .password : .newPassword)
                    if authMode == .createAccount {
                        Text(LocalString.arkfile_account_help_password_minimum)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Button {
                        Task {
                            switch authMode {
                            case .signIn:
                                await accountSession.signIn(email: accountEmail, password: accountPassword)
                            case .createAccount:
                                await accountSession.createAccount(email: accountEmail, password: accountPassword)
                            }
                            if accountSession.isSignedIn {
                                liteInstaller.clearTransientPurchaseStatus()
                                dismiss()
                            }
                        }
                    } label: {
                        Label(
                            accountButtonTitle,
                            systemImage: "person.crop.circle.badge.checkmark"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .disabled(accountSession.isBusy || accountEmail.isEmpty || accountPassword.isEmpty)

                    if let error = accountSession.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
        }
        .navigationTitle(FeatureFlags.arkFileUnifiedAccountUI ? "Account" : "Apple Purchases")
        .navigationBarTitleDisplayMode(.inline)
        .tint(Color.arkPrimary)
    }

    private var splitPurchaseInfo: some View {
        Group {
            Section {
                Text("Buy or restore your library with your Apple Account. You can use ArkFile without creating an account.")
                    .foregroundStyle(.secondary)
            }

            if accountSession.isSignedIn {
                Section {
                    if let email = accountSession.user?.email {
                        Label(email, systemImage: "person.crop.circle")
                            .foregroundStyle(Color.arkTextMuted)
                    }
                    Button(LocalString.arkfile_account_button_sign_out, role: .destructive) {
                        accountSession.signOut()
                        liteInstaller.clearTransientPurchaseStatus()
                        dismiss()
                    }
                } footer: {
                    Text("ArkFile accounts are for desktop purchases. Restore your iOS library through Apple.")
                }
            }

            Section {
                Button {
                    dismiss()
                    restoreEssentials()
                } label: {
                    Label(LocalString.arkfile_lite_button_restore, systemImage: "arrow.clockwise")
                }
                .disabled(liteInstaller.isBusy)

                Button {
                    contactSupport()
                } label: {
                    Label("Contact Support", systemImage: "envelope")
                }
            }

            if let statusText = liteInstaller.statusText {
                Section {
                    Text(statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var accountButtonTitle: String {
        switch (authMode, accountSession.isBusy) {
        case (.signIn, true):
            LocalString.arkfile_account_button_signing_in
        case (.signIn, false):
            LocalString.arkfile_account_button_sign_in
        case (.createAccount, true):
            LocalString.arkfile_account_button_creating_account
        case (.createAccount, false):
            LocalString.arkfile_account_button_create_account
        }
    }

    private func contactSupport() {
        let body = """
        ArkFile account: \(accountSession.user?.email ?? "not signed in")

        What happened:

        """
        guard let subject = "ArkFile Account Help".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let encodedBody = body.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "mailto:\(Brand.feedbackEmail)?subject=\(subject)&body=\(encodedBody)") else {
            return
        }
        openURL(url)
    }
}

#endif

struct WelcomeView_Previews: PreviewProvider {
    static var previews: some View {
        WelcomeCatalog(viewState: .loading).environmentObject(LibraryViewModel()).preferredColorScheme(.light).padding()
        WelcomeCatalog(viewState: .error).environmentObject(LibraryViewModel()).preferredColorScheme(.dark).padding()
    }
}
