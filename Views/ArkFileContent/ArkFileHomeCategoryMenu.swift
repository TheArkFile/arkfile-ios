// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

/// Keep search results and samples visible. Browsing the whole catalog starts
/// with collapsed categories so long titles can wrap without filling Home.
struct ArkFileHomeCategoryMenu: View {
    let section: ArkFileContentDisplayLibrarySection
    let items: [ArkFileLibraryContentItem]
    let showTitles: Bool
    let resolutionInput: ArkFileLockedContentResolutionInput
    let onOpen: (ArkFileLibraryContentItem) -> Void

    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showTitles {
                Text(section.group.displayName)
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.arkTextMuted)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.vertical, 12)
            } else {
                categoryButton
            }
            if showTitles || expanded {
                ForEach(items) { item in
                    Divider()
                    titleRow(item)
                }
            }
        }
        .padding(.horizontal, 14)
        .background(Color.arkAppSurface, in: RoundedRectangle(cornerRadius: 14))
    }

    private var categoryButton: some View {
        let counts = ArkFileTitleAvailability.counts(for: items, input: resolutionInput)
        return Button {
            expanded.toggle()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: section.group.systemImage)
                    .font(.title3)
                    .foregroundStyle(Color.arkInteractiveForeground)
                    .frame(width: 38, height: 38)
                    .background(Color.arkAppSurfaceSecondary, in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 4) {
                    Text(section.group.displayName)
                        .font(.headline)
                        .foregroundStyle(Color.arkTextPrimary)
                    ArkFileAvailabilitySummary(counts: counts)
                        .font(.caption)
                        .foregroundStyle(Color.arkTextMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.arkInteractiveForeground)
            }
            .multilineTextAlignment(.leading)
            .frame(minHeight: 44)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(section.group.displayName)
        .accessibilityValue(([expanded ? "Expanded" : "Collapsed"] + counts.map(\.text)).joined(separator: ", "))
        .accessibilityHint(expanded ? "Hide titles" : "Show titles")
        .accessibilityIdentifier("arkfile_home_category_\(section.group.id)")
    }

    private func titleRow(_ item: ArkFileLibraryContentItem) -> some View {
        let state = ArkFileTitleAvailability(.resolve(item: item, input: resolutionInput))
        let locked = state == .needsFull || state == .needsEssentials
        return Button {
            onOpen(item)
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(ArkFileLibraryDiscovery.displayName(for: item))
                        .font(.body.weight(.medium))
                        .foregroundStyle(Color.arkTextPrimary)
                    Label(state.title, systemImage: state.symbol)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(locked ? Color.arkLockedForeground : Color.arkInteractiveForeground)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Color.arkTextMuted)
            }
            .multilineTextAlignment(.leading)
            .frame(minHeight: 44)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("arkfile_home_title_\(item.id)")
    }
}

/// These are links into the current catalog. A missing or retired title
/// leaves no placeholder, and opening its detail requires no paid file.
struct ArkFileFeaturedShelf: View {
    let items: [ArkFileLibraryContentItem]
    let onOpen: (ArkFileLibraryContentItem) -> Void
    @ScaledMetric(relativeTo: .body) private var bookWidth: CGFloat = 132

    private struct Cover: Identifiable {
        let id: String
        let symbol: String
        let color: Color
    }

    private static let covers = [
        Cover(id: "Safe Drinking Water During an Outage.zip", symbol: "drop", color: Color(red: 0.10, green: 0.32, blue: 0.42)),
        Cover(id: "Simple Wikipedia.zim", symbol: "globe", color: Color(red: 0.18, green: 0.35, blue: 0.29)),
        Cover(id: "OpenStax - Biology 2e.zip", symbol: "leaf", color: Color(red: 0.47, green: 0.24, blue: 0.16)),
        Cover(id: "Home_Canning_USDA.pdf", symbol: "carrot", color: Color(red: 0.32, green: 0.36, blue: 0.18)),
        Cover(id: "WikiVoyage - Dec 2025.zim", symbol: "safari", color: Color(red: 0.23, green: 0.29, blue: 0.43))
    ]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(Self.covers) { cover in
                    if let item = items.first(where: {
                        $0.name == cover.id && !$0.isInstalled && !$0.isSampleContent && !$0.isNoLongerDistributedByArkFile
                    }) {
                        Button { onOpen(item) } label: {
                            book(cover, item: item)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("View title and purchase options")
                        .accessibilityIdentifier("arkfile_featured_\(item.id)")
                    }
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
    }

    private func book(_ cover: Cover, item: ArkFileLibraryContentItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: cover.symbol)
                    .font(.title2.weight(.light))
                    .foregroundStyle(Color.arkWheat)
                    .accessibilityHidden(true)
                Text(ArkFileLibraryDiscovery.displayName(for: item))
                    .font(.system(.subheadline, design: .serif, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .padding(.leading, 17)
            .padding(.trailing, 8)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading)
            .foregroundStyle(.white)
            .background(cover.color.gradient)
            .overlay(alignment: .leading) {
                Rectangle().fill(.white.opacity(0.2)).frame(width: 1).padding(.leading, 7)
            }
            .clipShape(RoundedRectangle(cornerRadius: 9))
            Label(item.requiredTier == .complete ? "Full Library" : "Essentials", systemImage: "lock.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.arkLockedForeground)
        }
        .frame(width: min(bookWidth, 245))
        .accessibilityElement(children: .combine)
    }
}

struct ArkFileAvailabilitySummary: View {
    let counts: [ArkFileAvailabilityCount]

    var body: some View {
        summaryText
        .accessibilityLabel(counts.isEmpty ? "No matching titles" : counts.map(\.text).joined(separator: ", "))
    }

    private var summaryText: Text {
        guard let first = counts.first else { return Text("No matching titles") }
        func label(_ count: ArkFileAvailabilityCount) -> Text {
            Text(Image(systemName: count.availability.symbol)) + Text(verbatim: " " + count.text)
        }
        return counts.dropFirst().reduce(label(first)) { $0 + Text(verbatim: " · ") + label($1) }
    }
}
#endif
