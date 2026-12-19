// This file is part of Kiwix for iOS & macOS.
// Distributed under the GNU General Public License, version 3 or later.

#if os(iOS)
import SwiftUI

extension ArkFileContentUpdateCoordinator {
    /// A stopped replacement can require recovery even when no task is running.
    var pausedOperationMessage: String? {
        guard canResume, let journal else { return nil }
        if journal.requiresRecoveryBarrier { return "Finish recovery before starting another operation." }
        if journal.removeOnly { return "Finish the current removal before starting another operation." }
        return "Resume or cancel the paused download before buying, restoring or downloading another title."
    }
}

/// A locked row can lead to pricing or recovery, never directly to StoreKit.
enum ArkFileEditionAction: Equatable {
    case unavailable, inProgress, checking, pending, restore, compare, review

    static func resolve(
        offered: Bool, supported: Bool, blocked: Bool, checking: Bool,
        pending: Bool, needsRestore: Bool, access: ArkFilePackComparisonAction
    ) -> Self {
        guard offered && supported else { return .unavailable }
        if blocked { return .inProgress }
        if checking { return .checking }
        if access == .manageDownloads && !needsRestore { return .review }
        if pending { return .pending }
        return needsRestore || access == .restorePurchases ? .restore : .compare
    }
}

/// Treat the edition on the device and the edition currently offered as
/// separate choices. Neither may silently switch while the review is open.
enum ArkFileEditionReviewPolicy {
    typealias Receipt = ArkFileContentReleaseProvider.InstalledRevision

    static func targetID(
        path: String, items: [ArkFileContentRelease.Item], installed: [String: Receipt] = [:]
    ) -> String? {
        let canonical = ArkFileContentReleaseVerifier.canonicalPath(path)
        // A new edition can have a different file name. Only follow an
        // unambiguous receipt for the same title, never a title-name match.
        let matches = items.filter { item in
            if ArkFileContentReleaseVerifier.canonicalPath(item.catalog.relativePath) == canonical { return true }
            guard let receipt = installed[item.itemID], receipt.itemID == item.itemID else { return false }
            return ArkFileContentReleaseVerifier.canonicalPath(receipt.catalog.relativePath) == canonical
        }
        return matches.count == 1 ? matches.first?.itemID : nil
    }

    static func repairItem(
        path: String,
        snapshot: ArkFileContentReleaseProvider.Snapshot = ArkFileContentReleaseProvider.shared.snapshot
    ) -> ArkFileContentRelease.Item? {
        guard let release = snapshot.available?.release,
              let id = targetID(path: path, items: release.items, installed: snapshot.installed),
              let item = release.item(id), item.availability == "available", release.isSupported(item) else { return nil }
        return item
    }

    @MainActor static func canOfferRepair(path: String) -> Bool {
        repairItem(path: path) != nil
    }

    /// The provider verifies publication sequence. Only a different revision
    /// of the same installed title in that signed release is a candidate.
    /// Another variant or a receipt without a readable file isn't an update.
    static func isUpdate(installed: Bool, installedID: String?, installedRevision: String?,
                         offeredID: String, offeredRevision: String, supported: Bool, offered: Bool) -> Bool {
        guard installed, offered, supported, installedID == offeredID, let installedRevision else { return false }
        return installedRevision != offeredRevision
    }

    static func opensReview(requested: Bool, installed: Bool, isUpdate: Bool, action: ArkFileEditionAction) -> Bool {
        requested && (!installed || isUpdate) && action == .review
    }

    static func replacements(
        for item: ArkFileContentRelease.Item, installed: [String: Receipt], installedIDs: Set<String>
    ) -> [Receipt] {
        installed.values.filter { receipt in
            guard installedIDs.contains(receipt.itemID) else { return false }
            return receipt.itemID == item.itemID || (item.catalog.variantGroup != nil
                && receipt.catalog.variantGroup == item.catalog.variantGroup)
        }.sorted { $0.itemID < $1.itemID }
    }

    static func isCurrent(
        item: ArkFileContentRelease.Item, binding: ArkFileContentReleaseBinding,
        installedEdition: Bool, reviewedReplacements: [Receipt],
        release: ArkFileVerifiedContentRelease?, installed: [String: Receipt], installedIDs: Set<String>
    ) -> Bool {
        guard let release, release.binding == binding, release.release.item(item.itemID) == item,
              item.availability == "available", release.release.isSupported(item),
              reviewedReplacements == replacements(for: item, installed: installed, installedIDs: installedIDs)
        else { return false }
        if installedEdition {
            guard let receipt = installed[item.itemID], installedIDs.contains(item.itemID),
                  receipt.binding == binding, receipt.revisionID == item.revisionID else { return false }
        }
        return true
    }
}

/// A user-initiated catalog check and per-title download manager. Opening this
/// screen only reads local metadata; every network transfer needs an action.
@MainActor
struct ArkFileCurrentDownloadSection: View {
    let journal: ArkFileContentReplacementJournal
    @ObservedObject private var coordinator = ArkFileContentUpdateCoordinator.shared
    @ObservedObject private var installer = ArkFileContentPackInstaller.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showCancel = false
    @State private var showCellularResume = false

