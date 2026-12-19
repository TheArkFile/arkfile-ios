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
    static let arkFileOpenGuideSection = Notification.Name("arkFileOpenGuideSection")
    static let arkFileOpenToolkitView = Notification.Name("arkFileOpenToolkitView")
    static let arkFileOpenLibraryItem = Notification.Name("arkFileOpenLibraryItem")
}

/// Matches a search query against everything ArkFile knows beyond ZIM full-text:
/// survival guide sections, preparedness calculators, and library title names.
/// ZIM full-text results continue to come from the Kiwix search pipeline; these
/// results render above them so one search box covers the whole app.
@MainActor
enum ArkFileUnifiedSearchProvider {
    struct ToolMatch: Identifiable, Equatable {
        let id: String
        let title: String
        let systemImage: String
        let start: ArkToolSection?
        var routeID: String { start?.rawValue ?? id }
    }

    struct Matches {
        let guideSections: [ArkFileGuideSearchMatch]
        let tools: [ToolMatch]
        let libraryItems: [ArkFileLibraryContentItem]

        var isEmpty: Bool {
            guideSections.isEmpty && tools.isEmpty && libraryItems.isEmpty
        }
    }

    private static let bundledCatalog = try? ArkFileContentCatalog.loadBundled()

    static func matches(
        for query: String,
        catalog: ArkFileContentCatalog? = ArkFileContentReleaseProvider.shared.discoveryCatalog
    ) -> Matches {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard trimmed.count >= 2 else {
            return Matches(guideSections: [], tools: [], libraryItems: [])
        }
        let shortcuts = suggestions(for: trimmed)
        let library = ArkFileLocalContentLibrary.shared
        let categories = ArkFileContentDisplayLibrarySection.completeCatalogBackedCategories(
            installedCategories: library.categories,
            fallbackCategories: library.libraryCategories,
            catalog: catalog ?? bundledCatalog
        )
        let index = ArkFileSituationIndex(release: ArkFileContentReleaseProvider.shared.snapshot.available?.release)
        let items = categories.flatMap(\.items)
        let related = shortcuts.packs.flatMap { index.items(for: $0, in: items) }
        let direct = ArkFileLibraryDiscovery.matchingItems(items, query: trimmed)
        var seen = Set<String>()
        let results = (related + direct).filter { seen.insert($0.id).inserted }
        return Matches(guideSections: shortcuts.guideSections, tools: shortcuts.tools, libraryItems: results)
    }

    /// No catalog scan or StoreKit request while typing in the Library.
    static func suggestions(for query: String) -> (
        guideSections: [ArkFileGuideSearchMatch], packs: [ArkFileStarterPack], tools: [ToolMatch]
    ) {
        let term = ArkFileSituationIndex.words(query)
        guard term.count >= 2 else { return ([], [], []) }
        let packs = ArkFileSituationIndex.matches(term)
        let matches = ArkFieldSearch.matches(term, including: guideLinks(for: packs))
        let tools = ArkFieldTool.suggestions(term, firstGuide: matches.first)
            .map { tool in
                let start = ArkToolSection.target(tool, from: matches.first?.routeID, query: term)
                return ToolMatch(id: tool.id, title: start?.title ?? tool.label.title,
                                 systemImage: tool.label.symbol, start: start)
            }
        return (Array(matches.prefix(3)), packs, tools)
    }

    static func guideLinks(for packs: [ArkFileStarterPack]) -> [ArkFileGuideSearchMatch] {
        var seen = Set<String>()
        return packs.flatMap { ArkFileStarterPackReader.guideIDs(for: $0) }.compactMap { id in
            guard seen.insert(id).inserted else { return nil }
            for section in ArkFileSurvivalGuideContent.sections {
                if let title = section.blocks.first(where: { $0.id == id })?.title {
                    return ArkFileGuideSearchMatch(id: section.id, blockID: id,
                        title: title, systemImage: section.systemImage)
                }
            }
            return nil
        }
    }
}

/// Renders unified ArkFile matches above the ZIM full-text results inside the
/// Kiwix search experience. Taps post notifications handled by the active tab.
struct ArkFileSearchResultsSection: View {
    let matches: ArkFileUnifiedSearchProvider.Matches
    var showsArticlesHeading = true
    @ObservedObject private var installer = ArkFileContentPackInstaller.shared
    @Environment(\.dismissSearch) private var dismissSearch

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !matches.guideSections.isEmpty {
                sectionLabel("Survival Guide")
                ForEach(matches.guideSections, id: \.routeID) { match in
                    row(systemImage: match.systemImage, title: match.title, subtitle: "Survival Guide") {
                        var target = ["sectionID": match.id]
                        target["blockID"] = match.blockID
                        NotificationCenter.default.post(
                            name: .arkFileOpenGuideSection,
                            object: nil,
                            userInfo: target
                        )
                    }
                }
            }
            if !matches.tools.isEmpty {
                sectionLabel("Preparedness Tools")
                ForEach(matches.tools) { tool in
                    row(systemImage: tool.systemImage, title: tool.title, subtitle: "Offline tool") {
                        NotificationCenter.default.post(
                            name: .arkFileOpenToolkitView,
                            object: nil,
                            userInfo: ["view": tool.routeID]
                        )
                    }
                }
            }
            if !matches.libraryItems.isEmpty {
                sectionLabel("Titles & Maps")
                ForEach(matches.libraryItems) { item in
                    row(
                        systemImage: item.type.systemImage,
                        title: ArkFileLibraryDiscovery.displayName(for: item),
                        subtitle: presentation(for: item).statusTitle
                    ) {
                        NotificationCenter.default.post(
                            name: item.type == .map ? .arkFileOpenMapRegion
                                : item.isInstalled || item.isSampleContent ? .arkFileOpenLibraryItem : .arkFileOpenContentDownloads,
                            object: nil,
                            userInfo: ["relativePath": item.relativePath, "showDownloads": true]
                        )
                    }
                }
            }
            if showsArticlesHeading && !matches.isEmpty {
                sectionLabel("Articles in downloaded content")
            }
        }
        .padding(.horizontal, 12)
    }

    private func presentation(for item: ArkFileLibraryContentItem) -> ArkFileLockedContentPresentation {
        ArkFileLockedContentPresentation.resolve(
            item: item,
            input: ArkFileLockedContentResolutionInput(
                installer: installer,
                hasAuthoritativeNoPurchase: installer.hasAuthoritativeNoPurchase,
                hasEssentialsAccess: installer.hasSavedLiteAccess || Brand.hasDeveloperContentAuthToken,
                essentialsInstallNeedsRepair: false,
                completeInstallNeedsRepair: false
            )
        )
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .fontWeight(.semibold)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
    }

    private func row(
        systemImage: String,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            dismissSearch()
            action()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.subheadline)
                    .foregroundStyle(Color.arkInteractiveForeground)
                    .frame(width: 30, height: 30)
                    .background(Color.arkPrimary.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .background(Color.arkAppSurface.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(subtitle)")
    }
}
#endif
