// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

/// Stable IDs shared by search, the Guide and the standalone Tools screen.
enum ArkFieldTool: String, CaseIterable, Identifiable {
    case plan, food, water, power, evacuation, lists, bag, inventory, family, message, references
    var id: String { rawValue }

    var label: (title: String, symbol: String, summary: String) {
        switch self {
        case .plan: ("Household supplies", "person.2", "Water, food and what you still need")
        case .food: ("Fridge & freezer", "refrigerator", "Power outage estimates and food lookup")
        case .water: ("Water", "drop", "Storage, treatment and rain capture")
        case .power: ("Power", "bolt.batteryblock", "Battery budget and generator fuel")
        case .evacuation: ("Evacuation", "car", "Vehicle range and walking time")
        case .lists: ("Checklists", "checklist", "First hour, 72 hours, two weeks and leaving")
        case .bag: ("Pack a go-bag", "backpack", "Adults, children and pets")
        case .inventory: ("Supply tracker", "shippingbox", "Quantities and review dates")
        case .family: ("Family plan", "house", "Meeting places, contacts and printable routes")
        case .message: ("Check-in message", "message", "Draft a message for family or friends")
        case .references: ("References", "book", "Sources and planning assumptions")
        }
    }

    var terms: [String] {
        switch self {
        case .plan: ["calorie", "supplies", "household", "food", "storage", "my household"]
        case .food: ["outage", "fridge", "freezer", "refrigerator", "food safety", "food lookup", "milk", "eggs", "leftovers", "chicken", "meat", "ice cream", "cheese", "butter", "spoiled", "thawed"]
        case .water: ["water", "bleach", "disinfect", "purify", "purification", "gallon", "rain", "rainwater", "drink"]
        case .power: ["power", "battery", "batteries", "generator", "fuel", "watt", "charge", "electricity", "solar"]
        case .evacuation: ["evacuation", "evacuate", "vehicle", "gas", "mpg", "walk", "walking", "range", "travel", "drive"]
        case .lists: ["checklist", "kit", "72 hour", "supplies", "evacuation kit"]
        case .bag: ["go bag", "gobag", "packing", "bug out bag"]
        case .inventory: ["inventory", "supplies", "supply", "expiration", "expiry", "restock", "on hand", "tracker", "review dates"]
        case .family: ["contacts", "family", "meeting", "print", "family plan"]
        case .message: ["text", "message", "check in", "checkin", "i m safe", "i am safe"]
        case .references: ["sources", "references"]
        }
    }

    static func matches(_ query: String) -> [Self] {
        let term = ArkFileSituationIndex.words(query)
        guard term.count >= 2 else { return [] }
        return allCases.compactMap { item -> (Int, Self)? in
            let terms = item.terms + [ArkFileSituationIndex.words(item.label.title)]
            let score = terms.map { phrase in
                if term == phrase { return 1_000 }
                if " \(term) ".contains(" \(phrase) ") { return 100 + phrase.count }
                return phrase.hasPrefix(term) ? 10 : 0
            }.max() ?? 0
            return score > 0 ? (score, item) : nil
        }.sorted { $0.0 > $1.0 }.map(\.1)
    }

    /// A specific situation can exclude irrelevant calculators. For example,
    /// a gas leak should not offer vehicle range, nor ingestion water treatment.
    static func suggestions(_ query: String, firstGuide: ArkFileGuideSearchMatch?) -> [Self] {
        let term = ArkFileSituationIndex.words(query)
        let key = firstGuide?.routeID ?? ""
        if key.hasPrefix("medical-") || key == "situation-gas" || key == "shelter-carbon-monoxide" || key == "fire-home" { return [] }
        if key == "sanitation-bleach" || key == "water-chemicals" { return [] }
        if key == "situation-cold-medicine" || key == "situation-device" {
            return ArkSituation.find(key)?.tools ?? []
        }
        if let situation = ArkSituation.find(key), situation.category == .medical || situation.terms.contains(where: {
            " \(term) ".contains(" \($0) ")
        }) {
            return situation.tools
        }
        return matches(term)
    }
}

/// Old tool IDs still open the default page. Only explicit guide or search
/// links carry a subpage, never stored calculator inputs.
enum ArkToolSection: String, CaseIterable {
    case generator = "power.generator"
    case treatment = "water.treatment"
    case rain = "water.rain"

    var tool: ArkFieldTool {
        switch self {
        case .generator: .power
        case .treatment, .rain: .water
        }
    }

    var title: String {
        switch self {
        case .generator: "Power · Generator"
        case .treatment: "Water · Treatment"
        case .rain: "Water · Rain capture"
        }
    }

    static func target(_ tool: ArkFieldTool, from card: String?, query: String = "") -> Self? {
        let words = Set(ArkFileSituationIndex.words(query).split(separator: " "))
        switch tool {
        case .power:
            if card == "power-generator" || card == "situation-generator" || words.contains("generator") {
                return .generator
            }
        case .water:
            if words.isEmpty && card == "water-treatment" { return .treatment }
            if words.contains("rainwater") || words.contains("rain") { return .rain }
            if !words.isDisjoint(with: ["boil", "boiling", "purify", "disinfect", "treatment", "purification"]) {
                return .treatment
            }
        default: break
        }
        return nil
    }
}

