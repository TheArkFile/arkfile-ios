// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

import Foundation

enum ArkFileLibraryFilter: String, CaseIterable, Identifiable, Sendable {
    case onDevice
    case allContent
    case includedSamples

    var id: String { rawValue }

    var title: String {
        switch self {
        case .onDevice: "On this device"
        case .allContent: "All titles"
        case .includedSamples: "Samples"
        }
    }
}

enum ArkFileLibraryDiscovery {
    private static let mapRegions = ArkFileMapRegionIndex.loadBundled()

    static func titleKey(_ item: ArkFileLibraryContentItem) -> String {
        if let group = item.variantGroup?.trimmingCharacters(in: .whitespacesAndNewlines), !group.isEmpty {
            return "variant:" + group.lowercased()
        }
        return "item:" + item.id
    }

    static func titleCount(_ items: [ArkFileLibraryContentItem]) -> Int {
        Set(items.map(titleKey)).count
    }

    static func displayName(for item: ArkFileLibraryContentItem) -> String {
        guard item.type == .map else { return item.displayName }
        return mapDisplayName(for: item.relativePath, fallback: item.displayName)
    }

    static func mapRegion(for path: String) -> ArkFileMapRegionIndex.Region? {
        mapRegions?.regions.first { $0.relativePath.caseInsensitiveCompare(path) == .orderedSame }
    }

    static func mapDisplayName(for path: String, fallback: String) -> String {
        if let region = mapRegion(for: path) { return region.displayName }
        return fallback
            .replacingOccurrences(of: #"^Street Map(?:\s*-\s*|\s+)"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #" \(z[0-9]+\)$"#, with: "", options: .regularExpression)
    }

    private static func mapSearchTerms(for path: String) -> String {
        if let region = mapRegion(for: path) {
            return "Regional street map \(region.statesDescription)"
        }
        return ArkFileMapRegionIndex.regionID(relativePath: path) == nil ? "Shared map" : "Regional street map"
    }

    /// Prefer the summary supplied with the edition. These local reading aids
    /// fill gaps in the original catalog without changing the signed metadata.
    static func titleSummary(_ summary: String?, path: String, type: ArkFileLocalContentType) -> String? {
        if let text = summary?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            return text
        }
        let key = path.lowercased()
        if type == .image, key.hasPrefix("travel/maps-") {
            return "Zoom in on this map image offline. It opens as a picture and doesn’t change the coverage in Map."
        }
        return readingAids[key]
    }

