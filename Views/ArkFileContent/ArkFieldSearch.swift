// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import Foundation

extension ArkFileGuideSearchMatch {
    var routeID: String { blockID ?? id }
}

enum ArkFieldSearch {
    static let sections = ArkFileSurvivalGuideContent.sections
    static let cards: [String: ArkFileGuideSearchMatch] = {
        var result = [String: ArkFileGuideSearchMatch]()
        for section in sections {
            result[section.id] = .init(id: section.id, blockID: nil, title: section.title, systemImage: section.systemImage)
            for block in section.blocks {
                result[block.id] = .init(id: section.id, blockID: block.id, title: block.title ?? section.title,
                                         systemImage: section.systemImage)
            }
        }
        for situation in ArkSituation.all { result[situation.id] = situation.match }
        return result
    }()

    static let immediateCare = [
        "medical-call", "medical-cpr", "medical-child-cpr", "medical-choking", "medical-bleeding",
        "medical-stroke", "medical-heart-attack", "medical-anaphylaxis", "medical-overdose", "medical"
    ]

    // A named emergency gets its complete card before incidental pack matches.
    static let urgent: [(String, [String])] = [
        ("medical-child-cpr", ["baby cpr", "infant cpr", "child cpr", "cpr for babies", "cpr child", "cpr baby", "cpr infant",
                              "pediatric cpr", "baby not breathing", "child not breathing", "infant not breathing"]),
        ("medical-choking", ["choke", "choking", "heimlich"]),
        ("medical-cpr", ["cpr", "not breathing", "cardiac arrest", "aed", "chest compressions"]),
        ("medical-call", ["can t breathe", "cant breathe", "cannot breathe", "can t catch my breath", "difficulty breathing", "breathing trouble", "trouble breathing", "unconscious", "unresponsive", "won t wake up", "wont wake up", "not responding"]),
        ("medical-heart-attack", ["heart attack", "chest pain", "chest hurts", "chest pressure"]),
        ("medical-stroke", ["stroke", "mini stroke", "face drooping", "slurred speech"]),
        ("medical-bleeding", ["bleeding", "tourniquet", "hemorrhage", "blood loss"]),
        ("medical-anaphylaxis", ["epipen", "anaphylaxis", "allergic reaction", "epinephrine"]),
        ("medical-overdose", ["overdose", "narcan", "naloxone"]),
        ("medical-seizure", ["seizure", "seizures"]),
        ("medical-drowning", ["drowning"]),
        ("medical-burns", ["burn", "burns", "scald"]),
        ("medical-hypothermia", ["hypothermia"]),
        ("medical-poisoning", ["poisoning", "poison control", "poison"]),
        ("care-infant-feeding", ["baby formula", "infant formula", "formula"]),
        ("shelter-carbon-monoxide", ["co alarm", "carbon monoxide", "co detector", "c o detector", "c o alarm"]),
        ("fire-home", ["house fire", "home fire", "house is on fire", "building is on fire"]),
        ("power-generator", ["generator safety"]),
        ("water-treatment", ["boil water", "boiling water"])
    ]

