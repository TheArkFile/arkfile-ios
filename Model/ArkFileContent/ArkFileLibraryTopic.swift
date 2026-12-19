// This file is part of ArkFile and is licensed under GPL-3.0-or-later.
import Foundation

/// These are reading topics, independent of the catalog groups used for
/// purchases, selections, migration, and URLs.
enum ArkFileLibraryTopic: String, Identifiable, CaseIterable, Hashable, Sendable {
    case firstAid, water, food, shelter, practical, reference, books, textbooks, travel, maps
    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstAid: "First aid & health"
        case .water: "Water"
        case .food: "Food"
        case .shelter: "Shelter & survival"
        case .practical: "Practical skills"
        case .reference: "Reference"
        case .books: "Books & documents"
        case .textbooks: "Textbooks"
        case .travel: "Travel"
        case .maps: "Maps"
        }
    }

    var symbol: String {
        switch self {
        case .firstAid: "cross.case"
        case .water: "drop"
        case .food: "fork.knife"
        case .shelter: "tent"
        case .practical: "hammer"
        case .reference: "books.vertical"
        case .books: "book"
        case .textbooks: "graduationcap"
        case .travel: "suitcase"
        case .maps: "map"
        }
    }

    static func topic(for item: ArkFileLibraryContentItem) -> Self {
        let path = item.relativePath.lowercased()
        if item.type == .map { return .maps }
        if path.hasPrefix("food-preparation/water/") || item.subcategory == "Water Safety" { return .water }
        if path.contains("first aid") || path.contains("casualty response") { return .firstAid }
        if path.contains("carpentry") || item.subcategory == "Practical Skills" { return .practical }
        switch item.category {
        case .medical: return .firstAid
        case .foodPreparation: return .food
        case .general:
            return path.hasPrefix("general/survival/") || item.subcategory == "Survival & Emergency"
                ? .shelter : .reference
        case .booksDocuments:
            return item.subcategory == ArkFileContentDisplayGroup.educationalTextbookSubcategory
                ? .textbooks : .books
        case .travel: return .travel
        }
    }

    /// Topic links reuse the same library item. They are never inserted back
    /// into the catalog, ownership counts, downloaded bytes, or search results.
    static func shelves(_ items: [ArkFileLibraryContentItem]) -> [Self: [ArkFileLibraryContentItem]] {
        var result: [Self: [ArkFileLibraryContentItem]] = [:]
        for item in items {
            let main = topic(for: item)
            result[main, default: []].append(item)
            guard item.type != .map && item.type != .zim else { continue }
            let path = item.relativePath.lowercased()
            if main != .shelter && (item.subcategory == "Survival & Emergency" || path.contains("fema cert")) {
                result[.shelter, default: []].append(item)
            }
            if main == .water && path.contains("giardia") {
                result[.firstAid, default: []].append(item)
            }
        }
        return result
    }

    static func readingOrder(_ items: [ArkFileLibraryContentItem]) -> [ArkFileLibraryContentItem] {
        items.sorted { lhs, rhs in
            let leftReady = lhs.isInstalled || lhs.isSampleContent
            let rightReady = rhs.isInstalled || rhs.isSampleContent
            if leftReady != rightReady { return leftReady }
            let order = ArkFileLibraryDiscovery.displayName(for: lhs)
                .localizedStandardCompare(ArkFileLibraryDiscovery.displayName(for: rhs))
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
    }
}

/// Resolve shelf membership from the signed edition in use. A removed title
/// must never be mapped to a different file because the names look alike.
struct ArkFileSituationIndex {
    let paths: [ArkFileStarterPack: Set<String>]
    let collectionTitles: [String: String]

    init(release: ArkFileContentRelease?) {
        var labels: [String: String] = [:]
        paths = Dictionary(uniqueKeysWithValues: ArkFileStarterPack.allCases.map { pack in
            let keys = pack.titleIDs.compactMap { id -> String? in
                guard let release, let item = release.item(id),
                      item.availability == "available", release.isSupported(item) else { return nil }
                let key = ArkFileContentReleaseVerifier.canonicalPath(item.catalog.relativePath)
                labels[key] = pack.title(for: id)
                return key
            }
            return (pack, Set(keys))
        })
        collectionTitles = labels
    }

    func items(for pack: ArkFileStarterPack, in items: [ArkFileLibraryContentItem]) -> [ArkFileLibraryContentItem] {
        let keys = paths[pack] ?? []
        return ArkFileLibraryTopic.readingOrder(items.filter { keys.contains($0.id) })
    }

    static func words(_ text: String) -> String {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
    }

    static func matches(_ query: String) -> [ArkFileStarterPack] {
        let term = words(query)
        guard term.count >= 2 else { return [] }
        // Match phrases, never arbitrary substrings such as "gas" in "Vegas".
        let aliases: [ArkFileStarterPack: [String]] = [
            .power: ["power", "power out", "power outage", "power went out", "power is out",
                     "electricity", "no electricity", "blackout", "black out", "lost electricity", "lost power", "no power"],
            .water: ["water", "drinking water", "boil water", "safe water", "water treatment", "water safety",
                     "purify water", "disinfect water", "flood", "cistern"],
            .emergency: ["first aid", "disaster", "emergency", "injury"],
            .wilderness: ["camping", "shelter", "wilderness", "lost in woods", "survival"],
            .home: ["preparedness", "prepare", "disaster plan", "home"],
            .food: ["food", "canning", "freezer", "fridge", "preserving food", "food storage"],
            .pregnancy: ["birth", "pregnancy", "labor", "pregnant", "childbirth", "postpartum"]
        ]
        return ArkFileStarterPack.allCases.filter { pack in
            let phrases = [words(pack.title)] + (aliases[pack] ?? [])
            return phrases.contains { phrase in
                phrase.hasPrefix(term) || " \(term) ".contains(" \(phrase) ")
            }
        }
    }
}