    // Use exact paths, including the edition. An unrelated book with a
    // similar name must never inherit these topics. The OpenStax topics
    // come from the tables of contents of the packaged books.
    private static let readingAids: [String: String] = [
        "general/encyclopedias/wikipedia_en_100_nopic_2026-04.zim":
            "Try searching and reading 100 Wikipedia articles offline. This sample contains text only.",
        "medical/reference/emergency childbirth by us office of civil defense.zip":
            "A historical U.S. Office of Civil Defense booklet about childbirth. Check the safety note before reading.",
        "food-preparation/water/rainwater harvesting for army installations  (2010).pdf":
            "A 2010 engineering guide to rainwater collection and storage. See Water in the Survival Guide for drinking water.",
        "books_documents/meditations by marcus aurelius.zip":
            "Marcus Aurelius reflects on daily life, judgment and self-discipline in this collection of Stoic writings.",
        "general/encyclopedias/simple wikipedia.zim":
            "Look up people, places and ideas in articles written in simpler English.",
        "general/encyclopedias/wikipedia - no images, august 2025.zim":
            "Search full Wikipedia articles offline. This text edition saves space by leaving out images.",
        "general/encyclopedias/wikipedia - with images, august 2025.zim":
            "Search full Wikipedia articles offline with images. This edition uses more space than the text edition.",
        "general/practical-skills/diy - stack exchange.zim":
            "Browse community questions and answers about home improvement and household repairs.",
        "general/practical-skills/electonics and electrical engineering - stack exchange.zim":
            "Find community discussions about electronics, circuits and electrical components.",
        "general/practical-skills/gardening - stack exchange.zim":
            "Look up gardening and landscaping questions about soil, plants and growing conditions.",
        "general/practical-skills/great outdoors - stack exchange.zim":
            "Read outdoor enthusiasts’ questions and answers about hiking, camping and equipment.",
        "general/practical-skills/ham radio - stack exchange.zim":
            "Browse amateur radio questions about antennas, equipment and communication.",
        "general/practical-skills/motor vehicle mechanics - stack exchange.zim":
            "Look up vehicle maintenance and car repair questions answered by the community.",
        "general/practical-skills/woodworking - stack exchange.zim":
            "Explore questions and answers about wood, tools, joinery and finishing.",
        "medical/reference/medical sciences - stack exchange.zim":
            "Read community discussions about medical science. For immediate help, use Emergency on Home.",
        "medical/reference/wikimed - sept 2025.zim":
            "Look up medical terms and health topics in an offline encyclopedia. For immediate help, use Emergency on Home.",
        "food-preparation/food/coffee - stack exchange.zim":
            "Explore coffee questions about beans, grinding and brewing methods.",
        "food-preparation/food/homebrew - stack exchange.zim":
            "Read community discussions about home brewing, fermentation and equipment.",
        "travel/guides/wikivoyage - dec 2025.zim":
            "Search travel guides for cities, regions and countries. Check current details before you go.",
        "travel/maps-national/national atlas 2003 - united states general reference.pdf":
            "A U.S. Geological Survey reference map from 2003. Zoom in to read place names.",
        "books_documents/openstax - algebra and trigonometry.zip":
            "Work with functions, polynomials, right triangles and trigonometric graphs.",
        "books_documents/openstax - american government.zip":
            "Explore the U.S. Constitution, voting, Congress, civil liberties and public policy.",
        "books_documents/openstax - biology 2e.zip":
            "Explore cells and DNA, the basics of genetics, plant life and ecosystems.",
        "books_documents/openstax - biology for ap courses.zip":
            "Review biology for AP courses, including genetics, photosynthesis, evolution and ecology.",
        "books_documents/openstax - chemistry - atoms first.zip":
            "Start with atomic structure and chemical bonds, then explore reactions and energy.",
        "books_documents/openstax - chemistry.zip":
            "Study matter, the periodic table, chemical reactions, gases and solutions.",
        "books_documents/openstax - college algebra.zip":
            "Explore functions, polynomial equations, logarithms and systems of equations.",
        "books_documents/openstax - college physics.zip":
            "Study motion, forces, heat, electric circuits and light.",
        "books_documents/openstax - college success.zip":
            "Plan study time, take notes, prepare for exams and manage money in college.",
        "books_documents/openstax - elementary algebra 2e.zip":
            "Practice solving equations, graphing lines, factoring and working with square roots.",
        "books_documents/openstax - entrepreneurship.zip":
            "Explore business ideas, test feasibility, plan a venture and consider financing.",
        "books_documents/openstax - intermediate algebra 2e.zip":
            "Work through inequalities, systems of equations, radicals and logarithms.",
        "books_documents/openstax - introduction to business.zip":
            "Learn about business ownership, management, marketing and financial statements.",
        "books_documents/openstax - introduction to sociology 3e.zip":
            "Explore society through culture, families, inequality, education and social change.",
        "books_documents/openstax - introductory business statistics.zip":
            "Use business data to study probability, sampling, confidence intervals and regression.",
        "books_documents/openstax - introductory statistics.zip":
            "Learn to collect data, explore probability, test hypotheses and spot outliers.",
        "books_documents/openstax - microbiology.zip":
            "Explore the world of microorganisms, including bacteria, viruses and the immune system.",
        "books_documents/openstax - physics.zip":
            "Explore motion, collisions, waves, light and electricity.",
        "books_documents/openstax - prealgebra.zip":
            "Practice whole numbers, fractions, decimals, percentages and simple interest.",
        "books_documents/openstax - precalculus.zip":
            "Study functions, logarithms, trigonometry and conic sections.",
        "books_documents/openstax - principles of economics 2e.zip":
            "Explore supply and demand, labor markets, inflation and international trade.",
        "books_documents/openstax - principles of macroeconomics 2e.zip":
            "Study the economy as a whole, including growth, unemployment, inflation and monetary policy.",
        "books_documents/openstax - principles of microeconomics 2e.zip":
            "Explore how households and businesses make decisions about prices, costs and competition.",
        "books_documents/openstax - principles of microeconomics for ap courses.zip":
            "Review supply, demand, competition and income inequality for AP economics.",
        "books_documents/openstax - psychology 2e.zip":
            "Study memory, learning, sleep, motivation and social behavior.",
        "books_documents/openstax - statistics.zip":
            "Study data distributions, sampling, probability and comparisons between groups.",
        "books_documents/openstax - university physics.zip":
            "Explore momentum, magnetic fields, waves, relativity and quantum physics.",
    ]

