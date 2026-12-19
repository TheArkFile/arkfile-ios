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
import Combine
import SwiftUI
import UniformTypeIdentifiers

/// Applies to the specific editions, including samples after a pack install.
/// Keep the notice independent of entitlements, retirement and document bytes.
enum ArkFileSafetyReference {
    static func notice(for relativePath: String) -> String? {
        let path = relativePath.lowercased()
        switch path {
        case "medical/reference/emergency childbirth by us office of civil defense.zip":
            return "Historical guide (1970). Birth and newborn care instructions may be outdated. For an emergency, call your local emergency number and follow the dispatcher."
        case "food-preparation/water/rainwater harvesting for army installations  (2010).pdf":
            return "This 2010 engineering guide may be outdated. Collected rainwater can contain germs and chemicals. See Water in the Survival Guide."
        case "general/survival/fm 4-25.11  first aid (2002).pdf",
             "general/survival/in time of emergency by united states. office of civil defense.zip",
             "general/survival/fm 21-76-1 survival evasion and recovery (1999).pdf",
             "general/survival/navy marine corps sere handbook (1999).pdf",
             "general/survival/usmc combat water survival (2003).pdf",
             "general/survival/usmc summer survival course (2002).pdf",
             "general/survival/usmc winter survival course (2002).pdf",
             "food-preparation/water/epa - giardia - fact sheet (2002).pdf",
             "food-preparation/water/epa - emergency disinfection of drinking water (2017).pdf",
             "medical/reference/atp 4-02.83 - treatment of nuclear and radiological casualties (2014).pdf":
            return "Some safety advice in this edition may be outdated. Follow current local instructions and see the Survival Guide for emergency steps."
        default:
            return nil
        }
    }
}

enum ArkFileReaderChromeLayoutPolicy {
    static let minimumControlDimension: CGFloat = 44

    static func usesStackedHeader(
        isCompactWidth: Bool,
        isAccessibilitySize: Bool
    ) -> Bool {
        isCompactWidth || isAccessibilitySize
    }
}

/// A reader presentation carries its saved location with its content. Keeping
/// these in separate view state lets navigation build the destination before
/// the bookmark reaches it, opening at the beginning and replacing history.
struct ArkFileContentReaderDestination: Identifiable, Hashable {
    let id = UUID()
    let item: ArkFileLocalContentItem
    let bookmark: ArkFileContentBookmark?

    init(item: ArkFileLocalContentItem, bookmark: ArkFileContentBookmark? = nil) {
        self.item = item
        self.bookmark = bookmark
    }
}

struct ArkFileContentViewer: View {
    let item: ArkFileLocalContentItem
    var initialBookmark: ArkFileContentBookmark?
    var openContentItem: (ArkFileLocalContentItem, ArkFileContentBookmark?) -> Void = { _, _ in }
    var toggleSidebar: (() -> Void)? = nil
    private let returnsToPack: Bool
    private let returnsToLibrary: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var favorites = ArkFileContentFavorites.shared
    @StateObject private var bookmarks = ArkFileContentBookmarks.shared
    @StateObject private var pdfController = ArkFilePDFReaderController()
    @StateObject private var webController = ArkFileWebReaderController()
    @StateObject private var imageController = ArkFileImageReaderController()
    @StateObject private var contentLibrary = ArkFileLocalContentLibrary.shared

    @State private var isAccessBlocked = false
    @State private var isSafetyNoteExpanded = true
    @State private var showRepair = false
    @State private var isShowingBookmarks = false
    @State private var isShowingBookmarkEditor = false
    @State private var reopensBookmarksAfterEditor = false
    @State private var bookmarkBeingEdited: ArkFileContentBookmark?
    @State private var selectedHTMLBookURL: URL?
    @State private var htmlBookEntries: [ArkFileHTMLBookEntry] = []
    @State private var activeBookmark: ArkFileContentBookmark?
    @State private var bookmarkRestoreGeneration = 0
    @State private var pendingWebBookmarkLocation: ArkFileWebLocationSnapshot?
    @State private var bookmarkSaveError: String?
    @State private var contentLicenseIndex: ArkFileContentLicenseIndex?
    @State private var installedPublicNotice: ArkFileContentPublicNotice?
    @State private var selectedPublicNotice: PublicNoticePresentation?
    private struct PublicNoticePresentation: Identifiable {
        let id = UUID()
        let notice: ArkFileContentPublicNotice
    }
    @State private var selectedLicenseEntry: ArkFileContentLicenseEntry?
    @State private var savedOpenError: String?
    @State private var isReaderVisible = false

    init(
        item: ArkFileLocalContentItem,
        initialBookmark: ArkFileContentBookmark? = nil,
        openContentItem: @escaping (ArkFileLocalContentItem, ArkFileContentBookmark?) -> Void = { _, _ in },
        toggleSidebar: (() -> Void)? = nil,
        returnsToPack: Bool = false,
        returnsToLibrary: Bool = false
    ) {
        self.item = item
        self.initialBookmark = initialBookmark
        self.openContentItem = openContentItem
        self.toggleSidebar = toggleSidebar
        self.returnsToPack = returnsToPack
        self.returnsToLibrary = returnsToLibrary
        // PDF/WebKit must receive the saved target on their first render,
        // before either reader can publish its initial page as new progress.
        _activeBookmark = State(initialValue: initialBookmark)
    }

