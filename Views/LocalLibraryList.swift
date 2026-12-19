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

enum ArkFileContentSubcategoryOrder {
    static func travelGuidesFirst<T>(
        _ values: [T],
        name: (T) -> String
    ) -> [T] {
        values.filter { name($0) == "Travel Guides" }
            + values.filter { name($0) != "Travel Guides" }
    }
}

/// Displays a grid of available local ZIM files. Used on new tab.
struct LocalLibraryList: View {
    private let load: (URL) -> Void
#if !os(iOS)
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \Bookmark.created, ascending: false)],
        animation: .easeInOut
    ) private var bookmarks: FetchedResults<Bookmark>
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \ZimFile.size, ascending: false)],
        predicate: ZimFile.openedPredicate(),
        animation: .easeInOut
    ) private var zimFiles: FetchedResults<ZimFile>

#endif
    init(browser: BrowserViewModel) {
        load = browser.load(url:)
    }

    var body: some View {
#if os(iOS)
        ArkFileLibraryDashboard(load: load)
#else
        LazyVGrid(
            columns: ([GridItem(.adaptive(minimum: 250, maximum: 500), spacing: 12)]),
            alignment: .leading,
            spacing: 12
        ) {
            if !zimFiles.isEmpty {
                GridSection(title: LocalString.welcome_main_page_title) {
                    ForEach(zimFiles, id: \.fileID) { zimFile in
                        AsyncButtonView {
                            guard let url = await ZimFileService.shared
                                .getMainPageURL(zimFileID: zimFile.fileID) else { return }
                            load(url)
                        } label: {
                            ZimFileCell(zimFile, prominent: .name, isSelected: false)
                        } loading: {
                            ZimFileCell(zimFile, prominent: .name, isSelected: true, isLoading: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if !bookmarks.isEmpty {
                GridSection(title: LocalString.welcome_grid_bookmarks_title) {
                    ForEach(bookmarks.prefix(6)) { bookmark in
                        Button {
                            load(bookmark.articleURL)
                        } label: {
                            ArticleCell(bookmarkData: BookmarkArticleData(from: bookmark))
                        }
                        .buttonStyle(.plain)
                        .modifier(BookmarkContextMenu(bookmark: bookmark))
                    }
                }
            }
        }
        .modifier(GridCommon(edges: .all))
#endif
    }
}

#if os(iOS)
struct ArkFileHomeLogoButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "house.fill")
                .font(.headline)
                .foregroundStyle(Color.arkInteractiveForeground)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("ArkFile Home")
    }
}

/// Adapter for surfaces that supply a browser instead of a scene route.
/// Documents stay in the shared Library stack. Only ZIM articles need this browser.
struct ArkFileLibraryDashboard: View {
    let load: ((URL) -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var openError: String?

    var body: some View {
        ArkFileLibraryStack { path in
            ArkFileContentBrowserView(
                path: path,
                openItem: { open($0, bookmark: nil) },
                openRecent: open,
                dismissOnOpen: false
            )
        }
        .accessibilityIdentifier("arkfile_library_root")
        .alert("Couldn’t open title", isPresented: Binding(
            get: { openError != nil }, set: { if !$0 { openError = nil } }
        )) {
            Button("OK", role: .cancel) { openError = nil }
        } message: {
            Text(openError ?? "")
        }
    }

    private func open(_ item: ArkFileLocalContentItem, bookmark: ArkFileContentBookmark?) {
        let intent = ArkFileReaderOpenIntentCoordinator.shared.beginForCurrentReader()
        Task {
            guard let bookmark else {
                await openZim(item, continuing: intent)
                return
            }
            let result = await ArkFileSavedZIMResolver.resolve(bookmark: bookmark, item: item)
            guard ArkFileReaderOpenIntentCoordinator.shared.isCurrent(intent) else { return }
            switch result {
            case .success(let destination):
                present(destination.url, continuing: intent)
            case .failure(let failure):
                openError = failure.message(itemName: item.displayName)
            }
        }
    }

    private func present(_ url: URL, continuing intent: ArkFileReaderOpenIntent) {
        if let load {
            load(url)
        } else {
            NotificationCenter.openURL(url, continuing: intent)
            dismiss()
        }
    }

    private func openZim(
        _ item: ArkFileLocalContentItem,
        continuing readerOpenIntent: ArkFileReaderOpenIntent
    ) async {
        guard let fileID = await LibraryOperations.openFileID(url: item.url) else {
            if ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) {
                openError = "ArkFile could not register \(item.displayName) as readable content."
            }
            return
        }
        guard ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) else { return }
        guard await ZimFileService.shared.openArchive(zimFileID: fileID) != nil else {
            if ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) {
                openError = "ArkFile could not open the current local copy of \(item.displayName)."
            }
            return
        }
        guard ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) else { return }
        guard let mainPageURL = await ZimFileService.shared.getMainPageURL(zimFileID: fileID) else {
            if ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) {
                openError = "ArkFile opened \(item.displayName), but could not find its main page."
            }
            return
        }
        guard ArkFileReaderOpenIntentCoordinator.shared.isCurrent(readerOpenIntent) else { return }
        present(mainPageURL, continuing: readerOpenIntent)
    }
}
#endif
