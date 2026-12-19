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

enum ArkFileContentBrowserRowDownloadState: Equatable {
    case none
    case queued
    case waitingToRetry
    case downloading(progress: Double?)
    case checking
    case installing
}

enum ArkFileContentBrowserDownloadAction: Equatable {
    case downloadOnly
    case reviewSelection
    case resumeQueuedBatch
    case unavailable
}

/// A bundled sample can appear in its original category after purchase.
/// Keep it separate from files the user chose to put on this device.
struct ArkFileBrowserDeviceContents {
    let downloads: [ArkFileLibraryContentItem]
    let samples: [ArkFileLibraryContentItem]

    var downloadBytes: Int64 {
        downloads.reduce(0) { $0 + $1.sizeBytes }
    }

    var homeSummary: String {
        if !downloads.isEmpty { return installedSummary }
        if samples.isEmpty { return "Open saved titles" }
        return samples.count == 1 ? "1 sample works offline" : "\(samples.count) samples work offline"
    }

    var installedSummary: String {
        let items = samples + downloads
        let titles = ArkFileLibraryDiscovery.titleCount(items.filter { $0.type != .map })
        let maps = items.filter { $0.type == .map }.count
        let titleText = titles == 1 ? "1 title" : "\(titles) titles"
        let mapText = maps == 1 ? "1 map" : "\(maps) maps"
        return (maps == 0 ? titleText : "\(titleText) and \(mapText)") + " on this device"
    }

    /// Count each included title once, even when two editions can be chosen.
    /// Keep installed copies in the calculation so they take precedence.
    static func includedToDownload(
        items: [ArkFileLibraryContentItem],
        unavailablePaths: Set<String>,
        input: ArkFileLockedContentResolutionInput
    ) -> Int {
        let titles = items.filter { $0.type != .map && ($0.isInstalled || !unavailablePaths.contains($0.id)) }
        return ArkFileTitleAvailability.counts(for: titles, input: input)
            .first { $0.availability == .includedDownload }?.count ?? 0
    }

    func favoriteTitles(savedPaths: Set<String>) -> [ArkFileLibraryContentItem] {
        guard !savedPaths.isEmpty else { return [] }
        let items = downloads + samples
        // Prefer the exact installed copy, matching how reading history resolves a saved path.
        let oldPaths = savedPaths.subtracting(items.map(\.relativePath))
        let paths = savedPaths.union(oldPaths.map { ArkFileSavedContentIdentity.currentPath(for: $0) })
        return items
            .filter { $0.type != .map && paths.contains($0.relativePath) }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    init(items: [ArkFileLibraryContentItem]) {
        var seen = Set<String>()
        let installed = items.filter { $0.isInstalled && seen.insert($0.id).inserted }
        samples = installed.filter { $0.isSampleContent || $0.isBundledSampleAsset }
        downloads = installed.filter { !$0.isSampleContent && !$0.isBundledSampleAsset }
            .sorted { $0.sizeBytes > $1.sizeBytes }
    }
}

/// The Library and Content Updates use the same live prices, upgrade proof
/// and restoration rules. The caller retains the selected title while Apple
/// confirms ownership. No download operation is exposed by this sheet.
struct ArkFileTitleComparisonSheet: View {
    @ObservedObject private var installer = ArkFileContentPackInstaller.shared
    @ObservedObject private var updates = ArkFileContentUpdateCoordinator.shared
    @Environment(\.dismiss) private var dismiss
    let catalog: ArkFileContentCatalog?
    let items: [ArkFileLibraryContentItem]
    let focus: ArkFilePackComparisonFocus
    let targetTitle: String?
    let onChoose: (ArkFilePackComparisonAction, ArkFileContentTier?) -> Void

    var body: some View {
        let metrics = ArkFileHomePackCardMetrics.make(items: items)
        let ownership = ArkFileCompleteOwnershipMetrics.make(catalog: catalog, libraryItems: items)
        NavigationStack {
            ArkFilePackComparisonView(
                catalog: catalog,
                hasEssentialsAccess: installer.hasSavedLiteAccess,
                hasCompleteAccess: installer.hasSavedCompleteAccess,
                hasLocalPaidContent: installer.hasInstalledOrPartialContent || items.contains {
                    $0.isInstalled && !$0.isBundledSampleAsset && $0.requiredTier.isIOSInstallable
                },
                hasCurrentEssentialsStoreKitProof: installer.hasCurrentStoreKitProof(for: .lite),
                hasCurrentCompleteStoreKitProof: installer.hasCurrentStoreKitProof(for: .complete),
                hasResolvedCurrentStoreKitProof: installer.hasResolvedCurrentStoreKitProof,
                essentialsInstalledCount: metrics.installedEssentialsTitleCount,
                completeInstalledCount: ownership.installedTitleSlots,
                completeInstalledMapCount: ownership.installedMapCount,
                isBusy: installer.isBusy || updates.canResume,
                isCheckingApplePurchases: installer.isCheckingApplePurchases,
                chooseEssentials: { choose(.lite) },
                chooseComplete: { choose(.complete, currentEssentialsProof: $0) },
                manageDownloads: { onChoose(.manageDownloads, nil) },
                restorePurchases: { onChoose(.restorePurchases, nil) },
                focus: focus,
                targetTitle: targetTitle,
                isPurchasePending: installer.hasPendingStoreKitPurchase || installer.entitlementFailureAction == .pendingApproval
            )
            .safeAreaInset(edge: .bottom) {
                // Another window may have paused an update while this sheet was open.
                if let message = updates.pausedOperationMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(message).font(.subheadline)
                        Button("Manage Current Download") { onChoose(.manageDownloads, nil) }
                            .frame(minHeight: 44)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.arkAppSurface)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Color.arkInteractiveForeground)
    }

    private func choose(_ tier: ArkFileContentTier, currentEssentialsProof: Bool? = nil) {
        let action = ArkFilePackComparisonActionResolver.resolve(
            tier: tier,
            hasEssentialsAccess: installer.hasSavedLiteAccess,
            hasCompleteAccess: installer.hasSavedCompleteAccess,
            hasResolvedCurrentStoreKitProof: installer.hasResolvedCurrentStoreKitProof,
            hasCurrentEssentialsStoreKitProof: currentEssentialsProof ?? installer.hasCurrentStoreKitProof(for: .lite),
            hasCurrentCompleteStoreKitProof: installer.hasCurrentStoreKitProof(for: .complete)
        )
        onChoose(action, tier)
    }
}

enum ArkFileLibraryPage: Hashable {
    case saved, downloads, storage, situation(ArkFileStarterPack), newTitles

    var title: String {
        switch self {
        case .saved: "Saved"
        case .downloads: "Downloads"
        case .storage: "Manage storage"
        case .situation(let pack): pack.title
        case .newTitles: "New titles"
        }
    }
}

/// The active column owns one path, including every title opened from a
/// situation or Saved. A sidebar selection can clear the whole path at once.
enum ArkFileLibraryRoute: Hashable {
    case page(ArkFileLibraryPage)
    case detail(ArkFileLibraryContentItem)
    case reader(ArkFileContentReaderDestination)
    case updates
    case guide(String, String?)
    case tool(String)
    case field(ArkFieldPage)
}

/// A sheet owns its path only for the lifetime of that presentation.
struct ArkFileLibraryStack<Content: View>: View {
    @State private var path: [ArkFileLibraryRoute] = []
    @ViewBuilder let content: (Binding<[ArkFileLibraryRoute]>) -> Content

    var body: some View {
        NavigationStack(path: $path) { content($path) }
    }
}

/// An encyclopedia uses the scene's existing article reader. Preserve only UI
/// state here. A return must re-resolve files, prices and access from live data.
struct ArkFileLibraryPosition: Equatable {
    var filter: ArkFileLibraryFilter = .allContent
    var group: ArkFileContentDisplayGroup?
    var search = ""
    var focusSearch = false
    var expanded = Set<String>()
    var allSituations = false
    var page: ArkFileLibraryPage?
    var showUpdates = false
    var detailID: String?
    var anchor: String?
}

@MainActor
@Observable
final class ArkFileLibraryScene {
    struct Checkout {
        let titleID: String
        let afterRestore: ArkFileContentTier?
        let origin: ArkFileLibraryPosition
    }

    var articleOrigin: ArkFileLibraryPosition?
    var checkout: Checkout?
    private var pendingReturn: ArkFileLibraryPosition?

    func begin(filter: ArkFileLibraryFilter, focusSearch: Bool) {
        reset()
        pendingReturn = ArkFileLibraryPosition(filter: filter, focusSearch: focusSearch)
    }

    func requestReturn() {
        pendingReturn = articleOrigin
        articleOrigin = nil
    }

    func takeReturn() -> ArkFileLibraryPosition? {
        defer { pendingReturn = nil }
        return pendingReturn
    }

    func reset() {
        checkout = nil
        articleOrigin = nil
        pendingReturn = nil
    }
}

private enum ArkFileLibrarySceneKey: EnvironmentKey {
    static let defaultValue: ArkFileLibraryScene? = nil
}

extension EnvironmentValues {
    var arkFileLibraryScene: ArkFileLibraryScene? {
        get { self[ArkFileLibrarySceneKey.self] }
        set { self[ArkFileLibrarySceneKey.self] = newValue }
    }
}

struct ArkFileContentBrowserView: View {
    let openItem: (ArkFileLocalContentItem) -> Void
    let openRecent: (ArkFileLocalContentItem, ArkFileContentBookmark) -> Void
    var initialTargetRelativePath: String?
    private let dismissOnOpen: Bool
    private let initialPage: ArkFileLibraryPage?
    @Environment(\.arkFileLibraryScene) private var libraryScene
    @Binding private var path: [ArkFileLibraryRoute]
    private var page: ArkFileLibraryPage? {
        guard case .page(let page) = path.first else { return nil }
        return page
    }
    private var detailItem: ArkFileLibraryContentItem? {
        for route in path {
            if case .detail(let item) = route { return item }
        }
        return nil
    }
    @State private var showReadiness = false
    @State private var selectedPlan: ArkFileStarterPackPlan?
    @State private var situations = ArkFileSituationIndex(release: nil)
    @State private var allSituations = false
    @State private var newTitleIDs = Set<String>()
    @State private var updateSizes: [String: Int64] = [:]
    @State private var legacyConfirmation: ArkFileLibraryContentItem?
    @StateObject private var network = NetworkState()
    @ObservedObject private var bookmarks = ArkFileContentBookmarks.shared
    @State private var libraryFilter: ArkFileLibraryFilter
    @State private var selectedGroup: ArkFileContentDisplayGroup?
    @State private var showPackComparison = false
    @State private var pendingComparisonAction: (ArkFilePackComparisonAction, ArkFileContentTier?)?
    @State private var purchaseTitleID: String?
    @State private var comparisonFocus: ArkFilePackComparisonFocus = .general
    @State private var releaseDownloadTarget: ReleaseDownloadTarget?
    private struct ReleaseDownloadTarget: Identifiable {
        // No path means manage an existing operation, without opening a new review.
        let path: String?
        var repair = false
        var id: String { path ?? "current-operation" }
    }