struct ArkToolLink: View {
    let tool: ArkFieldTool
    var compact = false
    var start: ArkToolSection?
    var standalone = false
    @AppStorage("arkfile.toolkit.selected-view.v1") private var lastTool = ""

    var body: some View {
        ArkFieldLink(page: .tool(tool, start: start, remember: standalone)) {
            Label {
                VStack(alignment: .leading, spacing: 3) {
                    Text(start?.title ?? tool.label.title).fontWeight(.semibold).foregroundStyle(Color.arkTextPrimary)
                    if standalone && lastTool == tool.rawValue {
                        Text("Last opened").font(.caption.weight(.semibold)).foregroundStyle(Color.arkEmber)
                    }
                    if !compact {
                        Text(tool.label.summary).font(.subheadline).foregroundStyle(Color.arkTextMuted)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: tool.label.symbol).foregroundStyle(Color.arkInteractiveForeground)
            }
            .frame(minHeight: ArkFilePreparednessTabLayoutPolicy.minimumControlHeight)
        }
        .accessibilityIdentifier(standalone ? "arkfile_tool_\(tool.id)" : "arkfile_open_tool_\(tool.id)")
    }
}

enum ArkFieldSection: String, CaseIterable, Identifiable {
    case medical, home, utilities, water, storms, travel, outdoors, skills, family, communication, recovery
    var id: String { rawValue }

    var label: (title: String, symbol: String) {
        switch self {
        case .skills: ("Field skills", "tent")
        case .utilities: ("Power & heating", "bolt")
        case .water: ("Water, food & hygiene", "drop")
        case .storms: ("Severe weather", "cloud.bolt.rain")
        case .travel: ("Roadside & travel", "car")
        case .outdoors: ("Lost or outdoors", "mountain.2")
        case .family: ("Family, pets & evacuation", "person.2")
        case .medical: ("Medical & first aid", "cross.case")
        case .communication: ("Phones & communication", "antenna.radiowaves.left.and.right")
        case .recovery: ("Returning home", "hammer")
        case .home: ("Home emergencies", "house")
        }
    }
}

struct ArkFieldStage {
    let title: String
    let body: String
    let diagram: ArkFieldDiagram?

    init(_ title: String, _ body: String, _ diagram: ArkFieldDiagram? = nil) {
        self.title = title
        self.body = body
        self.diagram = diagram
    }
}

struct ArkSituation: Identifiable {
    let id: String
    let category: ArkFieldSection
    let title: String
    let terms: [String]
    let first: String
    let steps: [String]
    let stages: [ArkFieldStage]
    let avoid: String
    let help: String
    let blocks: [String]
    let tools: [ArkFieldTool]
    let sources: [ArkFieldSource]

    init(_ key: String, _ category: ArkFieldSection, _ title: String, _ phrases: [String],
         first: String, next: [String], avoid: String, help: String,
         stages: [ArkFieldStage], read: [String], tools: [ArkFieldTool], sources: [ArkFieldSource]) {
        self.id = "situation-" + key
        self.category = category
        self.title = title
        terms = ([title] + phrases).map(ArkFileSituationIndex.words)
        self.first = first
        steps = next
        self.avoid = avoid
        self.help = help
        self.stages = stages
        blocks = read
        self.tools = tools
        self.sources = sources
    }

    static func find(_ id: String) -> Self? { all.first { $0.id == id } }

    // Match whole phrases before prefixes and incidental mentions. Longer
    // phrases separate "no power to my oxygen" from generic outage matches.
    static func matches(_ query: String) -> [Self] {
        let q = ArkFileSituationIndex.words(query)
        guard q.count >= 2 else { return [] }
        return all.compactMap { item -> (Int, Self)? in
            let best = item.terms.map { phrase -> Int in
                if q == phrase { return 10_000 }
                if " \(q) ".contains(" \(phrase) ") { return 1_000 + phrase.count }
                if phrase.hasPrefix(q) { return 100 }
                if " \(phrase) ".contains(" \(q) ") { return 50 }
                return 0
            }.max() ?? 0
            return best > 0 ? (best, item) : nil
        }.sorted { $0.0 > $1.0 }.map(\.1)
    }

    private var symbol: String {
        switch id {
        case "situation-bow": "flame"
        case "situation-lay": "flame.fill"
        case "situation-compass": "location.north.circle"
        case "situation-collect": "drop"
        case "situation-camp": "backpack"
        case "situation-knots": "link"
        case "situation-clothes": "exclamationmark.triangle"
        default: category.label.symbol
        }
    }

    var match: ArkFileGuideSearchMatch {
        ArkFileGuideSearchMatch(id: id, blockID: nil, title: title, systemImage: symbol)
    }
}
#endif