    var body: some View {
        Section(journal.removeOnly ? "Removing from this device" : "Current download") {
            Text(journal.request.selections.compactMap { selection in
                guard let catalog = coordinator.available?.release.item(selection.itemID)?.catalog
                    ?? coordinator.installed[selection.itemID]?.catalog else { return nil }
                return ArkFileContentDisplayName.displayName(for: catalog.name, relativePath: catalog.relativePath)
            }.joined(separator: ", ")).font(.headline)
            Text(journal.removeOnly ? "Other downloads and saved places are kept." : Self.phaseLabel(journal.phase))
                .font(.subheadline)
            if journal.request.selections.count > 1 {
                Text("\(journal.completedItemIDs.count) of \(journal.request.selections.count) titles ready")
                    .font(.body.weight(.medium))
            }
            if !journal.removeOnly && coordinator.totalBytes > 0 {
                ProgressView(value: Double(min(coordinator.completedBytes, coordinator.totalBytes)), total: Double(coordinator.totalBytes))
                Text("\(Self.bytes(coordinator.completedBytes)) of \(Self.bytes(coordinator.totalBytes))")
                    .font(.caption).monospacedDigit()
            }
            if let message = coordinator.pausedOperationMessage {
                Text(message).font(.subheadline).foregroundStyle(Color.arkTextPrimary)
            }
            if let message = journal.message { Text(message).font(.caption).foregroundStyle(.secondary) }
            if !journal.removeOnly && !journal.oldFiles.isEmpty {
                Text("The old copy was removed or its removal is in progress. This content is unavailable offline until the replacement finishes.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            let layout = dynamicTypeSize >= .xxLarge
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(spacing: 12))
            layout {
                if coordinator.isBusy {
                    if journal.removeOnly {
                        ProgressView("Removing…")
                    } else {
                        Button("Pause") { coordinator.pause() }
                            .disabled(!coordinator.canPause)
                    }
                } else {
                    Button(journal.requiresRecoveryBarrier ? "Finish Recovery" : journal.removeOnly ? "Finish Removal" : "Resume on Wi-Fi") { coordinator.resume() }
                    if !journal.removeOnly && !journal.requiresRecoveryBarrier {
                        Menu("More") { Button("Resume Using Cellular") { showCellularResume = true } }
                    }
                }
                if dynamicTypeSize < .xxLarge { Spacer() }
                if !journal.removeOnly || coordinator.canCancel {
                    Button("Cancel", role: .destructive) { showCancel = true }
                        .disabled(!coordinator.canCancel)
                }
            }
            .buttonStyle(.borderless)
            .frame(minHeight: 48)
            .disabled(installer.isPerformingOtherOperation)
        }
        .accessibilityIdentifier("arkfile_content_update_progress")
        .confirmationDialog(journal.removeOnly ? "Cancel this removal?" : "Cancel this download?", isPresented: $showCancel, titleVisibility: .visible) {
            Button(journal.removeOnly ? "Cancel removal" : "Cancel & Remove Partial Download", role: .destructive) { Task { await coordinator.cancel() } }
            Button(journal.removeOnly ? "Continue removal" : "Keep Download", role: .cancel) { }
        } message: {
            Text(journal.removeOnly ? "Stop before removing this copy. Your other downloads stay available." :
                "Completed downloads stay available. If you chose to remove the old copy first, cancelling does not restore it. You can choose another download later.")
        }
        .confirmationDialog("Resume using cellular data?", isPresented: $showCellularResume, titleVisibility: .visible) {
            Button("Use Cellular Data") { coordinator.resume(allowsCellular: true) }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This may use a large amount of data, including on Personal Hotspot or Low Data Mode. The exact edition already selected will resume.")
        }
    }

    private static func bytes(_ value: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
    }
    private static func phaseLabel(_ phase: ArkFileContentReplacementJournal.Phase) -> String {
        switch phase {
        case .prepared: "Preparing download"
        case .quiescing: "Finishing active readers"
        case .removing, .recoveryPending: "Finishing removal of the old copy"
        case .removed: "Ready to download the replacement"
        case .downloading: "Downloading"
        case .verifying: "Checking downloaded files"
        case .activating: "Making content available offline"
        case .installed: "Ready offline"
        case .paused: "Paused"
        case .cancelled: "Cancelled"
        case .failed: "Download needs attention"
        }
    }
}

struct ArkFileContentUpdatesView: View {
    @ObservedObject private var coordinator = ArkFileContentUpdateCoordinator.shared
    @ObservedObject private var installer = ArkFileContentPackInstaller.shared
    var initialTargetRelativePath: String?
    var reviewTargetOnOpen = false
    var repairRequested = false
    var openSaved: ((ArkFileLocalContentItem) -> Void)?
    struct PackDownload {
        let entry: ArkFileStarterPackPlan.Entry
        let binding: ArkFileContentReleaseBinding
        let didStart: (UUID) -> Void
    }
    var packDownload: PackDownload?
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var library = ArkFileLocalContentLibrary.shared
    @State private var focusedItemID: String?
    @State private var comparisonTarget: ContentRow?
    @State private var purchaseTarget: ContentRow?
    @State private var pendingAction: ArkFilePackComparisonAction?
    @State private var awaitingOutcome = false
    @State private var rows: [ContentRow] = []
    @State private var legacyIDs: Set<String> = []
    @State private var showingLocalCheckResult = false
    @State private var incompleteMaps: Set<String> = []
    @State private var didFocusTarget = false
    @State private var loaded = false
    @StateObject private var network = NetworkState()
    @State private var review: DownloadReview?
    @State private var availableBytes: Int64?
    @State private var localMessage: String?