    init(
        path: Binding<[ArkFileLibraryRoute]>,
        openItem: @escaping (ArkFileLocalContentItem) -> Void,
        openRecent: @escaping (ArkFileLocalContentItem, ArkFileContentBookmark) -> Void,
        initialTargetRelativePath: String? = nil,
        initialFilter: ArkFileLibraryFilter? = nil,
        initialGroup: ArkFileContentDisplayGroup? = nil,
        initialPage: ArkFileLibraryPage? = nil,
        focusSearch: Bool = false,
        dismissOnOpen: Bool = true
    ) {
        _path = path
        self.openItem = openItem
        self.openRecent = openRecent
        self.initialTargetRelativePath = initialTargetRelativePath
        self.dismissOnOpen = dismissOnOpen
        self.initialPage = initialPage
        _focusSearch = State(initialValue: focusSearch)
        _libraryFilter = State(initialValue: initialFilter ?? .allContent)
        _selectedGroup = State(initialValue: initialGroup)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @StateObject private var contentLibrary = ArkFileLocalContentLibrary.shared
    @ObservedObject private var favorites = ArkFileContentFavorites.shared
    @ObservedObject private var readingHistory = ArkFileReadingHistory.shared
    @StateObject private var liteInstaller = ArkFileContentPackInstaller.shared
    @ObservedObject private var updates = ArkFileContentUpdateCoordinator.shared
    @State private var catalog: ArkFileContentCatalog?
    @State private var unavailablePaths: Set<String> = []
    @State private var contentLicenseIndex: ArkFileContentLicenseIndex?
    @State private var isLoadingLibrary = true
    @State private var sections: [ArkFileContentDisplayLibrarySection] = []
    @State private var expandedSectionIDs: Set<String> = []
    @State private var availableBytes: Int64?
    private typealias Receipt = ArkFileContentReleaseProvider.InstalledRevision
    private struct RemovalSelection {
        let displayName: String
        let warning: String
        let permanent: Bool
        let receipt: Receipt?
        let item: ArkFileLibraryContentItem?
    }
    @State private var storageReceipts: [String: Receipt] = [:]
    @State private var incompleteMapDownloads: [Receipt] = []
    @State private var itemPendingRemoval: RemovalSelection?
    @State private var removingReceiptID: String?
    @State private var showCancelCurrentDownloadConfirmation = false
    @State private var showRemoveStoppedDownloadConfirmation = false
    @State private var removalError: String?
    @State private var openError: String?
    @State private var showEssentialsSelectionReview = false
    @State private var showCompleteSelectionReview = false
    @State private var highlightedItemID: String?
    @State private var pendingScrollTargetItemID: String?
    @State private var hasResolvedInitialTarget = false
    @State private var searchText = ""
    @State private var focusSearch = false
    @State private var isAwaitingRestoreOutcome = false
    @State private var pendingPurchaseTierAfterRestore: ArkFileContentTier?
    @State private var pendingCellularRequest: ArkFilePendingContentDownload?

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()

    private var allTitles: [ArkFileLibraryContentItem] { sections.flatMap(\.items) }

    private var libraryNavigation: some View {
        browser
            .navigationDestination(for: ArkFileLibraryRoute.self, destination: destination)
            .sheet(item: $selectedPlan) { plan in
                ArkFileStarterPackReviewView(plan: plan)
            }
            .confirmationDialog("Download this title?", isPresented: Binding(
                get: { legacyConfirmation != nil },
                set: { if !$0 { legacyConfirmation = nil } }
            ), presenting: legacyConfirmation) { item in
                Button("Download") { confirmLegacyDownload(item) }
                Button("Cancel", role: .cancel) {}
            } message: { item in
                Text("\(libraryTitle(for: item)) · \(Self.byteFormatter.string(fromByteCount: item.sizeBytes))")
            }
            .onReceive(NotificationCenter.default.publisher(for: .arkFileGoHome)) { _ in
                libraryScene?.reset()
                if dismissOnOpen { dismiss() }
            }
            .onChange(of: isAwaitingRestoreOutcome) { _, awaiting in
                if awaiting, let id = purchaseTitleID {
                    libraryScene?.checkout = .init(titleID: id, afterRestore: pendingPurchaseTierAfterRestore,
                                                  origin: position(anchor: id))
                } else if !awaiting {
                    libraryScene?.checkout = nil
                }
            }
            .onChange(of: updates.generation) { _, _ in
                refreshCatalog()
                rebuildSections()
            }
    }

    private var browserWithAlerts: some View {
        libraryNavigation
        .arkFileRestoreOutcomePrompt(
            installer: liteInstaller,
            isAwaitingOutcome: $isAwaitingRestoreOutcome,
            chooseDownloads: chooseDownloadsAfterRestore,
            successActionTitle: restoreSuccessActionTitle,
            cancel: {
                pendingPurchaseTierAfterRestore = nil
                purchaseTitleID = nil
            }
        )
        .alert(
            "Use Cellular Data?",
            isPresented: Binding(
                get: { pendingCellularRequest != nil },
                set: { if !$0 { pendingCellularRequest = nil } }
            ),
            presenting: pendingCellularRequest
        ) { request in
            Button("Not Now", role: .cancel) { pendingCellularRequest = nil }
            Button("Use Cellular Data") {
                continueStoppedDownloadUsingCellular(request)
            }
            .accessibilityIdentifier("arkfile_confirm_cellular_download")
        } message: { _ in
            Text("This continues only your stopped download selection. Cellular, hotspot, or Low Data Mode can use a large amount of data and may incur charges. Other queued downloads still use Wi-Fi by default.")
        }
        .alert(
            "Could Not Open",
            isPresented: Binding(
                get: { openError != nil },
                set: { if !$0 { openError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(openError ?? "")
        }
    }

    private var browserWithSelections: some View {
        browserWithAlerts
        .sheet(isPresented: $showEssentialsSelectionReview) {
            NavigationStack {
                ArkFileEssentialsSelectionReviewView(
                    tier: .lite,
                    confirmTitle: "Start Download",
                    managementMode: liteInstaller.hasSavedLiteAccess,
                    purpose: liteInstaller.hasSavedLiteAccess ? .manageDownloads : .purchase,
                    initiallyExcluded: liteInstaller.savedExcludedItemKeys(for: .lite),
                    onConfirm: { result in
                        showEssentialsSelectionReview = false
                        liteInstaller.includeItemsAndDownload(keys: Array(result.selectedMissingItemKeys), tier: .lite)
                    },
                    onCancel: {
                        showEssentialsSelectionReview = false
                    }
                )
            }
        }
        .sheet(isPresented: $showCompleteSelectionReview) {
            NavigationStack {
                ArkFileEssentialsSelectionReviewView(
                    tier: .complete,
                    confirmTitle: "Download Selected",
                    managementMode: liteInstaller.hasSavedCompleteAccess,
                    purpose: liteInstaller.hasSavedCompleteAccess
                        ? .manageDownloads
                        : hasEssentialsAccess ? .upgradeFromEssentials : .purchase,
                    initiallyExcluded: liteInstaller.savedExcludedItemKeys(for: .complete),
                    onConfirm: { result in
                        showCompleteSelectionReview = false
                        liteInstaller.includeItemsAndDownload(keys: Array(result.selectedMissingItemKeys), tier: .complete)
                    },
                    onCancel: {
                        showCompleteSelectionReview = false
                    }
                )
            }
        }
        .sheet(item: $releaseDownloadTarget) { target in
            NavigationStack {
                ArkFileContentUpdatesView(initialTargetRelativePath: target.path,
                                          reviewTargetOnOpen: target.path != nil && !target.repair,
                                          repairRequested: target.repair)
                    .toolbar { ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { releaseDownloadTarget = nil }
                    } }
            }
        }
    }

    var body: some View {
        browserWithSelections
        .sheet(isPresented: $showPackComparison, onDismiss: comparisonDismissed) {
            ArkFileTitleComparisonSheet(
                catalog: catalog,
                items: sections.flatMap(\.items),
                focus: comparisonFocus,
                targetTitle: detailItem.map { libraryTitle(for: $0) }
            ) { action, tier in
                pendingComparisonAction = (action, tier)
                showPackComparison = false
            }
        }
        .alert(
            "Purchase Status",
            isPresented: Binding(
                get: { liteInstaller.purchaseHelpMessage != nil },
                set: { if !$0 { liteInstaller.dismissPurchaseHelpMessage() } }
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
            isPresented: Binding(
                get: { liteInstaller.downloadFailureMessage != nil },
                set: { if !$0 { liteInstaller.dismissDownloadFailureMessage() } }
            )
        ) {
            Button("OK", role: .cancel) {
                liteInstaller.dismissDownloadFailureMessage()
            }
        } message: {
            Text(liteInstaller.downloadFailureMessage ?? "")
        }
    }

    @ViewBuilder
    private var browser: some View {
        ScrollViewReader { proxy in
            Group {
                if let initialPage {
                    libraryPage(initialPage)
                } else {
                    List {
                        if isLoadingLibrary {
                            ProgressView("Opening library…")
                                .frame(maxWidth: .infinity, minHeight: 100)
                                .listRowBackground(Color.clear)
                        } else {
                            libraryContent
                        }
                    }
                    .listStyle(.insetGrouped)
                    .listSectionSpacing(.compact)
                    .scrollContentBackground(.hidden)
                    .background(Color.arkAppBackground)
                    .accessibilityIdentifier("arkfile_downloads_root")
                    .searchable(text: $searchText, isPresented: $focusSearch,
                                placement: .navigationBarDrawer(displayMode: .always),
                                prompt: "Search Library")
                    .arkHorizonTitle("Library")
                }
            }
            .task {
                network.startMonitoring()
                if isLoadingLibrary { await load() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .arkFileContentReleaseChanged)) { _ in
                refreshCatalog()
                rebuildSections()
                Task { await contentLibrary.refresh() }
            }
            .onChange(of: contentLibrary.categories) { _, _ in
                rebuildSections()
                Task { await refreshAvailableBytes() }
            }
            .onChange(of: lockedResolutionInput) { _, _ in rebuildSections() }
            .onChange(of: contentLibrary.libraryCategories) { _, _ in rebuildSections() }
            .onChange(of: pendingScrollTargetItemID) { _, itemID in
                if page == nil { scrollToTargetItem(itemID, proxy: proxy) }
            }
        }
    }

    @ViewBuilder private func destination(_ route: ArkFileLibraryRoute) -> some View {
        switch route {
        case .page(let page): libraryPage(page)
        case .detail(let item): detailDestination(item)
        case .reader(let reader): documentReader(reader)
        case .updates:
            ArkFileContentUpdatesView(openSaved: { item in
                if item.type == .map {
                    NotificationCenter.default.post(name: .arkFileOpenMapRegion, object: nil,
                        userInfo: ["relativePath": item.relativePath, "showDownloads": false])
                } else {
                    openLocal(item, nil)
                }
            })
        case .guide(let section, let block):
            ArkFileSurvivalGuideView(initialSectionID: section, initialBlockID: block)
                .environment(\.arkFieldUsesLibraryPath, true)
        case .tool(let id):
            ArkFilePreparednessToolkitView(selectedViewID: id)
                .environment(\.arkFieldUsesLibraryPath, true)
        case .field(let page):
            page.environment(\.arkFieldUsesLibraryPath, true)
        }
    }

    private func documentReader(_ destination: ArkFileContentReaderDestination) -> some View {
        ArkFileContentViewer(item: destination.item, initialBookmark: destination.bookmark,
                             openContentItem: openLocal, returnsToLibrary: true)
            .id(destination.id)
    }

    @ViewBuilder private func detailDestination(_ selected: ArkFileLibraryContentItem) -> some View {
        if let current = sections.lazy.flatMap(\.items).first(where: { $0.id == selected.id }) {
            if downloadUnavailable(current) {
                ArkFileContentUpdatesView(initialTargetRelativePath: current.relativePath)
            } else {
                titleDetail(for: current)
            }
        } else {
            ContentUnavailableView("Title unavailable", systemImage: "books.vertical",
                description: Text("Return to the library to choose another title."))
        }
    }

    private var isSearchingLibrary: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @ViewBuilder
    private var libraryContent: some View {
        let candidates = sections.filter { selectedGroup == nil || $0.group == selectedGroup }.flatMap(\.items)
        let visible = ArkFileLibraryDiscovery.matchingItems(candidates, filter: libraryFilter, query: "")
        Section {
            if !isSearchingLibrary {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { libraryLinks }
                    VStack(spacing: 0) { libraryLinks }
                }
            }
            libraryFilterControl
            if let selectedGroup {
                Button("Show all topics instead of \(selectedGroup.displayName)") { self.selectedGroup = nil }
                    .frame(minHeight: 48)
            }
        }
        .listRowBackground(Color.arkAppSurface)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 3, leading: 12, bottom: 7, trailing: 12))
        if isSearchingLibrary {
            searchResults(in: visible)
        } else {
            if libraryFilter != .includedSamples, selectedGroup == nil {
                situationsSection
            }
            topicSections(visible)
            if libraryFilter == .allContent && selectedGroup == nil && !newTitleIDs.isEmpty {
                Section { libraryLink(.newTitles, symbol: "sparkles") }
                    .listRowBackground(Color.arkAppSurface)
            }
        }
    }

    @ViewBuilder private var libraryLinks: some View {
        libraryLink(.saved, symbol: "bookmark")
        libraryLink(.downloads, symbol: hasActivity ? "arrow.down.circle.fill" : "arrow.down.circle")
    }

    private func libraryLink(_ destination: ArkFileLibraryPage, symbol: String) -> some View {
        Button { path.append(.page(destination)) } label: {
            HStack(spacing: 8) {
                if dynamicTypeSize < .accessibility2 {
                    Image(systemName: symbol).accessibilityHidden(true)
                }
                Text(destination.title)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Color.arkInteractiveForeground)
        .accessibilityIdentifier("arkfile_library_\(destination.title.lowercased().replacingOccurrences(of: " ", with: "_"))")
    }

    private var situationsSection: some View {
        Section {
            let packs = allSituations ? ArkFileStarterPack.allCases : [.emergency, .power]
            ForEach(packs) { pack in situationLink(pack) }
            Button(allSituations ? "Show fewer" : "All \(ArkFileStarterPack.allCases.count) situations") {
                allSituations.toggle()
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.arkInteractiveForeground)
            .frame(minHeight: 48)
            .accessibilityIdentifier("arkfile_library_situations")
        } header: { shelfTitle("Browse by situation") }
        .listRowBackground(Color.arkAppSurface)
        .listRowInsets(EdgeInsets(top: 1, leading: 16, bottom: 1, trailing: 16))
    }

    private func situationLink(_ pack: ArkFileStarterPack) -> some View {
        Button { path.append(.page(.situation(pack))) } label: {
            HStack(spacing: 12) {
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: pack.symbol).foregroundStyle(Color.arkEmber)
                        .frame(width: 24).accessibilityHidden(true)
                }
                Text(pack.title).font(.headline).foregroundStyle(Color.arkTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.bold()).accessibilityHidden(true)
            }
            .frame(minHeight: 50).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("arkfile_library_situation_\(pack.rawValue)")
    }

    private func shelfTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(.title3, design: .serif, weight: .bold))
            .foregroundStyle(Color.arkTextPrimary)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func topicSections(_ visible: [ArkFileLibraryContentItem]) -> some View {
        let grouped = ArkFileLibraryTopic.shelves(visible)
        if visible.isEmpty {
            expandScope
        } else {
            Section {
                ForEach(ArkFileLibraryTopic.allCases) { topic in
                    if let items = grouped[topic] {
                        sectionHeader(topic, items: items)
                        if expandedSectionIDs.contains(topic.id) {
                            itemRows(ArkFileLibraryTopic.readingOrder(items), topic: topic)
                        }
                    }
                }
            } header: { shelfTitle("Browse by topic") }
            .listRowBackground(Color.arkAppSurface)
            .listRowInsets(EdgeInsets(top: 5, leading: 14, bottom: 5, trailing: 12))
        }
    }

