// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

private func packSize(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

struct ArkFileStarterPackChoices: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let plans: [ArkFileStarterPackPlan]
    let open: (ArkFileStarterPackPlan) -> Void

    var body: some View {
        if let basics = plans.first(where: { $0.pack == .emergency }) {
            Section {
                choice(basics)
                    .listRowSeparator(.hidden)
            } header: {
                packHeading(basics.missingIDs.isEmpty ? "Emergency" : "Start here", showsWaves: true)
            }
        }
        let others = plans.filter { $0.pack != .emergency }
        if !others.isEmpty {
            Section {
                ForEach(others) { plan in choice(plan) }
            } header: {
                packHeading(plans.first?.pack == .emergency ? "More small packs" : "Small packs")
            }
        }
        VStack(alignment: .leading, spacing: 6) {
            Text("Included in your library. Choose individual titles before downloading.")
            if plans.count < ArkFileStarterPack.allCases.count {
                Text("Some packs aren’t available in this catalog. Search by title to find individual guides.")
            }
        }
        .font(.footnote)
        .foregroundStyle(Color.arkTextMuted)
        .fixedSize(horizontal: false, vertical: true)
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 12, trailing: 16))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func packHeading(_ title: String, showsWaves: Bool = false) -> some View {
        HStack {
            Text(title)
                .font(.caption.bold())
                .tracking(1.3)
                .textCase(.uppercase)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if showsWaves && !dynamicTypeSize.isAccessibilitySize {
                ArkFileHorizonWaves()
                    .frame(width: 52, height: 9)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(Color.arkEmber)
        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
    }

    private func choice(_ plan: ArkFileStarterPackPlan) -> some View {
        let featured = plan.pack == .emergency
        let titleColor = featured ? Color.arkFoam : Color.arkTextPrimary
        let detailColor = featured ? Color.arkFoam.opacity(0.90) : Color.arkTextMuted
        let layout = dynamicTypeSize >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        let artSize: CGFloat = featured ? 72 : 59
        return Button {
            open(plan)
        } label: {
            HStack(spacing: 8) {
                layout {
                    ArkFilePackIllustration(pack: plan.pack)
                        .frame(width: artSize, height: artSize)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(plan.pack.title)
                            .font(.system(featured ? .title3 : .headline, design: .serif, weight: .bold))
                            .foregroundStyle(titleColor)
                        Text(plan.pack.subtitle)
                            .font(.subheadline)
                        Text(summary(plan))
                            .font(.footnote.weight(.medium).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.bold())
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(detailColor)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, featured ? 12 : 0)
            .padding(.vertical, 16)
            .background(featured ? Color.arkHorizon : Color.clear, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(Color.arkAppBorder)
        .accessibilityHint("Review titles and download size")
        .accessibilityIdentifier("arkfile_starter_pack_\(plan.pack.rawValue)")
    }

    private func summary(_ plan: ArkFileStarterPackPlan) -> String {
        if plan.individualDownloadCount > 0 {
            return "\(plan.items.filter(\.isOnDevice).count) of \(plan.items.count) ready offline"
        }
        let missing = plan.missingIDs
        if missing.isEmpty { return "Ready offline" }
        let count = missing.count == 1 ? "1 title" : "\(missing.count) titles"
        let label = missing.count == plan.items.count ? count : "\(count) to download"
        return "\(label) · \(packSize(plan.bytes(for: missing)))"
    }
}

/// Recheck older library copies on tap. Newly completed downloads must
/// match the exact receipt and request that this review submitted.
enum ArkFileStarterPackReader {
    static func canOfferOpen(_ entry: ArkFileStarterPackPlan.Entry, completedIDs: [String]) -> Bool {
        entry.isOnDevice || completedIDs.contains(entry.id)
    }

    static func resolve(
        _ entry: ArkFileStarterPackPlan.Entry, binding: ArkFileContentReleaseBinding,
        completedIDs: [String], receipt: ArkFileContentReleaseProvider.InstalledRevision?,
        library: [ArkFileLocalContentItem],
        identity: (URL) -> ArkFileInstalledContentAccess.CommittedArtifactIdentity?
    ) -> ArkFileLocalContentItem? {
        guard canOfferOpen(entry, completedIDs: completedIDs) else { return nil }
        if case .savedCopy(let saved) = entry.status {
            let current = ArkFileStarterPackPlan.readableCopy(
                at: entry.relativePath, type: saved.type.rawValue, in: library
            )
            return current == saved ? current : nil
        }
        guard let receipt, receipt.itemID == entry.id,
              entry.isOnDevice || (receipt.binding == binding && receipt.revisionID == entry.revisionID),
              receipt.files.count == 1, let file = receipt.files.first,
              file.relativePath == receipt.catalog.relativePath else { return nil }
        let canonical = ArkFileContentReleaseVerifier.canonicalPath
        let path = canonical(file.relativePath)
        let matches = library.filter { !$0.isBundledSampleAsset && !$0.isSampleContent && canonical($0.relativePath) == path }
        guard matches.count == 1, let local = matches.first,
              local.type == .pdf || local.type == .htmlBook,
              local.type.rawValue == receipt.catalog.type, local.sizeBytes == file.sizeBytes,
              let artifact = identity(local.url),
              artifact.byteCount == file.sizeBytes, artifact.sha256 == file.sha256 else { return nil }
        return local
    }

    static func guideIDs(for pack: ArkFileStarterPack) -> [String] {
        switch pack {
        case .power: ["power-priority", "food-safety"]
        case .water: ["water-treatment"]
        default: []
        }
    }
}

@MainActor
struct ArkFileStarterPackReviewView: View {
    @State private var plan: ArkFileStarterPackPlan
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var installer = ArkFileContentPackInstaller.shared
    @ObservedObject private var updates = ArkFileContentUpdateCoordinator.shared
    @State private var selected: Set<String>
    @State private var allowsCellular = false
    @State private var availableBytes: Int64?
    @State private var requestID: UUID?
    @State private var error: String?
    @State private var showCancel = false
    @State private var opening: ArkFileStarterPackPlan.Entry?
    @State private var reader: ArkFileContentReaderDestination?
    @State private var showOpenError = false
    @State private var individualDownload: ArkFileStarterPackPlan.Entry?
    @State private var refreshID: UUID?

    init(plan: ArkFileStarterPackPlan) {
        _plan = State(initialValue: plan)
        _selected = State(initialValue: plan.missingIDs)
    }

    private var bytes: Int64 { plan.bytes(for: selected) }
    private var blockedByStorage: Bool {
        guard let availableBytes, bytes > 0 else { return false }
        return !ArkFileContentReplacementStoragePolicy.hasCapacity(availableBytes, remainingBytes: bytes)
    }
    private var unavailableReason: String? {
        if updates.isBusy || updates.canResume || installer.isBusy ||
            installer.canCancelPausedDownloadRequest || installer.queuedDownloadCount > 0 {
            return "Finish or cancel the current download before starting another."
        }
        if installer.isCheckingApplePurchases || !installer.hasResolvedCurrentStoreKitProof {
            return "Checking your purchase…"
        }
        guard (installer.hasSavedLiteAccess || installer.hasSavedCompleteAccess),
              !installer.isLiteAccessRevoked,
              installer.hasCurrentStoreKitProof(for: .lite) else {
            return "Connect to verify your purchase. If needed, restore purchases in Settings."
        }
        if blockedByStorage {
            let needed = ArkFileContentReplacementStoragePolicy.requiredFreeBytes(remainingBytes: bytes)
            return "ArkFile needs \(packSize(needed)) free, including working space. Choose fewer titles or free up space."
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            List {
                if let requestID {
                    if let journal = updates.journal, journal.request.id == requestID {
                        progress(journal)
                    } else {
                        Text("This download has changed. Reopen the pack to see your saved titles.")
                    }
                } else {
                    guideLinks
                    selection
                    if dynamicTypeSize.isAccessibilitySize && !plan.missingIDs.isEmpty {
                        Section { downloadButton.listRowInsets(EdgeInsets()) }
                    }
                }
            }
            .listSectionSpacing(.compact)
            .scrollContentBackground(.hidden)
            .background(Color.arkAppBackground)
            .arkHorizonTitle(plan.pack.title)
            .navigationDestination(item: $reader) { destination in
                ArkFileContentViewer(
                    item: destination.item,
                    initialBookmark: destination.bookmark,
                    openContentItem: { item, bookmark in
                        reader = ArkFileContentReaderDestination(item: item, bookmark: bookmark)
                    },
                    returnsToPack: true
                )
                .id(destination.id)
            }
            .task(id: opening?.id) {
                if let opening { await open(opening) }
            }
            .sheet(item: $individualDownload, onDismiss: { refreshID = UUID() }) { item in
                ArkFileContentUpdatesView(packDownload: .init(entry: item, binding: plan.binding) { id in
                    requestID = id
                })
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !dynamicTypeSize.isAccessibilitySize, requestID == nil, !plan.missingIDs.isEmpty {
                    downloadButton
                }
            }
            .onChange(of: updates.isBusy) { _, busy in
                if !busy { refreshID = UUID() }
            }
            .task(id: refreshID) {
                availableBytes = await Task.detached(priority: .utility) {
                    try? ArkFileContentStoragePreflight.availableCapacityForDownload()
                }.value
                if refreshID != nil { await refreshPlan() }
            }
            .alert("Review your choices again", isPresented: Binding(
                get: { error != nil }, set: { if !$0 { error = nil } }
            )) {
                Button("Back to packs") { dismiss() }
            } message: { Text(error ?? "") }
            .alert("Couldn’t open this copy", isPresented: $showOpenError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The saved file may have changed. Check the title’s download options in this pack.")
            }
            .alert("Cancel this download?", isPresented: $showCancel) {
                Button("Keep Downloading", role: .cancel) {}
                Button("Cancel Download", role: .destructive) {
                    guard updates.journal?.request.id == requestID, updates.canCancel else { return }
                    Task { await updates.cancel() }
                }
            } message: { Text("Completed titles stay on this device. Unfinished downloads are cancelled and their partial files are removed.") }
        }
    }

    @ViewBuilder private var selection: some View {
        Section {
            let ordered = plan.items.filter(\.isOnDevice) + plan.items.filter { !$0.isOnDevice }
            ForEach(ordered) { item in
                if item.status == .missing {
                    Button {
                        if !selected.insert(item.id).inserted { selected.remove(item.id) }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: selected.contains(item.id) ? "checkmark.circle.fill" : "circle")
                                .font(.title2).foregroundStyle(Color.arkInteractiveForeground)
                                .accessibilityHidden(true)
                            titleRow(item.title, detail: "Download · \(packSize(item.bytes))")
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected.contains(item.id) ? .isSelected : [])
                    .accessibilityIdentifier("arkfile_starter_item_\(item.id)")
                } else if item.isOnDevice {
                    openButton(item)
                } else {
                    Button {
                        individualDownload = item
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.down.circle").font(.title2).accessibilityHidden(true)
                            titleRow(item.title, detail: "Download · \(packSize(item.bytes))")
                            Image(systemName: "chevron.right").font(.footnote).accessibilityHidden(true)
                        }
                        .foregroundStyle(Color.arkInteractiveForeground)
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("arkfile_starter_individual_\(item.id)")
                }
            }
        } header: {
            if !plan.missingIDs.isEmpty {
                Text("Choose titles")
                    .font(.caption.bold())
                    .tracking(1.3)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.arkEmber)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .listRowBackground(Color.arkAppSurface)
        if !plan.missingIDs.isEmpty {
            Section {
                Toggle("Allow cellular data", isOn: $allowsCellular).tint(Color.arkPrimary)
            } footer: {
                Text(allowsCellular ? "Data charges may apply to this download." :
                        "Wi-Fi only. Personal Hotspot and Low Data Mode can pause downloads.")
            }
            .listRowBackground(Color.arkAppSurface)
        }
    }

    @ViewBuilder private var guideLinks: some View {
        let ids = ArkFileStarterPackReader.guideIDs(for: plan.pack)
        if !ids.isEmpty {
            Section("Free Survival Guide · Works offline") {
                ForEach(ids, id: \.self) { id in
                    if let title = ArkFileSurvivalGuideContent.sections.lazy.flatMap(\.blocks)
                        .first(where: { $0.id == id })?.title {
                        NavigationLink {
                            ArkFileSurvivalGuideView(initialBlockID: id)
                        } label: {
                            Label(title, systemImage: "book")
                                .foregroundStyle(Color.arkInteractiveForeground)
                        }
                        .accessibilityIdentifier("arkfile_starter_guide_\(id)")
                    }
                }
            }
            .listRowBackground(Color.arkAppSurface)
        }
    }

    private func openButton(_ item: ArkFileStarterPackPlan.Entry) -> some View {
        Button {
            opening = item
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "book").accessibilityHidden(true)
                titleRow(item.title, detail: "Open offline")
                if opening?.id == item.id {
                    ProgressView()
                } else {
                    Image(systemName: "chevron.right").font(.footnote).accessibilityHidden(true)
                }
            }
            .foregroundStyle(Color.arkInteractiveForeground)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(opening != nil)
        .accessibilityIdentifier("arkfile_starter_open_\(item.id)")
    }

    // A single-title download can finish before or after its sheet closes.
    // Keep the user's choices, never add a newly missing title to a pending request.
    private func refreshPlan() async {
        guard !updates.isBusy else { return }
        await ArkFileLocalContentLibrary.shared.refresh()
        if let requestID, let journal = updates.journal, journal.request.id == requestID,
           !journal.isTerminal { return }
        guard !Task.isCancelled, !updates.isBusy,
              let current = ArkFileStarterPackPlan.currentPlans().first(where: { $0.id == plan.id }),
              current.binding == plan.binding else { return }
        selected.formIntersection(current.missingIDs)
        plan = current
        requestID = nil
    }

    private func open(_ entry: ArkFileStarterPackPlan.Entry) async {
        defer { opening = nil }
        let intent = ArkFileReaderOpenIntentCoordinator.shared.beginForCurrentReader()
        // Commitment can be published before the local scanner finishes.
        // Refresh on demand, then revalidate this row without any purchase check.
        let library = ArkFileLocalContentLibrary.shared
        await library.refresh()
        guard !Task.isCancelled, ArkFileReaderOpenIntentCoordinator.shared.isCurrent(intent) else { return }
        let completed = requestID == updates.journal?.request.id ? updates.journal?.completedItemIDs : nil
        guard let item = ArkFileStarterPackReader.resolve(
            entry, binding: plan.binding, completedIDs: completed ?? [],
            receipt: updates.installed[entry.id], library: library.allItems,
            identity: { url in
                guard ArkFileInstalledContentAccess.resolvedURLForReading(url) != nil else { return nil }
                return ArkFileInstalledContentAccess.committedArtifactIdentity(for: url)
            }
        ) else {
            refreshID = UUID()
            showOpenError = true
            return
        }
        let bookmark = ArkFileReadingHistory.shared.availableEntries(in: [item]).first
        reader = ArkFileContentReaderDestination(item: item, bookmark: bookmark)
    }

    private func titleRow(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.body.weight(.medium)).foregroundStyle(Color.arkTextPrimary)
            Text(detail).font(.subheadline.monospacedDigit()).foregroundStyle(Color.arkInteractiveForeground)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
    }

    private var downloadLabel: String {
        guard !selected.isEmpty else { return "Select a title" }
        let count = selected.count == 1 ? "1 title" : "\(selected.count) titles"
        return "Download \(count) · \(packSize(bytes))"
    }

    private var downloadButton: some View {
        VStack(spacing: 8) {
            if let reason = unavailableReason {
                Text(reason).font(.footnote).foregroundStyle(Color.arkTextMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: start) {
                Text(downloadLabel)
                    .font(.headline)
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 12))
            .tint(Color.arkPrimary)
            .disabled(selected.isEmpty || unavailableReason != nil)
            .accessibilityIdentifier("arkfile_starter_download")
        }
        .padding()
        .background(.regularMaterial)
    }

    private func start() {
        guard requestID == nil, unavailableReason == nil, !selected.isEmpty else { return }
        do {
            guard let verified = updates.available,
                  ArkFileStarterPackPlan.currentPlans().first(where: { $0.id == plan.id }) == plan else {
                throw ArkFileContentReleaseError.staleSelection
            }
            let request = try plan.request(for: selected, verified: verified)
            updates.install(request: request, allowsCellular: allowsCellular)
            guard updates.journal?.request.id == request.id else {
                error = updates.message ?? "Another download may already be in progress."
                return
            }
            requestID = request.id
        } catch {
            self.error = error.localizedDescription
        }
    }

    @ViewBuilder private func progress(_ journal: ArkFileContentReplacementJournal) -> some View {
        Section {
            if journal.phase == .installed {
                Label("Ready offline", systemImage: "checkmark.circle.fill").font(.headline)
            } else if journal.phase == .cancelled {
                Text(journal.message ?? "Download cancelled. Completed titles stay on this device.")
            } else {
                Text(updates.isBusy ? "Downloading" : "Download paused").font(.headline)
                Text("\(journal.completedItemIDs.count) of \(journal.request.selections.count) selected titles ready")
                    .font(.subheadline.weight(.medium))
                if updates.totalBytes > 0 {
                    ProgressView(value: Double(min(updates.completedBytes, updates.totalBytes)), total: Double(updates.totalBytes))
                    Text("\(packSize(updates.completedBytes)) of \(packSize(updates.totalBytes))")
                        .font(.footnote.monospacedDigit())
                }
                if let message = journal.message ?? updates.pausedOperationMessage {
                    Text(message).font(.subheadline)
                }
                if updates.canPause { Button("Pause") { updates.pause() } }
                if updates.canResume {
                    Button(journal.requiresRecoveryBarrier ? "Finish recovery" : "Resume on Wi-Fi") {
                        updates.resume()
                    }.disabled(installer.isPerformingOtherOperation)
                }
                Button("Cancel Download", role: .destructive) { showCancel = true }
                    .disabled(!updates.canCancel || installer.isPerformingOtherOperation)
            }
        }
        Section("Your titles") {
            ForEach(plan.items.filter { entry in
                entry.isOnDevice || journal.request.selections.contains { $0.itemID == entry.id }
            }) { item in
                if ArkFileStarterPackReader.canOfferOpen(item, completedIDs: journal.completedItemIDs) {
                    openButton(item)
                } else {
                    titleRow(item.title, detail: journal.phase == .cancelled ? "Not downloaded" : "Pending")
                }
            }
        }
        .listRowBackground(Color.arkAppSurface)
    }
}
#endif