    private struct ContentRow: Identifiable {
        let item: ArkFileContentRelease.Item
        let binding: ArkFileContentReleaseBinding
        let createdAt: String
        let contentBytes: Int64
        let downloadBytes: Int64
        let supported: Bool
        let offered: Bool
        let installed: ArkFileContentReleaseProvider.InstalledRevision?
        let isInstalled: Bool
        let isNew: Bool
        var id: String { item.itemID }
        var displayName: String {
            ArkFileContentDisplayName.displayName(for: item.catalog.name, relativePath: item.catalog.relativePath)
        }
        var tier: ArkFileContentTier { item.minimumTier == "complete" ? .complete : .lite }
        var focus: ArkFilePackComparisonFocus {
            item.catalog.type == "map" && tier == .complete ? .mapRegion : .tier(tier)
        }
        var isUpdate: Bool {
            ArkFileEditionReviewPolicy.isUpdate(installed: isInstalled,
                installedID: installed?.itemID, installedRevision: installed?.revisionID,
                offeredID: id, offeredRevision: item.revisionID, supported: supported, offered: offered)
        }
        var status: String {
            if !supported { return "Requires App Update" }
            if !offered { return isInstalled ? "Installed · Download Unavailable" : "Download Unavailable" }
            if isUpdate { return "Update Available" }
            if isInstalled { return "Ready offline" }
            return isNew ? "New Content" : "Not Downloaded"
        }
    }
    private struct DownloadReview: Identifiable {
        let id = UUID()
        let row: ContentRow
        let replaced: [ArkFileContentReleaseProvider.InstalledRevision]
        let switchesVariant: Bool
        let redownload: Bool
        var installedEdition = false
    }

    @ViewBuilder private var downloadContent: some View {
        if let packDownload {
            packDownloadView(packDownload)
        } else {
            contentList
        }
    }

    var body: some View {
        downloadContent
            .task {
            network.startMonitoring()
            await refreshLocalState()
        }
            .onChange(of: coordinator.generation) { _, _ in Task { await refreshLocalState() } }
            .onChange(of: coordinator.isBusy) { _, _ in Task { await refreshLocalState() } }
            .sheet(item: $comparisonTarget, onDismiss: comparisonDismissed) { target in
                ArkFileTitleComparisonSheet(
                    catalog: ArkFileContentReleaseProvider.shared.discoveryCatalog,
                    items: ArkFileLocalContentLibrary.shared.allLibraryItems,
                    focus: target.focus,
                    targetTitle: target.displayName
                ) { action, _ in
                    purchaseTarget = target
                    pendingAction = action
                    comparisonTarget = nil
                }
            }
            .arkFileRestoreOutcomePrompt(
                installer: installer,
                isAwaitingOutcome: $awaitingOutcome,
                chooseDownloads: { _ in focusPurchaseTarget() },
                successActionTitle: purchaseTarget == nil ? "Return to Updates" : "Return to Title",
                cancel: { purchaseTarget = nil }
            )
    }