    @ViewBuilder private func searchResults(in items: [ArkFileLibraryContentItem]) -> some View {
        let suggestions = ArkFileUnifiedSearchProvider.suggestions(for: searchText)
        let related = Set(suggestions.packs.flatMap { situations.paths[$0] ?? [] })
        let direct = items.filter { item in
            ArkFileLibraryDiscovery.includes(item, filter: .allContent, query: searchText) ||
                situations.collectionTitles[item.id].map { ArkFileLibraryDiscovery.matches(searchText, in: $0) } == true
        }
        let exact = direct.filter { item in
            guard item.isInstalled || item.isSampleContent else { return false }
            let name = libraryTitle(for: item)
            return searchText.split(whereSeparator: \.isWhitespace).count >= 2
                && name.localizedCaseInsensitiveContains(searchText)
        }
        let pinned = Set(exact.map(\.id))
        let matches = items.filter { !pinned.contains($0.id) && related.contains($0.id) }
            + direct.filter { !pinned.contains($0.id) && !related.contains($0.id) }
        guideLinks(suggestions.guideSections)
        if !exact.isEmpty {
            Section("Ready offline") { itemRows(ArkFileLibraryTopic.readingOrder(exact)) }
        }
        if !suggestions.packs.isEmpty {
            Section("Situations") { ForEach(suggestions.packs) { pack in situationLink(pack) } }
                .listRowBackground(Color.arkAppSurface)
        }
        if !suggestions.tools.isEmpty {
            Section("Free tools · Works offline") {
                ForEach(suggestions.tools) { tool in
                    NavigationLink(value: ArkFileLibraryRoute.tool(tool.routeID)) {
                        Label(tool.title, systemImage: tool.systemImage).frame(minHeight: 48)
                    }
                }
            }
            .listRowBackground(Color.arkAppSurface)
        }
        if matches.isEmpty {
            if exact.isEmpty { expandScope }
            else if libraryFilter != .allContent || selectedGroup != nil { searchAllButton }
        } else {
            Section("Titles & maps") {
                itemRows(ArkFileLibraryTopic.readingOrder(matches.filter { related.contains($0.id) }))
                itemRows(ArkFileLibraryTopic.readingOrder(matches.filter { !related.contains($0.id) }))
            }
            if libraryFilter != .allContent || selectedGroup != nil { searchAllButton }
        }
    }

    @ViewBuilder private func guideLinks(_ links: [ArkFileGuideSearchMatch]) -> some View {
        if !links.isEmpty {
            Section("Free Survival Guide · Works offline") {
                ForEach(links, id: \.routeID) { match in
                    NavigationLink(value: ArkFileLibraryRoute.guide(match.id, match.blockID)) {
                        Label(match.title, systemImage: "book")
                            .foregroundStyle(Color.arkInteractiveForeground).frame(minHeight: 48)
                    }
                    .accessibilityIdentifier("arkfile_library_guide_\(match.blockID ?? match.id)")
                }
            }
            .listRowBackground(Color.arkAppSurface)
        }
    }

    private var searchAllButton: some View {
        Button(isSearchingLibrary ? "Search all titles" : "Show all titles") {
            selectedGroup = nil
            libraryFilter = .allContent
        }
        .frame(minHeight: 48)
        .accessibilityIdentifier("arkfile_library_search_all")
    }

    private var expandScope: some View {
        Section {
            Text(libraryFilter == .onDevice ? "No matching titles on this device."
                 : libraryFilter == .includedSamples ? "No matching samples." : "No matching titles or maps.")
            if libraryFilter != .allContent || selectedGroup != nil { searchAllButton }
        }
        .listRowBackground(Color.arkAppSurface)
    }