    static func priority(_ query: String) -> String? {
        let term = ArkFileSituationIndex.words(query)
        if ["911", "call 911", "emergency help", "danger right now"].contains(term) { return "intro-official" }
        if term == "fire" { return "fire-home" }
        if term == "lost" { return "situation-lost" }
        if term == "flood" || term == "flooding" { return "situation-flash" }
        if term == "generator" { return "power-generator" }
        let phrase = " \(term) "
        if phrase.contains(" choking ") || phrase.contains(" choked ") { return "medical-choking" }
        if ["not breathing", "isn t breathing", "isnt breathing", "stopped breathing", "no breathing", "no pulse", "heart stopped", "cardiac arrest", "cpr", "chest compressions"]
            .contains(where: { phrase.contains(" \($0) ") }) {
            let child = ["baby", "babies", "infant", "child", "kid", "toddler", "children", "pediatric", "newborn"]
                .contains { phrase.contains(" \($0) ") }
            return child ? "medical-child-cpr" : "medical-cpr"
        }
        func includes(_ phrases: [String]) -> Bool {
            phrases.contains { phrase.contains(" \($0) ") }
        }
        let ignited = includes(["on fire", "caught fire", "burning", "in flames"])
        let garment = includes(["clothes", "shirt", "clothing", "pants", "hair", "coat", "dress", "sleeve", "jacket"])
        if term == "stop drop and roll" || (garment && (ignited || includes(["fire", "flames"]))) {
            return "situation-clothes"
        }
        if includes(["car", "truck", "vehicle", "engine", "van", "suv"]) && (ignited || includes(["fire"])) {
            return "situation-car-fire"
        }
        if ignited {
            if includes(["house", "home", "kitchen", "apartment", "stove", "building", "garage", "room", "oven"]) {
                return "fire-home"
            }
            if includes(["i", "im", "he", "she", "man", "woman", "boy", "girl", "person", "someone",
                         "child", "kid", "baby", "son", "daughter", "toddler", "friend", "husband", "wife"]) {
                return "situation-clothes"
            }
        }
        if term == "gas" { return "situation-gas" }
        if term == "co" { return "shelter-carbon-monoxide" }
        if term == "dehydration" { return "water-dehydration" }
        if term == "first aid" { return "medical" }
        if term == "water" { return "water" }
        if term == "fast" { return "medical-stroke" }
        if ["button battery", "coin battery", "swallowed battery", "swallowed a battery", "swallowed button cell", "swallowed a button cell"]
            .contains(where: { phrase.contains(" \($0) ") }) { return "situation-battery" }
        if term.contains("heat stroke") || term.contains("heatstroke") || term.contains("heat exhaustion") {
            return "medical-heat-stroke"
        }
        if term.contains("carbon monoxide") { return "shelter-carbon-monoxide" }
        if term.contains("boil water") && (term.contains("advisory") || term.contains("notice") || term.contains("order")) {
            return "situation-water-notice"
        }
        if let answer = urgent.first(where: { entry in
            entry.1.contains { phrase.contains(" \($0) ") }
        }) { return answer.0 }

        // Prefer the relevant help page when a speaker inserts words between
        // the hazard and an action. A battery or cleaning product alone is
        // also common in planning questions, so require an exposure cue.
        let words = Set(term.split(separator: " "))
        func has(_ alternatives: Set<Substring>) -> Bool {
            !words.isDisjoint(with: alternatives)
        }
        let swallowed = has(["ate", "eaten", "swallowed", "ingested", "ingestion", "drank", "sipped"])
        if has(["battery", "batteries"]) && (swallowed || has(["ear", "nose", "nostril"])) {
            return "situation-battery"
        }
        if swallowed && has(["pill", "pills", "tablets", "medication", "medicine", "pod", "pods"]) {
            return "situation-ingestion"
        }
        if has(["bleach", "detergent", "cleaner", "cleaners", "cleaning", "disinfectant", "ammonia", "soap"]) {
            if swallowed { return "situation-ingestion" }
            if has(["splash", "splashed", "skin", "eye", "eyes", "fumes", "inhaled", "breathed"]) ||
                (words.contains("bleach") && has(["ammonia", "vinegar", "acid"])) {
                return "medical-poisoning"
            }
        }
        if has(["propane", "gas"]) && has(["smell", "smells", "odor", "odour", "leaking", "leak", "hissing"]) &&
            !words.contains("water") {
            return "situation-gas"
        }
        if has(["house", "home", "building", "kitchen", "oven", "stove", "apartment", "garage", "dryer"]) &&
            (phrase.contains(" on fire ") || phrase.contains(" caught fire ")) {
            return "fire-home"
        }

        let enclosed = has(["inside", "indoors"]) ||
            (words.contains("in") && has(["garage", "basement", "shed", "carport", "bedroom", "kitchen", "house"])) ||
            (words.contains("on") && words.contains("porch"))
        if words.contains("generator") && has(["running", "started", "using", "used", "ran"]) && enclosed {
            return "shelter-carbon-monoxide"
        }
        if ["outage", "blackout", "power", "electricity", "battery", "generator"]
            .contains(where: { phrase.contains(" \($0) ") }) {
            if ["cpap", "bipap", "ventilator", "oxygen concentrator", "oxygen machine", "medical equipment"]
                .contains(where: { phrase.contains(" \($0) ") }) { return "situation-device" }
            if phrase.contains(" insulin ") { return "situation-cold-medicine" }
        }
        if includes(["on fire", "caught fire"]) || words.contains("fire") && (has(["house", "home", "kitchen", "apartment", "bedroom", "garage"])
            || words.contains("building") && !term.contains("building a fire")) {
            return "fire-home"
        }
        if term.contains("forest fire") { return words.contains("smoke") ? "situation-smoke" : "situation-wildfire" }
        let missingIgnition = includes(["without", "no", "out of", "don t have", "do not have", "lost"])
            && has(["match", "matches", "lighter"])
        if term.contains("make fire with wood") || term.contains("bow drill") || term.contains("friction fire")
            || has(["fire", "fires", "campfire"]) && (has(["sticks", "friction"]) || missingIgnition) {
            return "situation-bow"
        }
        if has(["campfire"]) || words.contains("fire") && has(["build", "make", "light", "start", "building", "starting", "match", "matches", "lighter"]) {
            return "situation-lay"
        }
        if words.contains("well") && has(["flood", "flooded", "flooding"]) { return "situation-well" }
        if ["how much water", "water per day", "water per person", "water supply calculator", "how many gallons"]
            .contains(where: { phrase.contains(" \($0) ") }) { return "water-store" }
        if ["water storage", "store water", "storing water"]
            .contains(where: { phrase.contains(" \($0) ") }) { return "water-storage" }
        return nil
    }

    static func matches(_ query: String, including packLinks: [ArkFileGuideSearchMatch] = []) -> [ArkFileGuideSearchMatch] {
        let term = ArkFileSituationIndex.words(query)
        guard term.count >= 2 else { return [] }
        let situations = ArkSituation.matches(term).map(\.match)
        var hits = [ArkFileGuideSearchMatch]()
        if let key = priority(term), let hit = cards[key] { hits.append(hit) }
        if let first = situations.first { hits.append(first) }
        hits += packLinks
        hits += situations.dropFirst()
        for section in ArkFileSurvivalGuideSearch.sections(for: term) {
            if section.shortTitle.lowercased() == term || section.title.lowercased() == term {
                if let match = cards[section.id] { hits.append(match) }
            }
            hits += section.blocks.compactMap { cards[$0.id] }
        }
        var seen = Set<String>()
        return hits.filter { seen.insert($0.routeID).inserted }
    }
}
#endif