    // Reuse the title's normal confirmation and purchase checks without
    // presenting an updates browser or asking the reader to find it again.
    @ViewBuilder private func packDownloadView(_ target: PackDownload) -> some View {
        if let review {
            downloadConfirmation(review)
        } else {
            NavigationStack {
                Form {
                    Section {
                        Text(target.entry.title).font(.headline)
                        LabeledContent("Download", value: Self.bytes(target.entry.bytes))
                        if let message = localMessage {
                            Text(message)
                        } else if let row = rows.first(where: { $0.id == focusedItemID }) {
                            if row.isInstalled {
                                Text("Already downloaded. Return to the pack to open it.")
                            } else if !row.offered || !row.supported {
                                Text("This title isn’t available for download.")
                            } else if blocksNewOperation {
                                Text(coordinator.pausedOperationMessage ?? "Wait for the current download to finish.")
                            } else {
                                acquisitionControl(row)
                            }
                        } else {
                            ProgressView("Checking download…")
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color.arkAppBackground)
                .navigationTitle("Download")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
            }
        }
    }

    private func downloadConfirmation(_ selection: DownloadReview) -> some View {
        DownloadReviewSheet(review: selection, availableBytes: availableBytes) { mode, cellular in
            confirmDownload(selection, mode: mode, cellular: cellular)
        }
    }

    private var isTargeted: Bool { initialTargetRelativePath?.isEmpty == false || focusedItemID != nil }

    private var contentList: some View {
        List {
            if let journal = coordinator.journal, !journal.isTerminal {
                ArkFileCurrentDownloadSection(journal: journal)
            }
            if !isTargeted {
                Section {
                    Button {
                        showingLocalCheckResult = false
                        Task { await coordinator.checkForUpdates(); await refreshLocalState() }
                    } label: {
                        HStack {
                            Label("Check for updates", systemImage: "arrow.clockwise")
                            Spacer()
                            if coordinator.isChecking { ProgressView() }
                        }.frame(minHeight: 48)
                    }
                    .disabled(coordinator.isChecking || blocksNewOperation || network.onlineState == .offline)
                    .accessibilityIdentifier("arkfile_check_content_updates")
                    if network.onlineState == .offline {
                        Label("Offline. Connect to check for new editions.", systemImage: "wifi.slash")
                            .font(.subheadline)
                    }
                    if let last = coordinator.lastSuccessfulCheck {
                        Text("Last checked \(last.formatted(date: .abbreviated, time: .shortened))")
                            .font(.subheadline)
                    }
                    Text("Check for new editions of titles on this device. You choose what to download.")
                        .font(.subheadline).foregroundStyle(Color.arkTextPrimary)
                }
            }
            if let message = localMessage ?? coordinator.message, localMessage != nil ||
                coordinator.lastCheckFailed || isTargeted || coordinator.canResume || showingLocalCheckResult {
                Text(message).font(.subheadline).foregroundStyle(Color.arkTextPrimary)
                    .accessibilityIdentifier("arkfile_content_update_message")
            }
            if !loaded {
                ProgressView("Checking saved editions…")
            } else if !filteredRows.isEmpty {
                Section {
                    ForEach(filteredRows) { row in contentRow(row) }
                } header: {
                    Text(isTargeted ? "Selected title" : "Updates available")
                }
                .listRowBackground(Color.arkAppSurface)
            } else if !isTargeted && olderCopies.isEmpty && !coordinator.isChecking && !coordinator.canResume && !coordinator.isBusy {
                if rows.isEmpty || localMessage != nil {
                    Text("The list of editions is unavailable. Try again when online.")
                } else if coordinator.lastSuccessfulCheck != nil && !coordinator.lastCheckFailed && network.onlineState != .offline {
                    Label("No updates found", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.arkInteractiveForeground)
                } else if !coordinator.lastCheckFailed && network.onlineState != .offline {
                    Text("No check yet. Your saved titles work offline.")
                }
            }
            if loaded && !isTargeted && !olderCopies.isEmpty {
                olderCopiesSection
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(.compact)
        .scrollContentBackground(.hidden)
        .background(Color.arkAppBackground)
        .tint(Color.arkInteractiveForeground)
        .navigationTitle(isTargeted ? (repairRequested ? "Repair download" : "Title details") : "Updates")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("arkfile_content_updates")
        .sheet(item: $review) { selection in downloadConfirmation(selection) }
    }

    // Most installations already have a verified edition. An older copy
    // without a recorded hash can still be read. Offer a local check only.
    private var olderCopies: [ContentRow] {
        guard !legacyIDs.isEmpty else { return [] }
        return rows.filter { $0.installed == nil && legacyIDs.contains($0.id) }
    }

    private var olderCopiesSection: some View {
        Section {
            DisclosureGroup {
                Text("You can keep reading these copies. To include one in update checks, identify its edition on this device. Nothing downloads or gets replaced.")
                    .font(.subheadline)
                ForEach(olderCopies) { row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.displayName).font(.headline)
                        identifyEditionButton(row)
                    }
                }
            } label: {
                Label("Older copies (\(olderCopies.count))", systemImage: "books.vertical")
                    .frame(minHeight: 48)
            }
        }
        .listRowBackground(Color.arkAppSurface)
    }

    private func identifyEditionButton(_ row: ContentRow) -> some View {
        Button {
            showingLocalCheckResult = true
            coordinator.verifyLegacy(itemID: row.id)
        } label: {
            Text("Identify saved edition").frame(minHeight: 48)
        }
        .buttonStyle(.borderless)
        .disabled(blocksNewOperation || coordinator.isChecking)
        .accessibilityLabel("Identify saved edition of \(row.displayName)")
        .accessibilityIdentifier("arkfile_verify_legacy_\(row.id)")
    }

    private var filteredRows: [ContentRow] {
        if isTargeted { return rows.filter { $0.id == focusedItemID } }
        return rows.filter(\.isUpdate)
    }

    private var blocksNewOperation: Bool {
        coordinator.isBusy || installer.isBusy || coordinator.canResume
    }
    private var isCheckingAccess: Bool {
        ArkFilePurchasePresentation.shouldBlockForAppleAccountCheck(
            isCheckingApplePurchases: installer.isCheckingApplePurchases,
            hasResolvedCurrentStoreKitProof: installer.hasResolvedCurrentStoreKitProof,
            hasEssentialsAccess: installer.hasSavedLiteAccess,
            hasCompleteAccess: installer.hasSavedCompleteAccess,
            hasLocalPaidContent: installer.hasInstalledOrPartialContent
        )
    }

    private func action(for row: ContentRow) -> ArkFileEditionAction {
        let access = ArkFilePackComparisonActionResolver.resolve(
            tier: row.tier,
            hasEssentialsAccess: installer.hasSavedLiteAccess || installer.hasSavedCompleteAccess,
            hasCompleteAccess: installer.hasSavedCompleteAccess,
            hasResolvedCurrentStoreKitProof: installer.hasResolvedCurrentStoreKitProof,
            hasCurrentEssentialsStoreKitProof: installer.hasCurrentStoreKitProof(for: .lite),
            hasCurrentCompleteStoreKitProof: installer.hasCurrentStoreKitProof(for: .complete)
        )
        let revoked = installer.isLiteAccessRevoked || (row.tier == .complete && installer.isCompleteAccessRevoked)
        return .resolve(
            offered: row.offered, supported: row.supported, blocked: blocksNewOperation, checking: isCheckingAccess,
            pending: installer.hasPendingStoreKitPurchase || installer.entitlementFailureAction == .pendingApproval,
            needsRestore: revoked && !installer.hasAuthoritativeNoPurchase, access: access
        )
    }

    @ViewBuilder private func acquisitionControl(_ row: ContentRow) -> some View {
        switch action(for: row) {
        case .unavailable:
            EmptyView()
        case .inProgress:
            if coordinator.canResume {
                Text("See Current download above to continue.")
            } else {
                Text("Waiting for the current operation to finish.")
            }
        case .checking:
            Label("Checking purchase…", systemImage: "clock")
        case .pending:
            Label("Waiting for Apple approval", systemImage: "clock")
        case .restore:
            Button("Restore Purchases") { restore(for: row) }
                .accessibilityIdentifier("arkfile_restore_content_\(row.id)")
        case .compare:
            Button {
                comparisonTarget = row
            } label: {
                Label(ArkFileLockedContentPresentation.browseTitle(
                    tier: row.tier, ownsEssentials: installer.hasSavedLiteAccess
                ), systemImage: "lock")
                .fixedSize(horizontal: false, vertical: true)
            }
            .tint(Color.arkLockedForeground)
            .accessibilityIdentifier("arkfile_compare_content_\(row.id)")
        case .review:
            if network.onlineState == .offline && (row.isUpdate || !row.isInstalled || repairRequested) {
                Label("Connect to download", systemImage: "wifi.slash")
            } else if row.isUpdate || !row.isInstalled || repairRequested {
                Button(row.isUpdate ? "Review update" : repairRequested ? "Review repair" : "Review download") {
                    prepareReview(row)
                }
                .frame(minHeight: 48)
                .accessibilityIdentifier("arkfile_review_content_\(row.id)")
            }
        }
    }

    @ViewBuilder private func contentRow(_ row: ContentRow) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !repairRequested, row.isInstalled, let path = row.installed?.catalog.relativePath,
               let openSaved, let copy = library.allItems.first(where: {
                   ArkFileContentReleaseVerifier.canonicalPath($0.relativePath) == ArkFileContentReleaseVerifier.canonicalPath(path)
               }) {
                Button { openSaved(copy) } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(row.displayName).font(.headline).foregroundStyle(Color.arkTextPrimary)
                        Label("Open saved copy", systemImage: copy.type == .map ? "map" : "book")
                            .font(.body.weight(.medium)).foregroundStyle(Color.arkInteractiveForeground)
                    }
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("arkfile_update_open_\(row.id)")
            } else {
                Text(row.displayName).font(.headline)
            }
            let status = repairRequested && row.isInstalled && !row.isUpdate ? "Saved copy" : row.status
            Text("\(incompleteMaps.contains(row.id) ? "Map incomplete" : status) · \(Self.bytes(row.contentBytes))")
                .font(.subheadline).foregroundStyle(row.isUpdate ? Color.arkInteractiveForeground : .secondary)
            if row.isUpdate {
                Text("You can keep reading your saved copy until you choose to replace it.")
                    .font(.subheadline)
                if let installed = row.installed, installed.catalog.name != row.item.catalog.name {
                    Text("Replaces \(installed.catalog.name)").font(.subheadline)
                }
                Text("Download up to \(Self.bytes(row.downloadBytes))").font(.body.weight(.medium))
                if !row.item.publicNotice.changesMade.isEmpty {
                    Text(row.item.publicNotice.changesMade).font(.subheadline)
                }
            }
            if let summary = row.item.catalog.summary, !summary.isEmpty {
                Text(summary).font(.subheadline).foregroundStyle(Color.arkTextPrimary)
            }
            if let variant = row.item.catalog.variantLabel {
                Text(variant).font(.caption).foregroundStyle(.secondary)
            }
            if legacyIDs.contains(row.id) {
                identifyEditionButton(row)
                Text("This checks only the copy on this device. Nothing downloads or gets replaced.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            acquisitionControl(row)
                .font(.subheadline.weight(.medium))
                .buttonStyle(.bordered)
            NavigationLink("Source & Notice") { ArkFilePublicContentNoticeView(notice: row.item.publicNotice) }
                .font(.body).frame(minHeight: 48)
            if repairRequested && row.isInstalled && (row.isUpdate || !row.offered || !row.supported)
                && !blocksNewOperation && (!row.offered || !row.supported || action(for: row) == .review) {
                Button("Review repair of the saved edition") { prepareInstalledReview(row) }
                    .font(.subheadline)
            }
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 6)
    }
    private func comparisonDismissed() {
        guard let action = pendingAction else { return }
        pendingAction = nil
        if coordinator.canResume {
            focusPurchaseTarget()
            return
        }
        switch action {
        case .manageDownloads:
            focusPurchaseTarget()
        case .restorePurchases:
            restore(for: purchaseTarget)
        case .purchase(let tier):
            guard let target = purchaseTarget,
                  actionIsCurrent(target), !blocksNewOperation,
                  tier == .complete || target.tier == .lite else {
                localMessage = "The selection changed. Check this title again before buying."
                purchaseTarget = nil
                return
            }
            awaitingOutcome = installer.purchasePackWithoutDownload(tier: tier)
            if !awaitingOutcome { purchaseTarget = nil }
        }
    }

    private func restore(for row: ContentRow?) {
        guard !blocksNewOperation, installer.restoreOwnedPacks() else { return }
        purchaseTarget = row
        awaitingOutcome = true
    }

    // A partial restore also returns to the title. Live access determines
    // whether to offer its upgrade or review.
    private func focusPurchaseTarget() {
        guard let target = purchaseTarget else { return }
        purchaseTarget = nil
        if let current = rows.first(where: { $0.id == target.id }) {
            focusedItemID = current.id
            if current.binding != target.binding || current.item != target.item {
                localMessage = ArkFileContentReleaseError.staleSelection.localizedDescription
            }
        } else {
            localMessage = "This title is no longer available in the catalog."
        }
    }

    private func actionIsCurrent(_ row: ContentRow) -> Bool {
        guard let available = coordinator.available else { return false }
        return row.binding == available.binding && available.release.item(row.id) == row.item
            && row.item.availability == "available" && available.release.isSupported(row.item)
    }

    private func prepareReview(_ row: ContentRow) {
        guard action(for: row) == .review, actionIsCurrent(row) else {
            localMessage = ArkFileContentReleaseError.staleSelection.localizedDescription
            return
        }
        let replaced = ArkFileEditionReviewPolicy.replacements(
            for: row.item, installed: coordinator.installed, installedIDs: coordinator.installedItemIDs()
        )
        review = .init(row: row, replaced: replaced,
            switchesVariant: replaced.contains { $0.itemID != row.id }, redownload: row.isInstalled && !row.isUpdate)
    }

    private func prepareInstalledReview(_ row: ContentRow) {
        guard let receipt = row.installed,
              let verified = try? ArkFileContentReleaseProvider.shared.verifiedRelease(receipt.binding),
              let item = verified.release.item(row.id), item.revisionID == receipt.revisionID,
              item.availability == "available", verified.release.isSupported(item) else {
            localMessage = "The saved edition could not be verified. Check for content updates before trying again."
            return
        }
        let saved = ContentRow(item: item, binding: verified.binding, createdAt: verified.release.createdAt,
            contentBytes: verified.release.itemBytes(item),
            downloadBytes: verified.release.files(for: Set(item.groupIDs)).reduce(0) { $0 + $1.sizeBytes },
            supported: verified.release.isSupported(item), offered: true, installed: receipt, isInstalled: true, isNew: false)
        switch action(for: saved) {
        case .review:
            review = .init(row: saved, replaced: [receipt], switchesVariant: false, redownload: true,
                           installedEdition: true)
        case .restore:
            restore(for: row)
        case .compare:
            // A withdrawn edition cannot be promised as part of a new purchase.
            localMessage = "Restore Purchases to check access to your installed edition."
        default:
            localMessage = "Wait for the current operation to finish, then check this edition again."
        }
    }

    private func confirmDownload(
        _ selection: DownloadReview, mode: ArkFileContentRevisionSelection.Mode, cellular: Bool
    ) -> String? {
        if let message = coordinator.pausedOperationMessage { return message }
        guard !blocksNewOperation else { return "Finish or cancel the current download before starting another." }
        let row = selection.row
        guard action(for: row) == .review else {
            return "Check your Apple purchases before reviewing this download again."
        }
        let provider = ArkFileContentReleaseProvider.shared
        let snapshot = provider.snapshot
        if let target = packDownload {
            guard target.entry.id == row.id, target.binding == row.binding,
                  target.entry.revisionID == row.item.revisionID, mode == .staged,
                  selection.replaced.isEmpty, !row.isInstalled,
                  ArkFileStarterPackPlan.currentPlans().contains(where: {
                      $0.canDownloadIndividually(target.entry, binding: target.binding)
                  }) else {
                return ArkFileContentReleaseError.staleSelection.localizedDescription
            }
        }
        let edition = selection.installedEdition ? (try? provider.verifiedRelease(row.binding)) : snapshot.available
        guard ArkFileEditionReviewPolicy.isCurrent(
            item: row.item, binding: row.binding, installedEdition: selection.installedEdition,
            reviewedReplacements: selection.replaced, release: edition,
            installed: snapshot.installed, installedIDs: coordinator.installedItemIDs()
        ) else {
            return ArkFileContentReleaseError.staleSelection.localizedDescription
        }
        let request = ArkFileContentReleaseRequest(
            id: UUID(), binding: row.binding, tier: row.tier,
            selections: [.init(itemID: row.id, revisionID: row.item.revisionID, mode: mode)],
            confirmedAt: Date()
        )
        coordinator.install(request: request, allowsCellular: cellular)
        if let packDownload {
            guard coordinator.journal?.request.id == request.id else {
                return coordinator.message ?? "Another download may already be in progress."
            }
            packDownload.didStart(request.id)
        }
        return nil
    }

    private func refreshLocalState() async {
        defer { if !Task.isCancelled { loaded = true } }
        availableBytes = await Task.detached(priority: .utility) {
            try? ArkFileContentStoragePreflight.availableCapacityForDownload()
        }.value
        guard !Task.isCancelled else { return }
        do { try coordinator.migrateKnownInstalledContent(); localMessage = nil }
        catch { localMessage = error.localizedDescription }
        let snapshot = ArkFileContentReleaseProvider.shared.snapshot
        let installedIDs = coordinator.installedItemIDs()
        incompleteMaps = coordinator.incompleteMapIDs(excluding: installedIDs)
        legacyIDs = coordinator.legacyItemIDs()
        let baselinePaths = Set((try? ArkFileContentCatalog.loadBundled().allItems.map(\.normalizedRelativePath)) ?? [])
        var result: [ContentRow] = []
        if let verified = snapshot.available {
            result = verified.release.items.map { item in
                let installed = snapshot.installed[item.itemID]
                return ContentRow(item: item, binding: verified.binding, createdAt: verified.release.createdAt,
                    contentBytes: verified.release.itemBytes(item),
                    downloadBytes: verified.release.files(for: Set(item.groupIDs)).reduce(0) { $0 + $1.sizeBytes },
                    supported: verified.release.isSupported(item), offered: item.availability == "available",
                    installed: installed, isInstalled: installedIDs.contains(item.itemID),
                    isNew: installed == nil && verified.release.group(item.primaryGroupID)?.kind != "map-core"
                        && !baselinePaths.contains(item.catalog.relativePath))
            }
        }
        let currentIDs = Set(result.map(\.id))
        for receipt in snapshot.installed.values where !currentIDs.contains(receipt.itemID) {
            guard let verified = try? ArkFileContentReleaseProvider.shared.verifiedRelease(receipt.binding),
                  let item = verified.release.item(receipt.itemID) else { continue }
            result.append(.init(item: item, binding: verified.binding, createdAt: verified.release.createdAt,
                contentBytes: verified.release.itemBytes(item),
                downloadBytes: verified.release.files(for: Set(item.groupIDs)).reduce(0) { $0 + $1.sizeBytes },
                supported: verified.release.isSupported(item), offered: false, installed: receipt,
                isInstalled: installedIDs.contains(item.itemID), isNew: false))
        }
        rows = result.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        if let target = packDownload {
            guard let row = rows.first(where: { $0.id == target.entry.id }),
                  row.binding == target.binding, row.item.revisionID == target.entry.revisionID,
                  row.item.catalog.relativePath == target.entry.relativePath else {
                localMessage = ArkFileContentReleaseError.staleSelection.localizedDescription
                return
            }
            focusedItemID = row.id
            if !didFocusTarget && !row.isInstalled && action(for: row) == .review {
                prepareReview(row)
            }
            didFocusTarget = true
            return
        }
        if let focusedItemID, !rows.contains(where: { $0.id == focusedItemID }) {
            self.focusedItemID = nil
            localMessage = "This title is no longer available in the catalog."
        }
        if !didFocusTarget, let path = initialTargetRelativePath {
            didFocusTarget = true
            let targetID = ArkFileEditionReviewPolicy.targetID(
                path: path, items: rows.map(\.item), installed: snapshot.installed
            )
            if let row = rows.first(where: { $0.id == targetID }) {
                focusedItemID = row.id
                // Only a preceding explicit download action opens review.
                // Purchase changes, refreshes and resume never reopen it.
                if ArkFileEditionReviewPolicy.opensReview(
                    requested: reviewTargetOnOpen, installed: row.isInstalled,
                    isUpdate: row.isUpdate, action: action(for: row)
                ) {
                    prepareReview(row)
                }
            } else {
                localMessage = "This title is no longer available in the catalog."
            }
        }
    }
    private static func bytes(_ value: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
    }

    private struct DownloadReviewSheet: View {
        let review: DownloadReview
        let availableBytes: Int64?
        let start: (ArkFileContentRevisionSelection.Mode, Bool) -> String?
        @State private var reviewError: String?
        @Environment(\.dismiss) private var dismiss
        @State private var mode: ArkFileContentRevisionSelection.Mode = .staged
        @State private var useCellular = false
        @State private var confirmedRemoval = false
        private var supportsDeleteFirst: Bool { review.row.item.catalog.type == "zim" }
        private var removesFirst: Bool { supportsDeleteFirst && (review.switchesVariant || mode == .deleteFirst) }
        private var additionalFreeBytes: Int64? {
            guard let availableBytes else { return nil }
            let reclaimable = removesFirst ? review.replaced.flatMap(\.files).reduce(Int64(0)) { $0 + $1.sizeBytes } : 0
            let required = ArkFileContentReplacementStoragePolicy.requiredFreeBytes(
                remainingBytes: review.row.downloadBytes, reclaimableBytes: reclaimable)
            return max(0, required - max(0, availableBytes))
        }
        var body: some View {
            NavigationStack {
                Form {
                    Section {
                        Text(review.row.displayName).font(.headline)
                        Text(review.row.item.catalog.summary ?? review.row.item.catalog.subcategory)
                        LabeledContent("Available copy", value: bytes(review.row.contentBytes))
                        LabeledContent("Download", value: "Up to \(bytes(review.row.downloadBytes))")
                        if let date = ISO8601DateFormatter().date(from: review.row.createdAt) {
                            LabeledContent("Catalog published", value: date.formatted(date: .abbreviated, time: .omitted))
                        }
                        if let availableBytes { LabeledContent("Free storage", value: bytes(availableBytes)) }
                        if let additionalFreeBytes {
                            LabeledContent("Additional free space needed",
                                           value: additionalFreeBytes == 0 ? "None estimated" : "Up to \(bytes(additionalFreeBytes))")
                            Text("This estimate includes a download buffer. ArkFile checks available space again before downloading.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if !review.replaced.isEmpty {
                        Section("Downloaded content") {
                            ForEach(review.replaced, id: \.itemID) { receipt in
                                LabeledContent(receipt.catalog.name, value: bytes(receipt.files.reduce(0) { $0 + $1.sizeBytes }))
                            }
                            if review.redownload { Text("This downloads the exact same edition again.") }
                            if review.switchesVariant && supportsDeleteFirst {
                                Text("Switching variants removes the downloaded variant before downloading your new choice.")
                            } else if supportsDeleteFirst {
                                Picker("Replacement", selection: $mode) {
                                    Text("Keep current copy until ready").tag(ArkFileContentRevisionSelection.Mode.staged)
                                    Text("Remove current copy first").tag(ArkFileContentRevisionSelection.Mode.deleteFirst)
                                }
                                .pickerStyle(.inline)
                            }
                            if removesFirst {
                                Text("The old copy will be deleted after ArkFile confirms the replacement is available to download. It will be unavailable offline until the new copy finishes. Pausing or cancelling will not restore the deleted copy.")
                                    .foregroundStyle(.secondary)
                                Toggle("I understand this content will be temporarily unavailable", isOn: $confirmedRemoval)
                                    .accessibilityIdentifier("arkfile_confirm_content_removal")
                            } else {
                                Text("The downloaded copy stays available while its replacement downloads. Your device needs room for both copies until the replacement is ready.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        Toggle("Allow Cellular Data", isOn: $useCellular)
                    } footer: {
                        Text("Large downloads can use substantial data. This also applies to Personal Hotspot and Low Data Mode. Leave this off to use the standard Wi-Fi check.")
                    }
                    Section {
                        NavigationLink("Source & Notice") { ArkFilePublicContentNoticeView(notice: review.row.item.publicNotice) }
                        Button(removesFirst ? "Remove Old Copy & Download" : review.redownload ? "Repair download" : "Start Download") {
                            if let message = start(removesFirst ? .deleteFirst : .staged, useCellular) {
                                reviewError = message
                            } else {
                                dismiss()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.arkPrimary)
                        .controlSize(.large)
                        .disabled(removesFirst && !confirmedRemoval)
                        .accessibilityIdentifier("arkfile_confirm_content_download")
                    } footer: {
                        Text("Your saved links stay on this device. ArkFile checks your purchase, download availability, and storage before transferring content.")
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color.arkAppBackground)
                .tint(Color.arkInteractiveForeground)
                .alert("Download not started", isPresented: Binding(
                    get: { reviewError != nil }, set: { if !$0 { reviewError = nil } }
                )) {
                    Button("Return to Title") { dismiss() }
                } message: {
                    Text(reviewError ?? "")
                }
                .navigationTitle(review.switchesVariant ? "Review Variant Change" : review.row.isUpdate ? "Review Content Update" : "Review Download")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            }
        }
    }
}

struct ArkFilePublicContentNoticeView: View {
    let notice: ArkFileContentPublicNotice
    var body: some View {
        List {
            Section("Source") {
                Text(notice.sourceTitle).font(.headline)
                if !notice.creators.isEmpty { Text(notice.creators.joined(separator: ", ")) }
                if let publisher = notice.publisher { LabeledContent("Publisher", value: publisher) }
                if let value = notice.canonicalURL, let url = URL(string: value) { Link("Original Source", destination: url) }
            }
            Section("Attribution") { Text(notice.attributionText) }
            Section("Changes") { Text(notice.changesMade) }
            Section("Rights & License") {
                Text(notice.rightsSummary)
                if let name = notice.licenseName { Text(name) }
                if let value = notice.licenseURL, let url = URL(string: value) { Link("License Terms", destination: url) }
                ForEach(notice.internalNoticePaths ?? [], id: \.self) { Text("Included notice: \($0)").font(.caption) }
            }
        }
        .navigationTitle("Source & Notice")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