    @ViewBuilder private func libraryPage(_ destination: ArkFileLibraryPage) -> some View {
        switch destination {
        case .downloads:
            pageList(.downloads)
                .confirmationDialog(
                    "Remove stopped download?",
                    isPresented: $showRemoveStoppedDownloadConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Remove stopped download", role: .destructive) {
                        _ = liteInstaller.cancelPausedDownloadRequest()
                    }
                    Button("Keep", role: .cancel) {}
                } message: {
                    Text("This removes the stopped request. Downloaded titles stay available, and unfinished data is kept for a later retry. Other queued titles stay paused until you resume them.")
                }
                .confirmationDialog(
                    "Cancel \(liteInstaller.currentDownloadDisplayName ?? "this title") download?",
                    isPresented: $showCancelCurrentDownloadConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Cancel & Remove Partial", role: .destructive) {
                        cancelCurrentDownload()
                    }
                    Button("Keep Downloading", role: .cancel) {}
                } message: {
                    Text(cancelCurrentDownloadMessage)
                }
        case .storage:
            storageList
        default:
            pageList(destination)
        }
    }

    private var storageList: some View {
        pageList(.storage)
            .alert(
                "Remove \(itemPendingRemoval?.displayName ?? "this title") from this device?",
                isPresented: Binding(
                    get: { itemPendingRemoval != nil },
                    set: { if !$0 { itemPendingRemoval = nil } }
                ),
                presenting: itemPendingRemoval
            ) { selection in
                Button(selection.permanent ? "Permanently Remove" : "Remove Download", role: .destructive) {
                    removeItem(selection)
                    itemPendingRemoval = nil
                }
                Button("Cancel", role: .cancel) { itemPendingRemoval = nil }
            } message: { selection in
                Text(selection.warning)
            }
            .alert(
                "Could Not Remove",
                isPresented: Binding(
                    get: { removalError != nil },
                    set: { if !$0 { removalError = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(removalError ?? "")
            }
            .navigationDestination(isPresented: $showReadiness) {
                ArkFileOfflineReadinessView(autoRunQuickCheck: false, presentationRequestID: nil)
            }
    }

    private func pageList(_ destination: ArkFileLibraryPage) -> some View {
        ScrollViewReader { proxy in
            List {
                if isLoadingLibrary {
                    ProgressView("Opening…")
                } else {
                    switch destination {
                    case .saved: savedContent
                    case .situation(let pack): situation(pack)
                    case .downloads: downloadsContent
                    case .storage: storageContent
                    case .newTitles:
                        itemRows(ArkFileLibraryTopic.readingOrder(allTitles.filter { newTitleIDs.contains($0.id) }))
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(.compact)
            .scrollContentBackground(.hidden)
            .background(Color.arkAppBackground)
            .arkHorizonTitle(destination.title)
            .task(id: updates.isBusy) {
                if destination == .storage { await refreshStorage() }
            }
            .onAppear {
                if let anchor = pendingScrollTargetItemID {
                    scrollToTargetItem(anchor, proxy: proxy)
                }
            }
            .onChange(of: pendingScrollTargetItemID) { _, id in scrollToTargetItem(id, proxy: proxy) }
        }
    }

    @ViewBuilder private func situation(_ pack: ArkFileStarterPack) -> some View {
        let items = situations.items(for: pack, in: allTitles)
        let visible = ArkFileLibraryDiscovery.matchingItems(items, filter: libraryFilter, query: "")
        guideLinks(ArkFileUnifiedSearchProvider.guideLinks(for: [pack]))
        Section {
            if visible.isEmpty {
                Text(items.isEmpty ? "No titles available in this collection." : "No matching titles on this device.")
            } else {
                itemRows(visible)
            }
            if visible.count < items.count { searchAllButton }
        } header: { shelfTitle("In this collection") }
        .listRowBackground(Color.arkAppSurface)
        if bulkSelectionTier != nil, libraryFilter == .allContent,
           items.contains(where: { !$0.isInstalled }), !updates.isBusy, !updates.canResume {
            Button {
                selectedPlan = ArkFileStarterPackPlan.currentPlans().first { $0.pack == pack }
                if selectedPlan == nil { openError = "Choose an available title above to review its download." }
            } label: {
                Label("Choose titles to download", systemImage: "arrow.down.circle").frame(minHeight: 48)
            }
            .listRowBackground(Color.arkAppSurface)
        }
    }

    @ViewBuilder private var savedContent: some View {
        let device = ArkFileBrowserDeviceContents(items: allTitles)
        let starred = device.favoriteTitles(savedPaths: favorites.relativePaths)
        Section {
            if starred.isEmpty { Text("Use the star in a reader to save a favorite title.") }
            itemRows(starred)
        } header: { shelfTitle("Favorites") }
        .listRowBackground(Color.arkAppSurface)
        Section {
            if bookmarks.bookmarks.isEmpty { Text("Bookmark a page or article to return to it here.") }
            ForEach(bookmarks.bookmarks) { bookmark in
                Button { openSaved(bookmark) } label: {
                    savedLabel(bookmark, symbol: "bookmark.fill")
                }
                .accessibilityIdentifier("arkfile_library_bookmark_\(bookmark.id)")
                .id(bookmark.id)
                .buttonStyle(.plain)
            }
        } header: { shelfTitle("Bookmarks") }
        .listRowBackground(Color.arkAppSurface)
        let entries = readingHistory.availableEntries(in: contentLibrary.allItems)
        if !entries.isEmpty {
            Section {
                ForEach(entries) { entry in
                    Button { openSaved(entry) } label: {
                        savedLabel(entry, symbol: "book")
                    }
                    .accessibilityIdentifier("arkfile_library_recent_\(entry.id)")
                    .id("recent-" + entry.id)
                    .buttonStyle(.plain)
                }
            } header: { shelfTitle("Continue Reading") }
            .listRowBackground(Color.arkAppSurface)
        }
    }

    private func savedLabel(_ entry: ArkFileContentBookmark, symbol: String) -> some View {
        let reading = ArkFileHomeReadingPresentation.saved(entry)
        return shortcutLabel(reading.title, subtitle: reading.subtitle, symbol: symbol)
    }

    private func shortcutLabel(_ title: String, subtitle: String?, symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(Color.arkEmber)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.arkTextPrimary)
                if let subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(Color.arkTextMuted)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.arkTextMuted)
                .accessibilityHidden(true)
        }
        .multilineTextAlignment(.leading)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }

    private func openSaved(_ entry: ArkFileContentBookmark) {
        guard let item = ArkFileSavedContentIdentity.item(for: entry, in: contentLibrary.allItems) else {
            openError = "\(entry.fileName) is no longer on this device. Your saved place is kept. Look in Library to download it."
            return
        }
        openLocal(item, entry)
    }

    private func itemRows(_ items: [ArkFileLibraryContentItem], topic: ArkFileLibraryTopic? = nil) -> some View {
        ForEach(items) { item in
            let secondary = topic != nil && topic != ArkFileLibraryTopic.topic(for: item)
            itemRow(item)
                .id(secondary ? "\(topic?.id ?? "")-\(item.id)" : item.id)
                .listRowBackground(rowBackground(for: item))
        }
    }

    private var hasActivity: Bool {
        updates.isBusy || updates.canResume || liteInstaller.isBusy ||
        liteInstaller.canCancelPausedDownloadRequest || liteInstaller.queuedDownloadCount > 0
    }

    @ViewBuilder private var downloadsContent: some View {
        if let journal = updates.journal, !journal.isTerminal {
            ArkFileCurrentDownloadSection(journal: journal)
        }
        if liteInstaller.queuedDownloadCount > 0 || liteInstaller.isBusy ||
            liteInstaller.canCancelPausedDownloadRequest || blocksForAppleAccountCheck {
            installerControls
        }
        Section {
            if let tier = bulkSelectionTier, !updates.isBusy, !updates.canResume, !liteInstaller.isBusy,
               !liteInstaller.canCancelPausedDownloadRequest {
                addMultipleButton(tier: tier)
            } else if bulkSelectionTier == nil && !hasLocalPaidContent && !hasActivity && !blocksForAppleAccountCheck {
                Button {
                    comparisonFocus = .general
                    showPackComparison = true
                } label: {
                    shortcutLabel("See libraries and prices",
                        subtitle: "Your free samples are ready. Choose a library to download more titles.",
                        symbol: "books.vertical")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("arkfile_downloads_see_prices")
            }
            Button { path.append(.updates) } label: {
                shortcutLabel("Updates", subtitle: nil, symbol: "arrow.triangle.2.circlepath")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("arkfile_downloads_content_updates")
            Button { path.append(.page(.storage)) } label: {
                shortcutLabel("Manage storage",
                              subtitle: storageSummary(ArkFileBrowserDeviceContents(items: allTitles)),
                              symbol: "internaldrive")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("arkfile_manage_storage")
        }
        .listRowBackground(Color.arkAppSurface)
    }

    @ViewBuilder private var storageContent: some View {
        let device = ArkFileBrowserDeviceContents(items: allTitles)
        Section {
            Text(storageSummary(device)).font(.body.weight(.medium))
            Text("Removing a download frees space on this device. Your purchase and saved places stay with you.")
                .foregroundStyle(Color.arkTextPrimary)
            ArkFileOfflineReadinessCard { showReadiness = true }
        }
        .listRowBackground(Color.arkAppSurface)
        if let journal = updates.journal, journal.removeOnly, !journal.isTerminal {
            ArkFileCurrentDownloadSection(journal: journal)
        }
        if !incompleteMapDownloads.isEmpty {
            Section("Incomplete maps") {
                ForEach(incompleteMapDownloads, id: \.itemID) { receipt in
                    let name = ArkFileContentDisplayName.displayName(for: receipt.catalog.name,
                        relativePath: receipt.catalog.relativePath)
                    let size = Self.byteFormatter.string(fromByteCount: receipt.files.reduce(0) { $0 + $1.sizeBytes })
                    VStack(alignment: .leading) {
                        Text(name).font(.headline)
                        Text("Missing shared map files. Go to Map to restore coverage.")
                        Button(role: .destructive) {
                            itemPendingRemoval = RemovalSelection(displayName: name,
                                warning: "Remove the incomplete \(size) regional download? Other maps and saved places are kept.",
                                permanent: false, receipt: receipt, item: nil)
                        } label: {
                            Text("Remove · \(size)").frame(minHeight: 48).contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .disabled(hasActivity)
                    }
                }
            }
        }
        if device.downloads.isEmpty && incompleteMapDownloads.isEmpty {
            Text("No downloads to remove. The free samples are part of the app.")
        } else if !device.downloads.isEmpty {
            Section("Downloads · Largest first") {
                ForEach(device.downloads) { item in
                    storageRow(item)
                }
            }
            .listRowBackground(Color.arkAppSurface)
        }
    }

    private func refreshStorage() async {
        guard !updates.isBusy else { return }
        if let id = removingReceiptID {
            removingReceiptID = nil
            if updates.isInstalled(id) || updates.canResume {
                removalError = updates.message ?? "Check the current removal in Downloads."
            }
            await contentLibrary.refresh()
            rebuildSections()
        }
        refreshStorageReceipts()
        await refreshAvailableBytes()
    }

    private func refreshStorageReceipts() {
        let installed = updates.installedItemIDs()
        let incomplete = updates.incompleteMapIDs(excluding: installed)
        let listed = Set(allTitles.filter(\.isInstalled).map(\.id))
        let receipts = updates.installed.values
        storageReceipts = Dictionary(receipts.filter {
            installed.contains($0.itemID) || incomplete.contains($0.itemID)
        }.map {
            (ArkFileContentReleaseVerifier.canonicalPath($0.catalog.relativePath), $0)
        }, uniquingKeysWith: { first, _ in first })
        incompleteMapDownloads = receipts.filter {
            incomplete.contains($0.itemID) && !listed.contains(ArkFileContentReleaseVerifier.canonicalPath($0.catalog.relativePath))
                && ArkFileMapRegionIndex.regionID(relativePath: $0.catalog.relativePath) != nil
        }.sorted { $0.catalog.name.localizedStandardCompare($1.catalog.name) == .orderedAscending }
    }

    private func storageRow(_ item: ArkFileLibraryContentItem) -> some View {
        let presentation = ArkFileLockedContentPresentation.resolve(item: item, input: lockedResolutionInput)
        let shared = item.type == .map && ArkFileMapRegionIndex.regionID(relativePath: item.relativePath) == nil
        let size = Self.byteFormatter.string(fromByteCount: item.sizeBytes)
        return VStack(alignment: .leading, spacing: 4) {
            Text(libraryTitle(for: item)).font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            if shared {
                Text("\(size) · Shared map files. Manage regional coverage in Map.")
            } else if canRemove(item, presentation: presentation) {
                if item.isNoLongerDistributedByArkFile {
                    Text("This edition is no longer available to download.").font(.body.weight(.medium))
                }
                Button(role: .destructive) {
                    let receipt = storageReceipts[item.id]
                    let unavailable = item.isNoLongerDistributedByArkFile || unavailablePaths.contains(item.id)
                        || (receipt != nil && !ArkFileEditionReviewPolicy.canOfferRepair(path: item.relativePath))
                    let warning = unavailable && !item.isNoLongerDistributedByArkFile
                        ? "This title may no longer be available. Removing the \(size) copy could mean losing access to it."
                        : removalMessage(for: item)
                    itemPendingRemoval = RemovalSelection(displayName: libraryTitle(for: item),
                        warning: warning, permanent: unavailable, receipt: receipt, item: item)
                } label: {
                    Text("Remove · \(size)").frame(minHeight: 48).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Remove \(libraryTitle(for: item)) from this device, \(size)")
                .accessibilityHint("Asks for confirmation.")
                .accessibilityIdentifier("arkfile_downloads_remove_\(item.id)")
            } else {
                Text(size)
            }
        }
        .padding(.vertical, 4)
    }

    private var installerControls: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                if blocksForAppleAccountCheck && !updates.canResume {
                    ArkFileApplePurchaseCheckingView(
                        isBusy: liteInstaller.isBusy,
                        checkAppleAccount: {
                            beginRestore(tier: .lite)
                        }
                    )
                }
                if liteInstaller.queuedDownloadCount > 0 {
                    Label("\(liteInstaller.queuedDownloadCount) queued", systemImage: "clock")
                        .font(.subheadline)
                        .foregroundStyle(Color.arkTextMuted)
                    if !liteInstaller.isBusy && !updates.canResume && !liteInstaller.canCancelPausedDownloadRequest {
                        Button("Resume downloads") { liteInstaller.resumeQueuedDownloads() }
                            .frame(minHeight: 44)
                    }
                }
                if liteInstaller.canCancelPausedDownloadRequest && !updates.canResume {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Download stopped", systemImage: "pause.circle")
                            .font(.subheadline.weight(.semibold))
                        if let status = liteInstaller.stoppedDownloadStatusText {
                            Text(status)
                                .font(.caption)
                                .foregroundStyle(Color.arkTextPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("arkfile_stopped_download_reason")
                        }
                        Text("Resume this download, or remove the stopped request to choose what downloads next. Your downloaded content stays available.")
                            .font(.caption)
                            .foregroundStyle(Color.arkTextMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        Button(liteInstaller.stoppedDownloadCellularRequest == nil ? "Resume downloads" : "Resume on Wi-Fi") {
                            liteInstaller.resumeQueuedDownloads()
                        }
                            .frame(minHeight: 44)
                        if let request = liteInstaller.stoppedDownloadCellularRequest {
                            Button("Use Cellular Data…") { pendingCellularRequest = request }
                                .frame(minHeight: 44)
                                .accessibilityIdentifier("arkfile_stopped_download_cellular_action")
                        }
                        Button("Remove stopped download", role: .destructive) {
                            showRemoveStoppedDownloadConfirmation = true
                        }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("arkfile_remove_stopped_download")
                    }
                }
                if liteInstaller.isBusy, let statusText = liteInstaller.statusText {
                    Label(statusText, systemImage: "arrow.down.circle")
                        .font(.caption)
                        .foregroundStyle(Color.arkTextMuted)
                }
                if let progress = liteInstaller.state.progressFraction,
                   liteInstaller.shouldShowProgressBar {
                    ProgressView(value: progress)
                }
                if liteInstaller.canPauseLiteDownload {
                    downloadInterruptionControls
                }
            }
            .buttonStyle(.borderless)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
        }
    }

    private var libraryFilterPicker: some View {
        Picker("Show", selection: $libraryFilter) {
            ForEach([ArkFileLibraryFilter.allContent, .onDevice, .includedSamples]) { filter in
                Text(filter.title).tag(filter)
            }
        }
        .accessibilityIdentifier("arkfile_library_filter")
        .tint(Color.arkInteractiveForeground)
    }

    @ViewBuilder
    private var libraryFilterControl: some View {
        if dynamicTypeSize >= .xxLarge {
            libraryFilterPicker.pickerStyle(.menu).frame(minHeight: 44)
        } else {
            libraryFilterPicker.pickerStyle(.segmented)
        }
    }

    private var downloadInterruptionControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title = liteInstaller.currentDownloadDisplayName {
                Text("Currently downloading \(title)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.arkTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    pauseDownloadButton
                    if liteInstaller.canCancelCurrentDownload {
                        cancelDownloadButton
                    }
                }
                VStack(spacing: 8) {
                    pauseDownloadButton
                    if liteInstaller.canCancelCurrentDownload {
                        cancelDownloadButton
                    }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.arkAppSurface)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.arkAppBorder, lineWidth: 1)
        }
    }

    private var pauseDownloadButton: some View {
        Button(role: .cancel) {
            liteInstaller.cancelLiteDownload()
        } label: {
            Label("Pause Download", systemImage: "pause.circle")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityHint("Keeps partial download progress so it can resume later.")
    }

    private var cancelDownloadButton: some View {
        Button(role: .destructive) {
            showCancelCurrentDownloadConfirmation = true
        } label: {
            Label("Cancel Download…", systemImage: "xmark.circle")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(.red)
        .accessibilityHint("Stops the current title and removes its unfinished data after confirmation.")
    }

    private func storageSummary(_ device: ArkFileBrowserDeviceContents) -> String {
        var parts = [String]()
        if let tier = bulkSelectionTier {
            parts.append(ArkFileContentPackDisplayName.libraryName(for: tier))
        } else if !device.samples.isEmpty {
            parts.append(device.samples.count == 1 ? "1 free sample" : "\(device.samples.count) free samples")
        }
        if !device.downloads.isEmpty {
            parts.append("\(Self.byteFormatter.string(fromByteCount: device.downloadBytes)) downloaded")
        }
        if let availableBytes {
            parts.append("\(Self.byteFormatter.string(fromByteCount: availableBytes)) free")
        }
        return parts.joined(separator: " · ")
    }

    private func addMultipleButton(tier: ArkFileContentTier) -> some View {
        Button {
            if tier == .complete {
                showCompleteSelectionReview = true
            } else {
                showEssentialsSelectionReview = true
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Label("Choose Downloads", systemImage: "checklist")
                    .font(.headline)
                Text("Start with a small pack or pick individual titles.")
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.vertical, 4)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color.arkPrimary)
        .accessibilityLabel("Choose Downloads")
        .accessibilityHint("Start with a small pack or pick individual titles.")
        .accessibilityIdentifier("arkfile_downloads_choose")
    }

    private func sectionHeader(_ topic: ArkFileLibraryTopic, items: [ArkFileLibraryContentItem]) -> some View {
        let expanded = expandedSectionIDs.contains(topic.id)
        let ready = ArkFileLibraryDiscovery.titleCount(items.filter { $0.isInstalled || $0.isSampleContent })
        let total = ArkFileLibraryDiscovery.titleCount(items)
        return Button {
            if expanded { expandedSectionIDs.remove(topic.id) } else { expandedSectionIDs.insert(topic.id) }
        } label: {
            HStack(spacing: 12) {
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: topic.symbol).foregroundStyle(Color.arkInteractiveForeground)
                        .frame(width: 38, height: 38)
                        .background(Color.arkPrimary.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(topic.title).font(.headline).foregroundStyle(Color.arkTextPrimary)
                    Text(ready == total ? "\(ready) ready offline" :
                            ready == 0 ? (total == 1 ? "1 title" : "\(total) titles") :
                            "\(ready) of \(total) ready offline")
                        .font(.subheadline).foregroundStyle(Color.arkInteractiveForeground)
                }.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.subheadline.weight(.semibold)).accessibilityHidden(true)
            }
            .frame(minHeight: 54).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityIdentifier("arkfile_downloads_category_\(topic.id)")
    }

    private func libraryTitle(for item: ArkFileLibraryContentItem) -> String {
        situations.collectionTitles[item.id] ?? ArkFileLibraryDiscovery.displayName(for: item)
    }

    private func itemRow(_ item: ArkFileLibraryContentItem) -> some View {
        let presentation = ArkFileLockedContentPresentation.resolve(item: item, input: lockedResolutionInput)
        let ready = item.isInstalled || item.isSampleContent
        let title = libraryTitle(for: item)
        let status = readingStatus(item, presentation)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            Button {
                if ready { openFromLibrary(item) }
                else if item.type == .map { showDetails(for: item) }
                else if presentation.canDownloadOnlyThisTitle, currentRowDownloadState(for: item) == .none,
                        !downloadUnavailable(item), network.onlineState != .offline {
                    handleDownloadAction(item, presentation: presentation)
                } else { showDetails(for: item) }
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.headline).foregroundStyle(Color.arkTextPrimary)
                    if item.type == .map, let region = ArkFileLibraryDiscovery.mapRegion(for: item.relativePath) {
                        Text(region.statesDescription).font(.subheadline).foregroundStyle(Color.arkTextMuted)
                    }
                    Label(status, systemImage: ready ? "book" : presentation.statusSystemImage)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.arkInteractiveForeground)
                    if let bytes = updateSizes[item.id], ready {
                        Text("Update available · \(Self.byteFormatter.string(fromByteCount: bytes))")
                            .font(.subheadline).foregroundStyle(Color.arkTextPrimary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("arkfile_library_title_\(item.id)")
            .accessibilityHint(ready ? "Opens the saved copy." : "Shows options for this title.")
            Button { showDetails(for: item) } label: {
                VStack(spacing: 2) {
                    Image(systemName: "info.circle").font(.title3)
                    Text("Details").font(.footnote.weight(.medium))
                }
                .foregroundStyle(Color.arkInteractiveForeground)
                .frame(minWidth: 54, minHeight: 48).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Details for \(title)")
            .accessibilityIdentifier("arkfile_downloads_details_\(item.id)")
        }
        .padding(.vertical, 5)
    }

    private func readingStatus(_ item: ArkFileLibraryContentItem, _ presentation: ArkFileLockedContentPresentation) -> String {
        if item.isSampleContent || item.isBundledSampleAsset { return "Free sample · Open offline" }
        if item.isInstalled { return "Open offline" }
        if downloadUnavailable(item) { return "Download unavailable" }
        if let journal = updates.journal, !journal.isTerminal,
           let release = ArkFileContentReleaseProvider.shared.snapshot.available?.release,
           journal.request.selections.contains(where: { selection in
               release.item(selection.itemID).map { ArkFileContentReleaseVerifier.canonicalPath($0.catalog.relativePath) == item.id } == true
           }) {
            return updates.canResume ? "Paused · Resume in Downloads" : "Downloading"
        }
        switch currentRowDownloadState(for: item) {
        case .queued: return "Queued"
        case .waitingToRetry: return "Paused · Resume"
        case .downloading, .checking, .installing: return "Downloading"
        case .none: break
        }
        if presentation.isCheckingAccess { return presentation.statusTitle }
        if presentation.accessState == .downloadable {
            if network.onlineState == .offline { return "Connect to download" }
            if item.type == .map { return "Review map download" }
            return "Download · \(Self.byteFormatter.string(fromByteCount: item.sizeBytes))"
        }
        return ArkFileTitleAvailability(presentation).title
    }

    static func rowStatus(for item: ArkFileLibraryContentItem, presentation: ArkFileLockedContentPresentation) -> String {
        if presentation.isCheckingAccess { return presentation.statusTitle }
        if item.isBundledSampleAsset || item.isSampleContent { return "Free sample · Ready offline" }
        if presentation.accessState == .downloadable { return "Included in your library" }
        return presentation.statusTitle
    }

    private func rowBackground(for item: ArkFileLibraryContentItem) -> Color {
        highlightedItemID == item.id
            ? Color.arkPrimary.opacity(0.12)
            : Color.arkAppSurface
    }

    private func removalMessage(for item: ArkFileLibraryContentItem?) -> String {
        guard let item else {
            return "This removes the downloaded file from this device."
        }
        let freed = "This frees \(Self.byteFormatter.string(fromByteCount: item.sizeBytes)) on this device."
        if item.isNoLongerDistributedByArkFile {
            return "\(freed) \(ArkFileContentRetirementPolicy.retainedDeletionWarning)"
        }
        if unavailablePaths.contains(item.id) {
            return "\(freed) This download is currently unavailable. Removing your copy could mean losing access to it."
        }
        guard hasSavedAccess(for: item.requiredTier) else {
            return "\(freed) You’ll need access to the matching library to download this file again."
        }
        return "\(freed) Your purchase stays active."
    }

    private func showDetails(for item: ArkFileLibraryContentItem) {
        if item.type == .map {
            NotificationCenter.default.post(name: .arkFileOpenMapRegion, object: nil,
                userInfo: ["relativePath": item.relativePath, "showDownloads": true])
        } else {
            path.append(.detail(item))
        }
    }

    private func openFromLibrary(_ item: ArkFileLibraryContentItem) {
        if item.type == .map {
            NotificationCenter.default.post(name: .arkFileOpenMapRegion, object: nil,
                userInfo: ["relativePath": item.relativePath, "showDownloads": false])
        } else {
            open(item)
        }
    }

    private func handleDownloadAction(_ item: ArkFileLibraryContentItem, presentation: ArkFileLockedContentPresentation) {
        guard presentation.canDownloadOnlyThisTitle else { return }
        if presentPausedOperationIfNeeded() { return }
        if currentRowDownloadState(for: item) == .waitingToRetry {
            liteInstaller.resumeQueuedDownloads()
        } else {
            startIndividualDownload(item, tier: presentation.resolvedTier)
        }
    }

    private func presentPausedOperationIfNeeded() -> Bool {
        guard updates.canResume || updates.isBusy else { return false }
        releaseDownloadTarget = .init(path: nil)
        return true
    }

    private func startIndividualDownload(_ item: ArkFileLibraryContentItem, tier: ArkFileContentTier) {
        if ArkFileContentReleaseProvider.shared.snapshot.available?.release.items.contains(where: {
            ArkFileContentReleaseVerifier.canonicalPath($0.catalog.relativePath)
                == ArkFileContentReleaseVerifier.canonicalPath(item.relativePath)
        }) == true {
            releaseDownloadTarget = .init(path: item.relativePath)
            return
        }
        // Regional map review includes any required foundation files in the
        // download total before the user starts the transfer.
        guard item.type != .map else {
            showDetails(for: item)
            return
        }
        // A signed-only title can disappear while the view is open. Never
        // submit a missing release path as a legacy pack selection.
        guard let legacy = try? ArkFileContentCatalog.loadBundled(),
              legacy.allItems.contains(where: { $0.normalizedRelativePath.lowercased() == item.id }) else {
            openError = "This edition is no longer available. Open Downloads and check for updates."
            return
        }
        legacyConfirmation = item
    }

    private func confirmLegacyDownload(_ proposed: ArkFileLibraryContentItem) {
        guard let item = allTitles.first(where: { $0.id == proposed.id }), item == proposed,
              !item.isInstalled, !item.isSampleContent, !downloadUnavailable(item),
              !updates.isBusy, !updates.canResume, !liteInstaller.isBusy else {
            openError = "This selection changed. Review the title again."
            return
        }
        let access = ArkFileLockedContentPresentation.resolve(item: item, input: lockedResolutionInput)
        guard access.canDownloadOnlyThisTitle else { showDetails(for: item); return }
        liteInstaller.includeItemAndDownload(key: item.id, tier: access.resolvedTier)
    }

    private func currentRowDownloadState(for item: ArkFileLibraryContentItem) -> ArkFileContentBrowserRowDownloadState {
        guard !item.isInstalled && !item.isSampleContent else { return .none }
        switch liteInstaller.downloadQueueState(for: item.id) {
        case .queued: return .queued
        case .paused: return .waitingToRetry
        case .active: return Self.rowDownloadState(for: item, installState: liteInstaller.state)
        case .none: return .none
        }
    }

    private func titleDetail(for item: ArkFileLibraryContentItem) -> some View {
        let presentation = ArkFileLockedContentPresentation.resolve(item: item, input: lockedResolutionInput)
        let rowState = currentRowDownloadState(for: item)
        let isOffline = presentation.accessState == .sample || presentation.accessState == .installed
        let notice = publicNotice(for: item)
        let actionTitle: String
        let actionIcon: String
        let transferStatus: String?
        let isEnabled: Bool
        switch rowState {
        case .none where !isOffline && updates.canResume, .waitingToRetry where updates.canResume:
            actionTitle = "Manage Current Download"
            actionIcon = "pause.circle"
            transferStatus = updates.pausedOperationMessage
            isEnabled = true
        case .queued:
            let canRemoveFromQueue = liteInstaller.isItemQueued(key: item.id)
            actionTitle = canRemoveFromQueue ? "Remove from queue" : "Waiting in current download"
            actionIcon = canRemoveFromQueue ? "xmark.circle" : "clock"
            transferStatus = canRemoveFromQueue ? "Queued for download" : "This title will follow the current title."
            isEnabled = canRemoveFromQueue
        case .waitingToRetry:
            actionTitle = presentation.accessState == .locked ? presentation.primaryActionTitle
                : liteInstaller.stoppedDownloadCellularRequest != nil ? "Use Cellular Data…" : "Resume downloads"
            actionIcon = presentation.accessState == .locked ? "lock.open" : "arrow.clockwise.circle"
            transferStatus = liteInstaller.stoppedDownloadStatusText ?? "Download stopped"
            isEnabled = presentation.accessState == .locked
                ? presentation.isPrimaryActionEnabled
                : !liteInstaller.isBusy && presentation.canDownloadOnlyThisTitle
        case .downloading, .checking, .installing:
            actionTitle = "Downloading"
            actionIcon = "arrow.down.circle"
            transferStatus = liteInstaller.statusText
            isEnabled = false
        case .none where !isOffline && network.onlineState == .offline && presentation.accessState == .downloadable:
            actionTitle = "Connect to download"
            actionIcon = "wifi.slash"
            transferStatus = "Your saved titles still open offline."
            isEnabled = false
        case .none where presentation.isCheckingAccess:
            actionTitle = presentation.statusTitle
            actionIcon = presentation.statusSystemImage
            transferStatus = nil
            isEnabled = false
        case .none:
            actionTitle = isOffline ? "Open" : presentation.accessState == .downloadable
                ? "Download · \(Self.byteFormatter.string(fromByteCount: item.sizeBytes))"
                : presentation.primaryActionTitle
            actionIcon = isOffline ? "book" : presentation.accessState == .downloadable
                ? "arrow.down.circle" : "lock.open"
            transferStatus = nil
            isEnabled = isOffline || (presentation.accessState == .downloadable
                ? presentation.canDownloadOnlyThisTitle : presentation.isPrimaryActionEnabled)
        }
        return ArkFileTitleDetailView(
            item: item,
            title: libraryTitle(for: item),
            presentation: presentation,
            transferStatus: transferStatus,
            actionTitle: actionTitle,
            actionSystemImage: actionIcon,
            isActionEnabled: isEnabled,
            licenseEntry: contentLicenseEntry(for: item),
            publicNotice: notice,
            primaryAction: {
                if isOffline {
                    openFromLibrary(item)
                } else if rowState == .queued {
                    liteInstaller.removeQueuedItem(key: item.id)
                } else if presentPausedOperationIfNeeded() {
                    return
                } else if rowState == .waitingToRetry {
                    if presentation.accessState == .locked {
                        if let route = presentation.primaryRestoreRoute {
                            handleLockedRestoreAction(route)
                        } else {
                            comparisonFocus = .tier(presentation.resolvedTier)
                            showPackComparison = true
                        }
                    } else if let request = liteInstaller.stoppedDownloadCellularRequest {
                        pendingCellularRequest = request
                    } else {
                        liteInstaller.resumeQueuedDownloads()
                    }
                } else if presentation.canDownloadOnlyThisTitle {
                    startIndividualDownload(item, tier: presentation.resolvedTier)
                } else if let route = presentation.primaryRestoreRoute {
                    handleLockedRestoreAction(route)
                } else {
                    comparisonFocus = .tier(presentation.resolvedTier)
                    showPackComparison = true
                }
            },
            restoreAction: { beginRestore(tier: presentation.resolvedTier) },
            updateBytes: updateSizes[item.id],
            reviewUpdate: { releaseDownloadTarget = .init(path: item.relativePath) },
            repairAction: isOffline && !item.isSampleContent && !item.isBundledSampleAsset &&
                !item.isNoLongerDistributedByArkFile && ArkFileEditionReviewPolicy.canOfferRepair(path: item.relativePath)
                ? { releaseDownloadTarget = .init(path: item.relativePath, repair: true) } : nil
        )
    }

    private func continueStoppedDownloadUsingCellular(_ request: ArkFilePendingContentDownload) {
        pendingCellularRequest = nil
        // A refund, another window, or removal can replace the request while
        // its warning is open. Approval applies only to the reviewed batch.
        guard liteInstaller.stoppedDownloadCellularRequest == request else { return }
        if request.tier == .complete {
            liteInstaller.installCompleteAllowingCellularDownload()
        } else {
            liteInstaller.installLiteAllowingCellularDownload()
        }
    }

    private func comparisonDismissed() {
        guard let (action, tier) = pendingComparisonAction else { return }
        pendingComparisonAction = nil
        switch action {
        case .manageDownloads:
            if !presentPausedOperationIfNeeded(), detailItem == nil { libraryFilter = .allContent }
        case .restorePurchases:
            if tier == .complete && hasEssentialsAccess && !liteInstaller.hasSavedCompleteAccess {
                beginRestoreForCompletePurchase()
            } else {
                beginRestore(tier: tier ?? .lite)
            }
        case .purchase(let purchaseTier):
            if let target = detailItem {
                guard let current = sections.lazy.flatMap(\.items).first(where: { $0.id == target.id }),
                      !downloadUnavailable(current),
                      purchaseTier == .complete || current.requiredTier == .lite else {
                    openError = "This title changed. Review it again before buying."
                    return
                }
            }
            beginPurchaseWithoutDownload(tier: purchaseTier)
        }
    }

    private func open(_ item: ArkFileLibraryContentItem) {
        guard let localItem = item.localItem else {
            openError = "ArkFile could not find \(libraryTitle(for: item)) in the local library."
            return
        }
        openLocal(localItem, nil)
    }

    private func openLocal(_ item: ArkFileLocalContentItem, _ bookmark: ArkFileContentBookmark?) {
        if item.type != .zim {
            let saved = bookmark ?? readingHistory.availableEntries(in: [item]).first
            var next = path
            if case .reader = next.last { next.removeLast() }
            next.append(.reader(.init(item: item, bookmark: saved)))
            path = next
            return
        }
        let markID = bookmark.map { saved in
            bookmarks.bookmark(id: saved.id) != nil ? saved.id : "recent-" + saved.id
        }
        libraryScene?.articleOrigin = position(
            anchor: markID ?? item.relativePath.lowercased(), detailID: detailItem?.id
        )
        if dismissOnOpen { dismiss() }
        DispatchQueue.main.async {
            if let bookmark { openRecent(item, bookmark) } else { openItem(item) }
        }
    }

    private func position(anchor: String?, detailID: String? = nil) -> ArkFileLibraryPosition {
        ArkFileLibraryPosition(filter: libraryFilter, group: selectedGroup, search: searchText,
            expanded: expandedSectionIDs, allSituations: allSituations, page: page ?? initialPage,
            showUpdates: path.contains(.updates), detailID: detailID, anchor: anchor)
    }

    private func canRemove(
        _ item: ArkFileLibraryContentItem,
        presentation _: ArkFileLockedContentPresentation
    ) -> Bool {
        Self.canRemove(item, isInstallerBusy: liteInstaller.isBusy || updates.isBusy || updates.canResume)
    }

    private func removeItem(_ selection: RemovalSelection) {
        guard !updates.isBusy, !updates.canResume, !liteInstaller.isBusy else {
            removalError = "Wait for the current download to finish before removing this copy."
            return
        }
        refreshStorageReceipts()
        // Pin the confirmed edition. The signed coordinator rechecks shared
        // map dependencies and preserves all other downloads offline.
        if let receipt = selection.receipt {
            let key = ArkFileContentReleaseVerifier.canonicalPath(receipt.catalog.relativePath)
            guard storageReceipts[key] == receipt else {
                removalError = "This copy changed. Review it again before removing it."
                return
            }
            updates.remove(itemID: receipt.itemID)
            if updates.isBusy { removingReceiptID = receipt.itemID }
            else { removalError = updates.message ?? "Please try again." }
            return
        }
        guard let item = selection.item, storageReceipts[item.id] == nil,
              allTitles.contains(item), Self.canRemove(item, isInstallerBusy: false) else {
            removalError = "This copy changed. Review it again before removing it."
            return
        }
        let presentation = ArkFileLockedContentPresentation.resolve(
            item: item,
            input: lockedResolutionInput
        )
        guard let url = item.url else {
            removalError = "ArkFile could not find the file for \(libraryTitle(for: item))."
            return
        }
        guard liteInstaller.removeInstalledItem(
            key: item.id,
            fileURL: url,
            tier: presentation.resolvedTier
        ) else {
            removalError = liteInstaller.removalFailureMessage
                ?? "ArkFile could not remove \(libraryTitle(for: item)) from this device."
            return
        }
        if let cleanupWarning = liteInstaller.removalFailureMessage {
            removalError = cleanupWarning
        }
        Task {
            await contentLibrary.refresh()
            rebuildSections()
            await refreshAvailableBytes()
        }
    }

    private func cancelCurrentDownload() {
        Task {
            _ = await liteInstaller.cancelCurrentDownloadAndDiscard()
            await contentLibrary.refresh()
            rebuildSections()
            await refreshAvailableBytes()
        }
    }

    private func downloadUnavailable(_ item: ArkFileLibraryContentItem) -> Bool {
        !item.isInstalled && !item.isSampleContent && unavailablePaths.contains(item.id)
    }

    private func refreshCatalog() {
        let provider = ArkFileContentReleaseProvider.shared
        catalog = provider.discoveryCatalog ?? (try? ArkFileContentCatalog.loadBundled())
        let snapshot = provider.snapshot
        situations = ArkFileSituationIndex(release: snapshot.available?.release)
        newTitleIDs = []
        updateSizes = [:]
        if let release = snapshot.available?.release {
            let bundled = try? ArkFileContentCatalog.loadBundled()
            let base = Set((bundled?.allItems.map {
                ArkFileContentReleaseVerifier.canonicalPath($0.normalizedRelativePath)
            }) ?? [])
            for item in release.items where item.availability == "available" && release.isSupported(item) {
                let key = ArkFileContentReleaseVerifier.canonicalPath(item.catalog.relativePath)
                if !base.isEmpty, !base.contains(key), item.catalog.type != "map", snapshot.installed[item.itemID] == nil { newTitleIDs.insert(key) }
                if let installed = snapshot.installed[item.itemID],
                   ArkFileEditionReviewPolicy.isUpdate(installed: true, installedID: installed.itemID,
                      installedRevision: installed.revisionID, offeredID: item.itemID,
                      offeredRevision: item.revisionID, supported: true, offered: true) {
                    let savedPath = ArkFileContentReleaseVerifier.canonicalPath(installed.catalog.relativePath)
                    updateSizes[savedPath] = release.files(for: Set(item.groupIDs)).reduce(0) { $0 + $1.sizeBytes }
                }
            }
            unavailablePaths = Set(release.items.compactMap { item in
                item.availability != "available" || !release.isSupported(item)
                    ? ArkFileContentReleaseVerifier.canonicalPath(item.catalog.relativePath) : nil
            })
        } else {
            unavailablePaths = []
        }
    }

    private func load() async {
        refreshCatalog()
        contentLicenseIndex = try? ArkFileContentLicenseIndex.loadBundled()
        await contentLibrary.refresh()
        rebuildSections()
        if isLoadingLibrary, initialPage == nil, initialTargetRelativePath?.isEmpty != false {
            if let location = libraryScene?.takeReturn() {
                restorePosition(location)
            } else if let checkout = libraryScene?.checkout {
                // SwiftUI can reconstruct the detail pane while Apple is open.
                // Only retain the intent. Re-resolve the title and current access.
                if liteInstaller.isBusy || liteInstaller.restoreOutcome != nil
                    || liteInstaller.entitlementFailureMessage != nil {
                    restorePosition(checkout.origin)
                    purchaseTitleID = checkout.titleID
                    pendingPurchaseTierAfterRestore = checkout.afterRestore
                    if let current = allTitles.first(where: { $0.id == checkout.titleID }) {
                        path.append(.detail(current))
                    }
                    isAwaitingRestoreOutcome = true
                } else {
                    libraryScene?.checkout = nil
                }
            }
        }
        isLoadingLibrary = false
        await refreshAvailableBytes()
    }

    private func restorePosition(_ location: ArkFileLibraryPosition) {
        libraryFilter = location.filter
        selectedGroup = location.group
        searchText = location.search
        focusSearch = location.focusSearch
        expandedSectionIDs = location.expanded
        allSituations = location.allSituations
        var restored: [ArkFileLibraryRoute] = []
        if let page = location.page { restored.append(.page(page)) }
        if location.showUpdates { restored.append(.updates) }
        if let id = location.detailID, let current = allTitles.first(where: { $0.id == id }) {
            restored.append(.detail(current))
        }
        path = restored
        pendingScrollTargetItemID = location.anchor
    }

    private func refreshAvailableBytes() async {
        availableBytes = await Task.detached(priority: .utility) {
            try? ArkFileContentStoragePreflight.availableCapacityForDownload()
        }.value ?? nil
    }

    private func publicNotice(for item: ArkFileLibraryContentItem) -> ArkFileContentPublicNotice? {
        if let url = item.url, let identity = ArkFileInstalledContentAccess.committedArtifactIdentity(for: url) {
            return ArkFileContentReleaseProvider.shared.installedPublicNotice(relativePath: item.relativePath,
                byteCount: identity.byteCount, sha256: identity.sha256)
        }
        guard !item.isInstalled else { return nil }
        return ArkFileContentReleaseProvider.shared.snapshot.available?.release.items.first {
            ArkFileContentReleaseVerifier.canonicalPath($0.catalog.relativePath)
                == ArkFileContentReleaseVerifier.canonicalPath(item.relativePath)
        }?.publicNotice
    }

    private func contentLicenseEntry(
        for item: ArkFileLibraryContentItem
    ) -> ArkFileContentLicenseEntry? {
        guard let entry = contentLicenseIndex?.entry(forRelativePath: item.relativePath) else { return nil }
        if let url = item.url, let identity = ArkFileInstalledContentAccess.committedArtifactIdentity(for: url) {
            guard entry.artifact.sizeBytes == identity.byteCount, entry.artifact.sha256 == identity.sha256 else { return nil }
        }
        return entry
    }

    private func rebuildSections() {
        let categories = ArkFileContentDisplayLibrarySection.completeCatalogBackedCategories(
            installedCategories: contentLibrary.categories,
            fallbackCategories: contentLibrary.libraryCategories,
            catalog: catalog
        )
        sections = ArkFileContentDisplayLibrarySection.makeSections(
            from: categories,
            catalog: catalog,
            resolutionInput: lockedResolutionInput
        )
        applyInitialTargetIfNeeded()
    }

    private func applyInitialTargetIfNeeded() {
        guard !hasResolvedInitialTarget,
              let target = Self.contentDownloadTarget(
                relativePath: initialTargetRelativePath,
                catalog: catalog,
                sections: sections
              ) else {
            return
        }
        hasResolvedInitialTarget = true
        libraryFilter = .allContent
        selectedGroup = nil
        if let match = allTitles.first(where: { $0.id == target.itemID }) {
            expandedSectionIDs.insert(ArkFileLibraryTopic.topic(for: match).id)
        }
        highlightedItemID = target.itemID
        pendingScrollTargetItemID = target.itemID
        if let item = sections.flatMap(\.items).first(where: { $0.id == target.itemID }), item.type != .map {
            path.append(.detail(item))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            if highlightedItemID == target.itemID {
                highlightedItemID = nil
            }
        }
    }

    private func scrollToTargetItem(
        _ itemID: String?,
        proxy: ScrollViewProxy
    ) {
        guard let itemID else { return }
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.25)) {
                proxy.scrollTo(itemID, anchor: .center)
            }
        }
    }

    static func contentDownloadTarget(
        relativePath: String?,
        catalog: ArkFileContentCatalog?,
        sections: [ArkFileContentDisplayLibrarySection]
    ) -> (sectionID: String, itemID: String)? {
        guard let targetPath = normalizedDownloadTargetPath(relativePath, catalog: catalog) else {
            return nil
        }
        for section in sections {
            if let item = section.items.first(where: { item in
                normalizedDownloadTargetPath(item.relativePath, catalog: nil) == targetPath
            }) {
                return (section.id, item.id)
            }
        }
        return nil
    }

    static func rowDownloadState(
        for item: ArkFileLibraryContentItem,
        installState: ArkFileContentInstallState
    ) -> ArkFileContentBrowserRowDownloadState {
        let itemID = item.id
        let currentID = normalizedDownloadTargetPath(installState.currentFile, catalog: nil)
        let matchesPendingAdd = installState.normalizedAddedItemPaths.contains(itemID)
        let matchesCurrentFile = currentID == itemID
        guard matchesPendingAdd || matchesCurrentFile else {
            return .none
        }
        switch installState.phase {
        case .purchasing, .preparing:
            return .queued
        case .readyToDownload:
            return matchesPendingAdd ? .waitingToRetry : .none
        case .downloading:
            return matchesCurrentFile
                ? .downloading(progress: installState.progressFraction)
                : .queued
        case .verifying:
            return matchesCurrentFile ? .checking : .queued
        case .installing:
            return matchesCurrentFile ? .installing : .queued
        case .idle, .failed:
            return matchesPendingAdd ? .waitingToRetry : .none
        case .installed:
            return .none
        }
    }

    static func downloadAction(
        canDownloadOnlyThisTitle: Bool,
        isInstallerBusy: Bool,
        hasQueuedRequestForItem: Bool = false
    ) -> ArkFileContentBrowserDownloadAction {
        if hasQueuedRequestForItem {
            return .resumeQueuedBatch
        }
        return canDownloadOnlyThisTitle ? .downloadOnly : .reviewSelection
    }

    static func showsCancelControl(
        for rowState: ArkFileContentBrowserRowDownloadState,
        canCancelCurrentDownload: Bool
    ) -> Bool {
        guard canCancelCurrentDownload else { return false }
        if case .downloading = rowState {
            return true
        }
        return false
    }

    static func contentManagerTitle(
        hasSavedLiteAccess: Bool,
        hasSavedCompleteAccess: Bool,
        hasInstalledNonSampleContent: Bool
    ) -> String {
        "Library"
    }

    static func bulkSelectionTier(
        hasSavedLiteAccess: Bool,
        hasSavedCompleteAccess: Bool
    ) -> ArkFileContentTier? {
        if hasSavedCompleteAccess {
            return .complete
        }
        return hasSavedLiteAccess ? .lite : nil
    }

    static func canRemove(
        _ item: ArkFileLibraryContentItem,
        isInstallerBusy: Bool
    ) -> Bool {
        let isManagedURL = item.url.map(ArkFileEssentialsAccessGate.isManagedEssentialsURL) ?? false
        return canRemove(
            isInstalled: item.isInstalled,
            isSampleContent: item.isSampleContent || item.isBundledSampleAsset,
            hasManagedURL: isManagedURL,
            isInstallerBusy: isInstallerBusy
        )
    }

    static func canRemove(
        isInstalled: Bool,
        isSampleContent: Bool,
        hasManagedURL: Bool,
        isInstallerBusy: Bool
    ) -> Bool {
        isInstalled && !isSampleContent && hasManagedURL && !isInstallerBusy
    }

    private static func normalizedDownloadTargetPath(
        _ relativePath: String?,
        catalog: ArkFileContentCatalog?
    ) -> String? {
        let normalized = relativePath?
            .replacingOccurrences(of: "\\", with: "/")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let normalized, !normalized.isEmpty else {
            return nil
        }
        if let catalog,
           let catalogPath = ArkFileLocalContentLibrary.canonicalCatalogRelativePath(
            for: normalized,
            catalog: catalog
           ) {
            return catalogPath.lowercased()
        }
        return normalized.lowercased()
    }

    private var cancelCurrentDownloadMessage: String {
        let remainingCount = max(
            0,
            liteInstaller.state.normalizedAddedItemPaths.count - 1
        )
        let queueCopy = remainingCount > 0
            ? " The other \(remainingCount) selected download\(remainingCount == 1 ? "" : "s") will stop and remain available to resume or edit."
            : ""
        return "The unfinished data for the current title will be removed and the batch will stop.\(queueCopy) Installed titles stay available."
    }

    private var bulkSelectionTier: ArkFileContentTier? {
        Self.bulkSelectionTier(
            hasSavedLiteAccess: hasEssentialsAccess,
            hasSavedCompleteAccess: liteInstaller.hasSavedCompleteAccess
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

    private var hasEssentialsAccess: Bool {
        liteInstaller.hasSavedLiteAccess || Brand.hasDeveloperContentAuthToken
    }

    private func hasSavedAccess(for tier: ArkFileContentTier) -> Bool {
        tier == .complete ? liteInstaller.hasSavedCompleteAccess : hasEssentialsAccess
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

    private var blocksForAppleAccountCheck: Bool {
        ArkFilePurchasePresentation.shouldBlockForAppleAccountCheck(
            isCheckingApplePurchases: liteInstaller.isCheckingApplePurchases,
            hasResolvedCurrentStoreKitProof: liteInstaller.hasResolvedCurrentStoreKitProof,
            hasEssentialsAccess: liteInstaller.hasSavedLiteAccess,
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

    private func handleLockedRestoreAction(_ route: ArkFileLockedContentRestoreRoute) {
        switch route {
        case .restore(let tier):
            beginRestore(tier: tier)
        case .restoreEssentialsThenReviewComplete:
            beginRestoreForCompletePurchase()
        }
    }

    private func beginPurchaseWithoutDownload(tier: ArkFileContentTier) {
        guard !presentPausedOperationIfNeeded() else { return }
        if liteInstaller.purchasePackWithoutDownload(tier: tier) {
            purchaseTitleID = detailItem?.id
            isAwaitingRestoreOutcome = true
        }
    }

    private func beginRestore(tier: ArkFileContentTier) {
        if startRestore(tier: tier) {
            pendingPurchaseTierAfterRestore = nil
        }
    }

    private func beginRestoreForCompletePurchase() {
        if startRestore(tier: .lite) {
            pendingPurchaseTierAfterRestore = .complete
        }
    }

    @discardableResult
    private func startRestore(tier: ArkFileContentTier) -> Bool {
        guard !presentPausedOperationIfNeeded() else { return false }
        let didStart: Bool
        if tier == .complete {
            didStart = liteInstaller.restoreComplete()
        } else {
            didStart = liteInstaller.restoreOwnedPacks()
        }
        if didStart {
            purchaseTitleID = detailItem?.id
            isAwaitingRestoreOutcome = true
        }
        return didStart
    }

    private func chooseDownloadsAfterRestore(outcome: ArkFileContentRestoreOutcome) {
        let continuation = ArkFilePostRestoreContinuation.resolve(
            restoredTier: outcome.tier,
            requestedTier: outcome.requestedTier,
            pendingPurchaseTier: pendingPurchaseTierAfterRestore
        )
        let targetID = purchaseTitleID
        purchaseTitleID = nil
        pendingPurchaseTierAfterRestore = nil
        DispatchQueue.main.async {
            if let targetID {
                guard let target = sections.lazy.flatMap(\.items).first(where: { $0.id == targetID }) else {
                    openError = "This title is no longer in the library. Open Downloads and check for updates."
                    return
                }
                if detailItem?.id != target.id {
                    var next = path.prefix { if case .detail = $0 { return false }; return true }
                    next.append(.detail(target))
                    path = Array(next)
                }
                // Returning to a title never opens the bulk picker or starts a transfer.
                if continuation != .continueCompletePurchase { return }
            }
            switch continuation {
            case .chooseDownloads(.complete):
                if detailItem == nil { showCompleteSelectionReview = true }
            case .chooseDownloads:
                if detailItem == nil { showEssentialsSelectionReview = true }
            case .continueCompletePurchase:
                comparisonFocus = .tier(.complete)
                showPackComparison = true
            }
        }
    }

    private var restoreSuccessActionTitle: String {
        if let outcome = liteInstaller.restoreOutcome,
           ArkFilePostRestoreContinuation.resolve(
            restoredTier: outcome.tier, requestedTier: outcome.requestedTier,
            pendingPurchaseTier: pendingPurchaseTierAfterRestore
           ) == .continueCompletePurchase {
            return "Review Upgrade Price"
        }
        return purchaseTitleID == nil ? "Choose Downloads" : "Return to Title"
    }
}
#endif