    static func includes(
        _ item: ArkFileLibraryContentItem,
        filter: ArkFileLibraryFilter,
        query: String
    ) -> Bool {
        switch filter {
        case .allContent:
            break
        case .onDevice:
            guard item.isInstalled || item.isSampleContent else { return false }
        case .includedSamples:
            guard item.isSampleContent || item.isBundledSampleAsset else { return false }
        }
        guard !query.isEmpty else { return true }
        let searchableText = [
            displayName(for: item),
            item.category.displayName,
            ArkFileLibraryTopic.topic(for: item).title,
            item.subcategory,
            titleSummary(item.summary, path: item.relativePath, type: item.type) ?? "",
            item.variantLabel ?? ""
        ].joined(separator: " ")
        return matches(query, in: searchableText, mapPath: item.type == .map ? item.relativePath : nil)
    }

    static func matches(_ query: String, in text: String, mapPath: String? = nil) -> Bool {
        // Keep two-letter state lookups consistent with Map. “PA” is not the Pacific Northwest.
        if let mapPath, query.trimmingCharacters(in: .whitespacesAndNewlines).count == 2,
           let region = mapRegion(for: mapPath) {
            return region.matches(query: query)
        }
        let searchableText = mapPath.map { text + " " + mapSearchTerms(for: $0) } ?? text
        return query.split(whereSeparator: \.isWhitespace).allSatisfy { word in
            searchableText.range(
                of: String(word),
                options: [.caseInsensitive, .diacriticInsensitive]
            ) != nil
        }
    }

    static func matchingItems(
        _ items: [ArkFileLibraryContentItem],
        filter: ArkFileLibraryFilter = .allContent,
        query: String
    ) -> [ArkFileLibraryContentItem] {
        items.filter { includes($0, filter: filter, query: query) }
    }
}

enum ArkFileTitleAvailability: CaseIterable, Identifiable {
    case readyOffline, includedDownload, needsEssentials, needsFull, checking

    var id: Self { self }

    init(_ presentation: ArkFileLockedContentPresentation) {
        if presentation.isCheckingAccess {
            self = .checking
            return
        }
        switch presentation.accessState {
        case .sample, .installed: self = .readyOffline
        case .downloadable: self = .includedDownload
        case .locked: self = presentation.resolvedTier == .complete ? .needsFull : .needsEssentials
        }
    }

    var title: String {
        switch self {
        case .checking: "Checking purchase…"
        case .readyOffline: "Ready offline"
        case .includedDownload: "Included · Download"
        case .needsEssentials: "Requires Essentials Library"
        case .needsFull: "Requires Full Library"
        }
    }

    var symbol: String {
        switch self {
        case .checking: "clock"
        case .readyOffline: "checkmark.circle.fill"
        case .includedDownload: "arrow.down.circle"
        case .needsEssentials, .needsFull: "lock.fill"
        }
    }

    static func counts(_ states: [Self]) -> [ArkFileAvailabilityCount] {
        let counts = states.reduce(into: [Self: Int]()) { $0[$1, default: 0] += 1 }
        return allCases.compactMap { state in
            counts[state].map { ArkFileAvailabilityCount(availability: state, count: $0) }
        }
    }

    static func counts(for items: [ArkFileLibraryContentItem],
                       input: ArkFileLockedContentResolutionInput) -> [ArkFileAvailabilityCount] {
        // A title can have multiple editions. Keep all choices browsable,
        // but count the title once, preferring an already-readable copy.
        var slots: [String: Self] = [:]
        for item in items {
            let state = Self(.resolve(item: item, input: input))
            let key = ArkFileLibraryDiscovery.titleKey(item)
            if slots[key] == nil || state == .readyOffline {
                slots[key] = state
            }
        }
        return counts(Array(slots.values))
    }
}

struct ArkFileAvailabilityCount {
    let availability: ArkFileTitleAvailability
    let count: Int

    var text: String {
        switch availability {
        case .checking: "Checking access to \(count) \(count == 1 ? "title" : "titles")"
        case .readyOffline: "\(count) ready offline"
        case .includedDownload: "\(count) included to download"
        case .needsEssentials: "\(count) \(count == 1 ? "needs" : "need") Essentials Library"
        case .needsFull: "\(count) \(count == 1 ? "needs" : "need") Full Library"
        }
    }
}