    var body: some View {
        VStack(spacing: 0) {
            readerTopBar
            Divider()
            if item.isNoLongerDistributedByArkFile {
                noLongerDistributedNotice
                Divider()
            }
            if isSafetyNoteExpanded, let safetyNote {
                Text(safetyNote)
                    .font(.footnote)
                    .foregroundStyle(Color.arkTextPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.arkAppBackground)
                    .accessibilityIdentifier("arkfile_safety_edition_notice")
                Divider()
            }
            if let bookmark = activeBookmark, bookmark.relativePath != item.relativePath {
                Text("This title has a newer edition. Your Saved location may have moved.")
                    .font(.caption).foregroundStyle(.secondary).padding(8)
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            readerBottomBar
        }
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .bottomBar)
        .focusedSceneValue(\.historyNavigationActions, focusedHistoryNavigationActions)
        .focusedSceneValue(\.canGoBack, canGoBack)
        .focusedSceneValue(\.canGoForward, canGoForward)
        .sheet(isPresented: $showRepair, onDismiss: refreshAccessBlock) {
            NavigationStack {
                ArkFileContentUpdatesView(initialTargetRelativePath: item.relativePath, repairRequested: true)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showRepair = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $isShowingBookmarks) {
            ArkFileBookmarkPanel(
                currentItem: item,
                favorites: favorites,
                bookmarks: bookmarks,
                addCurrentBookmark: {
                    beginAddingBookmark()
                },
                openBookmark: openBookmark,
                deleteBookmark: bookmarks.delete
            )
        }
        .sheet(isPresented: $isShowingBookmarkEditor, onDismiss: {
            pendingWebBookmarkLocation = nil
            if reopensBookmarksAfterEditor {
                reopensBookmarksAfterEditor = false
                isShowingBookmarks = true
            }
        }) {
            ArkFileBookmarkEditor(
                title: bookmarkEditorTitle,
                existingTags: bookmarkBeingEdited?.tags ?? [],
                existingNotes: bookmarkBeingEdited?.notes ?? ""
            ) { tags, notes in
                let didSave = saveCurrentBookmark(tags: tags, notes: notes)
                if didSave {
                    reopensBookmarksAfterEditor = true
                }
                isShowingBookmarkEditor = false
            }
        }
        .sheet(item: $selectedPublicNotice) { selection in
            NavigationStack {
                ArkFilePublicContentNoticeView(notice: selection.notice)
                    .toolbar { ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { selectedPublicNotice = nil }
                    } }
            }
        }
        .sheet(item: $selectedLicenseEntry) { entry in
            NavigationStack {
                ArkFileContentLicenseDetailView(
                    entry: entry
                )
            }
        }
        .alert(
            "Couldn’t Open Saved Item",
            isPresented: Binding(
                get: { savedOpenError != nil },
                set: { if !$0 { savedOpenError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                savedOpenError = nil
            }
        } message: {
            Text(savedOpenError ?? "")
        }
        .alert(
            "Couldn’t Save Bookmark",
            isPresented: Binding(
                get: { bookmarkSaveError != nil },
                set: { if !$0 { bookmarkSaveError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                bookmarkSaveError = nil
            }
        } message: {
            Text(bookmarkSaveError ?? "")
        }
        .onAppear {
            isReaderVisible = true
            if contentLicenseIndex == nil {
                contentLicenseIndex = try? ArkFileContentLicenseIndex.loadBundled()
            }
            if let identity = ArkFileInstalledContentAccess.committedArtifactIdentity(for: item.url) {
                installedPublicNotice = ArkFileContentReleaseProvider.shared.installedPublicNotice(
                    relativePath: item.relativePath, byteCount: identity.byteCount, sha256: identity.sha256)
            }
            refreshAccessBlock()
            if let initialBookmark {
                activeBookmark = initialBookmark
                applyBookmark(initialBookmark)
            }
            recordReadingHistory(force: true)
        }
        .onDisappear {
            recordReadingHistory(force: true)
            isReaderVisible = false
        }
        .onChange(of: scenePhase) { _, phase in
            if isReaderVisible, phase != .active {
                // No asynchronous WebKit work: iOS can suspend us immediately.
                recordReadingHistory(force: true)
            }
        }
        .onReceive(pdfController.readingHistoryCheckpoints) { _ in
            guard isReaderVisible, scenePhase == .active, item.type == .pdf else { return }
            recordReadingHistory()
        }
        .onReceive(webController.readingHistoryCheckpoints) { _ in
            guard isReaderVisible, scenePhase == .active else { return }
            recordReadingHistory()
        }
        .onReceive(NotificationCenter.default.publisher(for: .arkFileGoHome)) { _ in
            refreshAccessBlock()
        }
    }

    private func refreshAccessBlock() {
        isAccessBlocked = ArkFileEssentialsAccessGate.resolvedURLForReading(item.url) == nil
    }

    @ViewBuilder
    private var content: some View {
        Group {
            if isAccessBlocked {
                ContentUnavailableView {
                    Label("Couldn’t open \(item.displayName)", systemImage: "wrench.and.screwdriver")
                } description: {
                    Text("The file is missing, incomplete or couldn’t be verified on this device. Your other downloads are unchanged.")
                } actions: {
                    if !item.isBundledSampleAsset, !item.isSampleContent,
                       ArkFileEditionReviewPolicy.canOfferRepair(path: item.relativePath) {
                        Button("Repair this download") { showRepair = true }
                            .buttonStyle(.bordered)
                    } else {
                        Text("Check for updates in Library → Downloads.")
                    }
                }
            } else {
                switch item.type {
            case .pdf:
                ArkFilePDFViewer(
                    url: item.url,
                    controller: pdfController,
                    targetPage: activeBookmark?.pageNumber
                )
                .id(item.id)
            case .html:
                let resolvedURL = bookmarkFileURL(activeBookmark) ?? item.url
                ArkFileHTMLViewer(
                    url: resolvedURL,
                    readAccessURL: ArkFileWebReaderURL.staticDocumentReadAccessURL(for: item.url),
                    accessGuardURL: item.url,
                    controller: webController,
                    targetScrollTop: bookmarkTargetScrollTop(activeBookmark),
                    targetScrollID: bookmarkTargetID(activeBookmark),
                    targetAnchorID: bookmarkTargetAnchorID(activeBookmark)
                )
            case .htmlBook:
                let resolvedInitialURL = selectedHTMLBookURL ?? bookmarkFileURL(activeBookmark)
                ArkFileHTMLBookViewer(
                    item: item,
                    controller: webController,
                    initialURL: resolvedInitialURL,
                    initialChapterPath: activeBookmark?.chapterPath,
                    targetScrollTop: bookmarkTargetScrollTop(activeBookmark),
                    targetScrollID: bookmarkTargetID(activeBookmark),
                    targetAnchorID: bookmarkTargetAnchorID(activeBookmark),
                    waitsForResolvedInitialURL: resolvedInitialURL == nil,
                    onEntriesLoaded: { entries in
                        htmlBookEntries = entries
                    },
                    onInitialURLResolved: { initialURL in
                        if selectedHTMLBookURL == nil {
                            selectedHTMLBookURL = initialURL
                        }
                    }
                )
            case .image:
                if item.url.pathExtension.lowercased() == "svg" {
                    ArkFileHTMLViewer(
                        url: item.url,
                        readAccessURL: ArkFileWebReaderURL.staticDocumentReadAccessURL(for: item.url),
                        accessGuardURL: item.url,
                        controller: webController
                    )
                } else {
                    ArkFileImageViewer(url: item.url, title: item.name, controller: imageController)
                        .id(item.id)
                }
            case .map:
                ArkFileOfflineMapView(contentRoot: contentLibrary.contentRoot ?? item.url.deletingLastPathComponent())
            case .zim:
                Message(text: LocalString.arkfile_content_viewer_zim_message)
                }
            }
        }
    }

    private var readerTopBar: some View {
        Group {
            if usesStackedReaderHeader {
                VStack(spacing: 4) {
                    HStack(spacing: 4) {
                        readerLeadingControls
                        readerTitle(lineLimit: 3)
                    }
                    readerUtilityControls
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            } else {
                HStack(spacing: 4) {
                    readerLeadingControls
                    readerTitle(lineLimit: 2)
                    Spacer(minLength: 8)
                    readerUtilityControls
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.arkAppSurface)
        .tint(Color.arkInteractiveForeground)
    }

    private var usesStackedReaderHeader: Bool {
        ArkFileReaderChromeLayoutPolicy.usesStackedHeader(
            isCompactWidth: horizontalSizeClass == .compact,
            isAccessibilitySize: dynamicTypeSize.isAccessibilitySize
        )
    }

    private var readerLeadingControls: some View {
        HStack(spacing: 4) {
            if let toggleSidebar {
                Button(action: toggleSidebar) {
                    Image(systemName: "sidebar.left")
                        .frame(
                            width:
                                ArkFileReaderChromeLayoutPolicy
                                    .minimumControlDimension,
                            height:
                                ArkFileReaderChromeLayoutPolicy
                                    .minimumControlDimension
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("Show or Hide Sidebar")
                .accessibilityIdentifier(
                    "arkfile_ipad_sidebar_toggle"
                )
            }
            Button {
                if !returnsToPack && !returnsToLibrary {
                    ArkFileReaderOpenIntentCoordinator.shared.invalidateForCurrentReader()
                }
                recordReadingHistory(force: true)
                // Navigation is the user's current intent and must not wait on
                // an asynchronous WebKit position snapshot. Otherwise a late
                // Home notification can override a newer sidebar selection.
                if !returnsToPack && !returnsToLibrary {
                    NotificationCenter.default.post(name: .arkFileGoHome, object: nil)
                }
                dismiss()
            } label: {
                Label(returnsToPack ? "Pack" : returnsToLibrary ? "Back" : "Home", systemImage: "chevron.backward")
                    .labelStyle(.titleAndIcon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.arkInteractiveForeground)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .fixedSize(horizontal: true, vertical: true)
                    .padding(.horizontal, 6)
                    .frame(minHeight: ArkFileReaderChromeLayoutPolicy.minimumControlDimension)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel(returnsToPack ? "Back to pack" : returnsToLibrary ? "Back to Library" : "ArkFile Home")
            if returnsToLibrary {
                Button {
                    ArkFileReaderOpenIntentCoordinator.shared.invalidateForCurrentReader()
                    recordReadingHistory(force: true)
                    NotificationCenter.default.post(name: .arkFileGoHome, object: nil)
                    dismiss()
                } label: {
                    Image(systemName: "house").frame(width: 48, height: 48)
                }
                .accessibilityLabel("ArkFile Home")
            }
        }
    }

    private func readerTitle(lineLimit: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.displayName)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(Color.arkTextPrimary)
                .lineLimit(lineLimit)
            Text(item.type.displayLabel)
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(Color.arkTextMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var safetyNote: String? {
        ArkFileSafetyReference.notice(for: item.relativePath)
    }

    private var safetyNoteToggle: some View {
        Button {
            isSafetyNoteExpanded.toggle()
        } label: {
            HStack(spacing: 6) {
                Text("Safety note")
                Image(systemName: isSafetyNoteExpanded ? "chevron.up" : "chevron.down")
                    .imageScale(.small)
            }
            .font(.subheadline.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(Color.arkInteractiveForeground)
            .padding(.horizontal, 6)
            .frame(minHeight: ArkFileReaderChromeLayoutPolicy.minimumControlDimension)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityLabel("Safety note")
        .accessibilityValue(isSafetyNoteExpanded ? "Expanded" : "Collapsed")
        .accessibilityIdentifier("arkfile_safety_edition_toggle")
    }

    private var readerUtilityControls: some View {
        HStack(spacing: 4) {
            if safetyNote != nil {
                safetyNoteToggle
                if usesStackedReaderHeader { Spacer(minLength: 0) }
            }
            Button {
                favorites.toggle(item)
            } label: {
                Image(systemName: favorites.isFavorite(item) ? "star.fill" : "star")
                    .foregroundStyle(favorites.isFavorite(item) ? Color.arkGold : Color.arkInteractiveForeground)
                    .frame(
                        width:
                            ArkFileReaderChromeLayoutPolicy
                                .minimumControlDimension,
                        height:
                            ArkFileReaderChromeLayoutPolicy
                                .minimumControlDimension
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel(favorites.isFavorite(item) ? "Remove from Favorites" : "Add to Favorites")

            Button {
                isShowingBookmarks = true
            } label: {
                Image(systemName: hasBookmarkForCurrentLocation ? "bookmark.fill" : "bookmark")
                    .frame(
                        width:
                            ArkFileReaderChromeLayoutPolicy
                                .minimumControlDimension,
                        height:
                            ArkFileReaderChromeLayoutPolicy
                                .minimumControlDimension
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel("Bookmarks")

            if let notice = installedPublicNotice {
                Button { selectedPublicNotice = .init(notice: notice) } label: {
                    Image(systemName: "info.circle")
                        .frame(width: ArkFileReaderChromeLayoutPolicy.minimumControlDimension,
                               height: ArkFileReaderChromeLayoutPolicy.minimumControlDimension)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Source and notice for \(item.displayName)")
            } else if let entry = contentLicenseEntry {
                Button {
                    selectedLicenseEntry = entry
                } label: {
                    Image(systemName: "info.circle")
                        .frame(
                            width:
                                ArkFileReaderChromeLayoutPolicy
                                    .minimumControlDimension,
                            height:
                                ArkFileReaderChromeLayoutPolicy
                                    .minimumControlDimension
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel("License and source for \(item.displayName)")
            }
        }
    }

    private var contentLicenseEntry: ArkFileContentLicenseEntry? {
        guard let entry = contentLicenseIndex?.entry(forRelativePath: item.relativePath) else { return nil }
        if let identity = ArkFileInstalledContentAccess.committedArtifactIdentity(for: item.url) {
            guard entry.artifact.sizeBytes == identity.byteCount, entry.artifact.sha256 == identity.sha256 else { return nil }
        }
        return entry
    }

    private var noLongerDistributedNotice: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.shield")
                .foregroundStyle(Color.arkGold)
            Text(ArkFileContentRetirementPolicy.retainedDeletionWarning)
                .font(.caption)
                .foregroundStyle(Color.arkTextPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.arkGold.opacity(0.10))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var readerBottomBar: some View {
        if item.type == .htmlBook {
            htmlBookUtilityBar
        } else {
            standardReaderBottomBar
        }
    }

    private var standardReaderBottomBar: some View {
        HStack(spacing: 0) {
            contentControlButton("chevron.left", "Previous") {
                if item.type == .pdf {
                    pdfController.goToPreviousPage()
                } else {
                    webController.goBack()
                }
            }
            .disabled(!canGoBack)

            contentControlButton("chevron.right", "Next") {
                if item.type == .pdf {
                    pdfController.goToNextPage()
                } else {
                    webController.goForward()
                }
            }
            .disabled(!canGoForward)

            contentControlButton("minus.magnifyingglass", "Zoom Out") {
                if item.type == .pdf {
                    pdfController.zoomOut()
                } else if usesImageReader {
                    imageController.zoomOut()
                } else {
                    webController.zoomOut()
                }
            }

            contentControlButton("plus.magnifyingglass", "Zoom In") {
                if item.type == .pdf {
                    pdfController.zoomIn()
                } else if usesImageReader {
                    imageController.zoomIn()
                } else {
                    webController.zoomIn()
                }
            }

            contentControlButton("arrow.up", "Top") {
                if item.type == .pdf {
                    pdfController.scrollToTop()
                } else if usesImageReader {
                    imageController.scrollToTop()
                } else {
                    webController.scrollToTop()
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(Color.arkAppSurface)
        .tint(Color.arkInteractiveForeground)
    }

    private var htmlBookUtilityBar: some View {
        HStack(spacing: 0) {
            contentControlButton("minus.magnifyingglass", "Zoom Out") {
                webController.zoomOut()
            }

            contentControlButton("plus.magnifyingglass", "Zoom In") {
                webController.zoomIn()
            }

            contentControlButton("arrow.up", "Top") {
                webController.scrollToTop()
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(Color.arkAppSurface)
        .tint(Color.arkInteractiveForeground)
    }

    private func contentControlButton(_ systemImage: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(
                    minHeight:
                        ArkFileReaderChromeLayoutPolicy
                            .minimumControlDimension
                )
                .contentShape(Rectangle())
        }
        .hoverEffect(.highlight)
        .accessibilityLabel(label)
    }

    private var canGoBack: Bool {
        if usesImageReader { return false }
        return item.type == .pdf ? pdfController.canGoBack : webController.canGoBack
    }

    private var canGoForward: Bool {
        if usesImageReader { return false }
        return item.type == .pdf ? pdfController.canGoForward : webController.canGoForward
    }

    private var focusedHistoryNavigationActions:
        FocusedHistoryNavigationActions {
        if item.type == .pdf {
            return FocusedHistoryNavigationActions(
                targetID: ObjectIdentifier(pdfController),
                canGoBack: canGoBack,
                canGoForward: canGoForward,
                goBack: { [weak pdfController] in pdfController?.goToPreviousPage() },
                goForward: { [weak pdfController] in pdfController?.goToNextPage() }
            )
        }
        return FocusedHistoryNavigationActions(
            targetID: ObjectIdentifier(webController),
            canGoBack: canGoBack,
            canGoForward: canGoForward,
            goBack: { [weak webController] in webController?.goBack() },
            goForward: { [weak webController] in webController?.goForward() }
        )
    }

    private var usesImageReader: Bool {
        item.type == .image && item.url.pathExtension.lowercased() != "svg"
    }

    private var bookmarkEditorTitle: String {
        if let title = bookmarkBeingEdited?.articleTitle {
            return title
        }
        if let anchorLabel = pendingWebBookmarkLocation?.anchorLabel
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !anchorLabel.isEmpty {
            return anchorLabel
        }
        return currentBookmarkTitle()
    }

    private func beginAddingBookmark() {
        bookmarkBeingEdited = nil
        pendingWebBookmarkLocation = nil
        guard item.type == .html || item.type == .htmlBook else {
            isShowingBookmarks = false
            isShowingBookmarkEditor = true
            return
        }
        Task { @MainActor in
            guard let snapshot = await webController.currentLocationSnapshot() else {
                isShowingBookmarks = false
                bookmarkSaveError = "Wait for this book to finish loading, then try adding the bookmark again."
                return
            }
            pendingWebBookmarkLocation = snapshot
            isShowingBookmarks = false
            isShowingBookmarkEditor = true
        }
    }

    private var hasBookmarkForCurrentLocation: Bool {
        guard let locationKey = currentLocationKeyApproximation() else { return false }
        return bookmarks.bookmark(matching: locationKey) != nil
    }

    private func currentLocationKeyApproximation() -> String? {
        switch item.type {
        case .pdf:
            return ArkFileContentBookmark.locationKey(
                item: item,
                articleUrl: "pdf:\(item.relativePath)",
                pageNumber: pdfController.pageNumber,
                chapterIndex: nil,
                anchorId: "",
                scrollTop: 0
            )
        case .html, .htmlBook:
            let articleURL = (webController.currentURL ?? selectedHTMLBookURL ?? item.url).absoluteString
            let chapterPath = bookmarkPathComponent()
            return ArkFileContentBookmark.locationKey(
                item: item,
                articleUrl: articleURL,
                pageNumber: nil,
                chapterIndex: currentHTMLBookChapterIndex(),
                chapterPath: chapterPath,
                anchorId: webController.currentAnchorIDSnapshot,
                scrollTop: webController.currentScrollTopSnapshot
            )
        default:
            return ArkFileContentBookmark.locationKey(
                item: item,
                articleUrl: item.url.absoluteString,
                pageNumber: nil,
                chapterIndex: nil,
                anchorId: "",
                scrollTop: 0
            )
        }
    }

    private func currentBookmarkTitle() -> String {
        switch item.type {
        case .pdf:
            "\(item.name) (Page \(pdfController.pageNumber))"
        case .htmlBook:
            webController.title.isEmpty ? item.name : webController.title
        default:
            item.name
        }
    }

    /// Automatic history uses committed cached positions, so a background
    /// flush never waits on JavaScript or races a newer capture. Loading and
    /// bookmark restoration preserve the previous durable entry until ready.
    private func recordReadingHistory(force: Bool = false) {
        let capturedAt = Date()
        guard !isAccessBlocked, item.type != .map else { return }
        let usesWebReader = item.type == .html || item.type == .htmlBook
        let webLocation = usesWebReader ? webController.cachedReadingHistoryLocation : nil
        if usesWebReader, webLocation == nil { return }
        let pageNumber = item.type == .pdf ? pdfController.readingHistoryPageNumber : nil
        if item.type == .pdf, pageNumber == nil { return }
        let currentWebURL = webLocation?.url
        let articleURL = currentWebURL?.absoluteString
            ?? currentArticleURL()
        let chapterPath = bookmarkPathComponent(for: currentWebURL)
        let chapterIndex = currentHTMLBookChapterIndex(for: currentWebURL)
        let scrollTop = webLocation?.scrollTop ?? 0
        let anchorID = webLocation?.anchorID ?? ""
        let anchorLabel = webLocation?.anchorLabel ?? ""
        let locationKey = ArkFileContentBookmark.locationKey(
            item: item,
            articleUrl: articleURL,
            pageNumber: pageNumber,
            chapterIndex: chapterIndex,
            chapterPath: chapterPath,
            anchorId: anchorID,
            scrollTop: scrollTop
        )
        let entry = ArkFileContentBookmark(
            id: "reading-history-\(item.relativePath.lowercased())",
            schemaVersion: ArkFileContentBookmark.currentSchemaVersion,
            locationKey: locationKey,
            articleUrl: articleURL,
            articleTitle: anchorLabel.isEmpty
                ? currentBookmarkTitle()
                : anchorLabel,
            contentType: item.type,
            relativePath: item.relativePath,
            fileName: item.name,
            pageNumber: pageNumber,
            chapterIndex: chapterIndex,
            chapterPath: chapterPath,
            anchorId: anchorID,
            anchorLabel: anchorLabel,
            scrollTop: scrollTop,
            tags: [],
            notes: "",
            createdAt: capturedAt,
            updatedAt: capturedAt,
            status: "valid"
        )
        ArkFileReadingHistory.shared.recordProgress(entry, force: force)
    }

    private func saveCurrentBookmark(tags: [String], notes: String) -> Bool {
        let usesWebReader = item.type == .html || item.type == .htmlBook
        if usesWebReader, pendingWebBookmarkLocation == nil {
            bookmarkSaveError = "ArkFile couldn’t read the current book position. Return to the page and try again."
            return false
        }
        let webLocation = pendingWebBookmarkLocation
        let currentWebURL = webLocation?.url
        let scrollTop = webLocation?.scrollTop ?? 0
        let articleURL = currentWebURL?.absoluteString ?? currentArticleURL()
        let chapterPath = bookmarkPathComponent(for: currentWebURL)
        let chapterIndex = currentHTMLBookChapterIndex(for: currentWebURL)
        let anchorID = webLocation.map(resolvedAnchorID(for:)) ?? ""
        let anchorLabel = webLocation?.anchorLabel ?? ""
        let locationKey = ArkFileContentBookmark.locationKey(
            item: item,
            articleUrl: articleURL,
            pageNumber: item.type == .pdf ? pdfController.pageNumber : nil,
            chapterIndex: chapterIndex,
            chapterPath: chapterPath,
            anchorId: anchorID,
            scrollTop: scrollTop
        )
        let existing = bookmarkBeingEdited ?? bookmarks.bookmark(matching: locationKey)
        let bookmark = ArkFileContentBookmark(
            id: existing?.id ?? UUID().uuidString,
            schemaVersion: ArkFileContentBookmark.currentSchemaVersion,
            locationKey: locationKey,
            articleUrl: articleURL,
            articleTitle: anchorLabel.isEmpty ? currentBookmarkTitle() : anchorLabel,
            contentType: item.type,
            relativePath: item.relativePath,
            fileName: item.name,
            pageNumber: item.type == .pdf ? pdfController.pageNumber : nil,
            chapterIndex: chapterIndex,
            chapterPath: chapterPath,
            anchorId: anchorID,
            anchorLabel: anchorLabel,
            scrollTop: scrollTop,
            tags: tags,
            notes: notes,
            createdAt: existing?.createdAt ?? Date(),
            updatedAt: Date(),
            status: "valid"
        )
        activeBookmark = bookmarks.upsert(bookmark)
        bookmarkBeingEdited = nil
        pendingWebBookmarkLocation = nil
        return true
    }

    private func currentArticleURL() -> String {
        switch item.type {
        case .pdf:
            "pdf:\(item.relativePath)#page=\(pdfController.pageNumber)"
        case .html, .htmlBook:
            (webController.currentURL ?? selectedHTMLBookURL ?? item.url).absoluteString
        case .image:
            "image:\(item.relativePath)"
        case .map:
            "map:\(item.relativePath)"
        case .zim:
            item.url.absoluteString
        }
    }

    private func bookmarkPathComponent(for currentURL: URL? = nil) -> String {
        guard let currentURL = currentURL ?? webController.currentURL ?? selectedHTMLBookURL else {
            return ""
        }
        if item.type == .htmlBook,
           let root = try? ArkFileHTMLBookExtractor.extractedRootURL(for: item),
           let relativePath = ArkFileHTMLBookExtractor.relativePath(from: root, to: currentURL) {
            return relativePath
        }
        guard let root = ArkFileContentPackInstaller.installedContentRootIfAvailable() else {
            return ""
        }
        return currentURL.fileSystemPath
            .replacingOccurrences(of: root.fileSystemPath, with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    private func openBookmark(_ bookmark: ArkFileContentBookmark) {
        guard let targetItem = ArkFileSavedContentIdentity.item(for: bookmark, in: contentLibrary.allItems) else {
            savedOpenError = "\(bookmark.fileName) is not currently downloaded. Your saved place is kept. Find the title in Library to download it again."
            return
        }
        isShowingBookmarks = false
        if targetItem.id == item.id {
            applyBookmark(bookmark)
        } else if returnsToPack && targetItem.type == .zim {
            savedOpenError = "Open this article from Saved in Library."
        } else {
            openContentItem(targetItem, bookmark)
        }
    }

    private func applyBookmark(_ bookmark: ArkFileContentBookmark) {
        activeBookmark = bookmark
        bookmarkRestoreGeneration &+= 1
        if item.type == .html || item.type == .htmlBook,
           let restoreID = bookmarkTargetID(bookmark) {
            webController.beginReadingHistoryRestoration(id: restoreID)
        }
        switch item.type {
        case .pdf:
            pdfController.goToPage(bookmark.pageNumber ?? 1)
        case .html:
            break
        case .htmlBook:
            if let url = bookmarkFileURL(bookmark) {
                selectedHTMLBookURL = url
            }
        default:
            break
        }
    }

    private func bookmarkFileURL(_ bookmark: ArkFileContentBookmark?) -> URL? {
        guard let bookmark else {
            return nil
        }
        if item.type == .htmlBook,
           let bookmarkedURL = try? ArkFileHTMLBookExtractor.bookmarkedURL(
            for: item,
            chapterPath: bookmark.chapterPath,
            articleURL: URL(string: bookmark.articleUrl)
           ) {
            return bookmarkedURL
        }
        guard let url = URL(string: bookmark.articleUrl),
              url.isFileURL,
              FileManager.default.fileExists(atPath: url.fileSystemPath) else {
            return nil
        }
        return url
    }

    private func currentHTMLBookChapterIndex(for currentURL: URL? = nil) -> Int? {
        guard item.type == .htmlBook,
              let currentURL = currentURL ?? webController.currentURL ?? selectedHTMLBookURL,
              !htmlBookEntries.isEmpty else {
            return nil
        }
        return ArkFileHTMLBookNavigation.entryIndex(
            committedURL: currentURL,
            initialURL: currentURL,
            entries: htmlBookEntries
        )
    }

    private func resolvedAnchorID(for location: ArkFileWebLocationSnapshot) -> String {
        let capturedAnchor = location.anchorID.trimmingCharacters(in: .whitespacesAndNewlines)
        if !capturedAnchor.isEmpty {
            return capturedAnchor
        }
        let fragment = URLComponents(url: location.url, resolvingAgainstBaseURL: false)?.fragment ?? ""
        return fragment.removingPercentEncoding ?? fragment
    }

    private func bookmarkTargetAnchorID(_ bookmark: ArkFileContentBookmark?) -> String? {
        guard let bookmark else { return nil }
        let storedAnchor = bookmark.anchorId.trimmingCharacters(in: .whitespacesAndNewlines)
        if !storedAnchor.isEmpty {
            return storedAnchor
        }
        guard let url = URL(string: bookmark.articleUrl) else { return nil }
        let fragment = URLComponents(url: url, resolvingAgainstBaseURL: false)?.fragment ?? ""
        let decodedFragment = fragment.removingPercentEncoding ?? fragment
        return decodedFragment.isEmpty ? nil : decodedFragment
    }

    private func bookmarkTargetScrollTop(_ bookmark: ArkFileContentBookmark?) -> Double? {
        guard let bookmark else { return nil }
        if bookmark.scrollTop <= 0, bookmarkTargetAnchorID(bookmark) != nil {
            return nil
        }
        return bookmark.scrollTop
    }

    private func bookmarkTargetID(_ bookmark: ArkFileContentBookmark?) -> String? {
        guard let bookmark else { return nil }
        return "\(bookmark.id)|\(bookmarkRestoreGeneration)"
    }
}

struct ArkFileBookmarkPanel: View {
    let currentItem: ArkFileLocalContentItem
    @ObservedObject var favorites: ArkFileContentFavorites
    @ObservedObject var bookmarks: ArkFileContentBookmarks
    let addCurrentBookmark: () -> Void
    let openBookmark: (ArkFileContentBookmark) -> Void
    let deleteBookmark: (ArkFileContentBookmark) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var selectedTag = ""
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var exportDocument = ArkFileBookmarksDocument()
    @State private var importMessage: String?
    @State private var importFailed = false

    private var filteredBookmarks: [ArkFileContentBookmark] {
        bookmarks.filteredBookmarks(searchText: searchText, tag: selectedTag.isEmpty ? nil : selectedTag)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    favoriteSection
                        .listRowInsets(EdgeInsets())
                    controls
                        .listRowInsets(EdgeInsets())
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.arkAppSurface)

                Section {
                    if filteredBookmarks.isEmpty {
                        ContentUnavailableView(
                            bookmarks.bookmarks.isEmpty ? "No bookmarks yet" : "No matching bookmarks",
                            systemImage: "bookmark",
                            description: Text(bookmarks.bookmarks.isEmpty
                                ? "Tap Add Bookmark to save your place."
                                : "Try a different search or tag.")
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(filteredBookmarks) { bookmark in
                            Button {
                                openBookmark(bookmark)
                                dismiss()
                            } label: {
                                ArkFileBookmarkRow(bookmark: bookmark)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("arkfile_reader_bookmark_\(bookmark.id)")
                            .swipeActions {
                                Button(role: .destructive) {
                                    deleteBookmark(bookmark)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                .listRowBackground(Color.arkAppSurface)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.arkAppBackground.ignoresSafeArea())
            .navigationTitle("Bookmarks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            if let data = try? bookmarks.exportData() {
                                exportDocument = ArkFileBookmarksDocument(data: data)
                                isExporting = true
                            }
                        } label: {
                            Label("Export bookmarks", systemImage: "square.and.arrow.up")
                        }

                        Button {
                            isImporting = true
                        } label: {
                            Label("Import bookmarks", systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        Label("Import or export bookmarks", systemImage: "ellipsis.circle")
                    }
                }
            }
        }
        .tint(Color.arkInteractiveForeground)
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "arkfile-bookmarks-\(Self.exportDateFormatter.string(from: Date())).json"
        ) { _ in }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let didStartAccess = url.startAccessingSecurityScopedResource()
                defer {
                    if didStartAccess {
                        url.stopAccessingSecurityScopedResource()
                    }
                }
                let data = try Data(contentsOf: url)
                let stats = try bookmarks.importData(data, merge: true)
                importFailed = false
                importMessage = "Imported \(stats.imported), skipped \(stats.skipped)."
            } catch {
                guard (error as? CocoaError)?.code != .userCancelled else { return }
                importFailed = true
                importMessage = error.localizedDescription
            }
        }
        .alert(
            importFailed ? "Couldn’t Import Bookmarks" : "Import Complete",
            isPresented: Binding(get: { importMessage != nil }, set: { if !$0 { importMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importMessage ?? "")
        }
    }

    private var favoriteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                addCurrentBookmark()
            } label: {
                Label("Add Bookmark", systemImage: "bookmark.badge.plus")
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.arkPrimary)

            Button {
                favorites.toggle(currentItem)
            } label: {
                Label(
                    favorites.isFavorite(currentItem) ? "Remove from Favorites" : "Add to Favorites",
                    systemImage: favorites.isFavorite(currentItem) ? "star.fill" : "star"
                )
                .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.bordered)
            .tint(Color.arkInteractiveForeground)
            Text(currentItem.displayName)
                .font(.subheadline)
                .foregroundStyle(Color.arkTextPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(Color.arkAppSurface)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color.arkTextMuted)
                TextField("Search bookmarks", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding(10)
            .background(Color.arkAppSurface)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            if !bookmarks.allTags.isEmpty || !selectedTag.isEmpty {
                Picker("Tag", selection: $selectedTag) {
                    Text("All tags").tag("")
                    ForEach(bookmarks.allTags, id: \.self) { tag in
                        Text(tag).tag(tag)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
        }
        .padding(12)
        .background(Color.arkAppBackground)
    }

    private static let exportDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

struct ArkFileBookmarkRow: View {
    let bookmark: ArkFileContentBookmark

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(ArkFileHomeReadingPresentation.saved(bookmark).title)
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.arkTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Image(systemName: bookmark.contentType.systemImage)
                    .foregroundStyle(Color.arkInteractiveForeground)
            }
            if let subtitle = ArkFileHomeReadingPresentation.saved(bookmark).subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Color.arkTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !bookmark.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(bookmark.tags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption2)
                                .fontWeight(.semibold)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.arkPrimary)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            if !bookmark.notes.isEmpty {
                Text(bookmark.notes)
                    .font(.caption)
                    .foregroundStyle(Color.arkTextMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 6)
    }
}

struct ArkFileBookmarkEditor: View {
    let title: String
    let existingTags: [String]
    let existingNotes: String
    let onSave: ([String], String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var tagsText: String
    @State private var notes: String

    init(title: String, existingTags: [String], existingNotes: String, onSave: @escaping ([String], String) -> Void) {
        self.title = title
        self.existingTags = existingTags
        self.existingNotes = existingNotes
        self.onSave = onSave
        _tagsText = State(initialValue: existingTags.joined(separator: ", "))
        _notes = State(initialValue: existingNotes)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Article Title") {
                    Text(title)
                        .foregroundStyle(Color.arkTextPrimary)
                }
                Section("Tags") {
                    TextField("Medical, First Aid, Important", text: $tagsText)
                        .textInputAutocapitalization(.words)
                }
                Section("Notes") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 120)
                }
            }
            .navigationTitle(existingTags.isEmpty && existingNotes.isEmpty ? "Add Bookmark" : "Edit Bookmark")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        onSave(parsedTags, notes.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .tint(Color.arkInteractiveForeground)
    }

    private var parsedTags: [String] {
        tagsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

private struct ArkFileBookmarksDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct ArkFileContentCell: View {
    let item: ArkFileLocalContentItem
    @State private var isHovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.type.systemImage)
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(item.name)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(item.type.displayLabel)
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.secondary)
                }
                Text(item.subcategory)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if item.sizeBytes > 0 {
                    Text(Self.sizeFormatter.string(fromByteCount: item.sizeBytes))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .foregroundColor(.primary)
        .padding(12)
        .background(CellBackground.colorFor(isHovering: isHovering))
        .clipShape(CellBackground.clipShapeRectangle)
        .onHover { isHovering = $0 }
    }

    private static let sizeFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()
}
#endif
